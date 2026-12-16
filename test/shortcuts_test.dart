import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:latlong2/latlong.dart';
import 'package:ontong_map/catalog.dart';
import 'package:ontong_map/components.dart';
import 'package:ontong_map/local_choices.dart';
import 'package:ontong_map/saved_places.dart';
import 'package:ontong_map/store_actions.dart';

void main() {
  const store = Entry(
    '햇살 & 달빛 #2',
    '대전 서구 예시로 1, 3층',
    station,
    id: 'private-id',
    bits: 7,
    goodPrice: true,
  );
  final info = CatalogInfoData.fromJson({
    'date': '2026-11-06',
    'version': '2026-12-16',
    'mapped': 1,
    'total': 1,
    'sources': {'onnuri': '2026-10-31', 'good': '2026-09-30'},
  });
  test('선택한 지도 중심을 반올림하고 잘못된 저장 데이터는 건너뛴다', () {
    final region = SavedRegion(' 집 ', const LatLng(36.351256, 127.3862931));
    final rows = SavedRegion.read([
      'incomplete',
      '["a",99000,127000]',
      region.encode(),
      region.encode(),
    ]);
    expect(rows.single.name, '집');
    expect(rows.single.place.point, const LatLng(36.351, 127.386));
    expect(region.encode(), isNot(contains('351256')));
  });
  test('다섯 조건을 복원하고 기억을 끈 항목은 저장하지 않는다', () {
    const f = Filters(
      groups: {'주유소', '음식점'},
      payment: Payment.bothDigital,
      radius: 3000,
      alphabetical: true,
      good: true,
    );
    final raw = f.encode(Condition.values.toSet());
    final (all, options) = Filters.read(raw, styles.keys);
    expect(options, Condition.values.toSet());
    expect(all.encode(options), raw);
    final subset = f.encode({Condition.payment});
    expect(subset, '{"payment":5}');
    final (only, fields) = Filters.read(subset, styles.keys);
    expect(fields, {Condition.payment});
    expect(only.groups, isEmpty);
    expect(only.payment, Payment.bothDigital);
    expect(only.radius, 500);
    expect(only.alphabetical || only.good, isFalse);
    expect(Filters.read('bad', styles.keys).$2, isEmpty);
    final invalid = Filters.read(
      '{"groups":[],"payment":99,"radius":-1,"categories":["없는 업종"]}',
      styles.keys,
    ).$1;
    expect(invalid.groups, isEmpty);
    expect(invalid.radius, 500);
    expect(invalid.payment, Payment.local);
  });
  test('세 가지 길찾기 링크는 목적지와 앱 식별 정보만 담는다', () {
    final n = routeUri(store, Directions.naver)!;
    expect(n.scheme, 'nmap');
    expect(
      n.queryParameters.keys,
      unorderedEquals(['dlat', 'dlng', 'dname', 'appname']),
    );
    expect(n.queryParameters['dname'], store.name);
    expect(n.queryParameters['dlat'], '36.351256');
    expect(n.queryParameters['dlng'], '127.3862931');
    expect(n.queryParameters['appname'], 'kr.ontongmap.ontong_map');
    expect(
      routeUri(store, Directions.naver, ios: true)!.queryParameters['appname'],
      'kr.ontongmap.ontongMap',
    );
    final k = routeUri(store, Directions.kakao)!;
    expect(k.host, 'map.kakao.com');
    expect(k.pathSegments.last, '${store.name},36.351256,127.3862931');
    final t = routeUri(store, Directions.tmap)!;
    expect(t.queryParameters, {
      'goalname': store.name,
      'goalx': '127.3862931',
      'goaly': '36.351256',
    });
    expect(routeUri(const Entry('주소만', '대전', null), Directions.tmap), isNull);
  });
  test('공유와 신고에 공개자료별 기준일을 넣고 내부 식별자를 제외한다', () {
    final text = shareText(store, info);
    for (final value in [
      store.name,
      '대전 지역화폐',
      '지류형·디지털형',
      '착한가격업소',
      '2026.10.31',
      '2026.09.30',
      'https://map.naver.com/',
    ]) {
      expect(text, contains(value));
    }
    expect(text, isNot(contains(store.id!)));
    expect(
      shareText(const Entry('온누리업소', '중구', null, bits: 4), info),
      isNot(contains('지역화폐')),
    );
    for (final reason in reportTypes) {
      final uri = reportUri(store, info, reason);
      expect(uri.scheme, 'mailto');
      expect(uri.path, reportEmail);
      expect(uri.queryParameters.keys, unorderedEquals(['subject', 'body']));
      final body = uri.queryParameters['body']!;
      expect(body, contains(reason));
      expect(body, contains(store.name));
      expect(body, isNot(contains('private-id')));
      expect(body, isNot(contains('36.351')));
    }
  });
  testWidgets('지역 추가·이름 변경·삭제와 저장한 매장 지연 조회', (tester) async {
    var calls = 0;
    var saved = <SavedRegion>[];
    await tester.pumpWidget(
      MaterialApp(
        home: SavedPlaces(
          center: station,
          regions: const [],
          save: (v) async {
            saved = v;
          },
          loadStores: () async {
            calls++;
            return [];
          },
        ),
      ),
    );
    Future<void> tap(String label) async {
      await tester.tap(find.text(label));
      await tester.pumpAndSettle();
    }

    await tap('현재 지도 중심 저장');
    await tester.enterText(find.byType(TextFormField), '회사');
    await tap('저장');
    expect(saved.single.name, '회사');
    await tester.tap(find.byTooltip('회사 관리'));
    await tester.pumpAndSettle();
    await tap('이름 변경');
    await tester.enterText(find.byType(TextFormField), '집');
    await tap('저장');
    expect(saved.single.name, '집');
    await tester.tap(find.byTooltip('집 관리'));
    await tester.pumpAndSettle();
    await tap('삭제');
    await tap('삭제');
    expect(saved, isEmpty);
    expect(calls, 0);
    await tap('저장한 매장');
    await tap('자주 찾는 지역');
    await tap('저장한 매장');
    expect(calls, 1);
  });
  testWidgets('저장한 지역 바로가기는 이름 검색 없이 지도 중심만 반환한다', (tester) async {
    final catalog = Catalog((_) async => throw StateError('unexpected search'));
    Entry? selected;
    final home = SavedRegion('나의 집', station).place;
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: Builder(
            builder: (ctx) => TextButton(
              onPressed: () async {
                selected = await Navigator.push<Entry>(
                  ctx,
                  MaterialPageRoute(
                    builder: (_) => Lookup(
                      catalog,
                      const [],
                      (_) => fail('history'),
                      regions: [home],
                    ),
                  ),
                );
              },
              child: const Text('열기'),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.text('열기'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('나의 집'));
    await tester.pumpAndSettle();
    expect(selected, same(home));
  });
  testWidgets('오류 신고는 사유와 메일 작성 선택 후에만 초안을 열고 공유는 별도로 실행한다', (tester) async {
    final urls = <Uri>[];
    String? shared;
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: SizedBox(
            width: 300,
            child: StoreActions(
              store,
              info,
              launch: (uri) async {
                urls.add(uri);
                return true;
              },
              share: (text, rect) async {
                expect(rect.isEmpty, isFalse);
                shared = text;
              },
            ),
          ),
        ),
      ),
    );
    Future<void> tap(String label) async {
      await tester.tap(find.text(label));
      await tester.pumpAndSettle();
    }

    await tap('오류 신고');
    expect(urls, isEmpty);
    await tap(reportTypes.last);
    expect(urls, isEmpty);
    await tap('메일 작성');
    expect(urls.single.scheme, 'mailto');
    await tap('공유');
    expect(shared, shareText(store, info));
    await tap('길찾기');
    await tap('티맵');
    expect(urls.last.scheme, 'tmap');
    expect(tester.takeException(), isNull);
  });
  testWidgets('좌표가 없을 때 길찾기를 숨기고 메일 앱이 없으면 복사만 제안한다', (tester) async {
    const missing = Entry('좌표 없는 가게', '대전', null, bits: 2);
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: StoreActions(missing, info, launch: (_) async => false),
        ),
      ),
    );
    expect(find.text('길찾기'), findsNothing);
    await tester.tap(find.text('오류 신고'));
    await tester.pumpAndSettle();
    await tester.tap(find.text(reportTypes.first));
    await tester.pumpAndSettle();
    await tester.tap(find.text('메일 작성'));
    await tester.pumpAndSettle();
    expect(find.text('신고 내용 복사'), findsOneWidget);
  });
  testWidgets('검색 조건 기억은 저장 버튼으로 확정한다', (tester) async {
    Set<Condition>? remembered;
    await tester.pumpWidget(
      MaterialApp(
        home: CatalogInfo(
          configureFilters: (ctx) =>
              showRememberOptions(ctx, const Filters(), {}, (v) async {
                remembered = v;
              }),
        ),
      ),
    );
    await tester.tap(find.text('검색 조건 기억'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('검색 반경'));
    await tester.pumpAndSettle();
    expect(remembered, isNull);
    await tester.tap(find.text('저장'));
    await tester.pumpAndSettle();
    expect(remembered, {Condition.radius});
  });
}
