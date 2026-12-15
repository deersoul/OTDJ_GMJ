import 'package:flutter/material.dart';
import 'package:flutter_naver_map/flutter_naver_map.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:latlong2/latlong.dart';
import 'package:ontong_map/catalog.dart';
import 'package:ontong_map/components.dart';
import 'package:ontong_map/merchant_map.dart';

void main() {
  test('정확한 이름 → 시작 일치 → 이름 일부 → 주소 순으로 나누고 중복하지 않는다', () {
    const rows = [
      Entry('애플약국', '둔산동 태산빌딩', station, id: '1'),
      Entry('장태산', '장안동', station, id: '2'),
      Entry('태산각', '태산빌딩', station, id: '3'),
      Entry('태산', '대전', station),
      Entry('(주)태산 실업', '대전', station, id: '4'),
      Entry('테스트', '태평동', station, id: '5'),
    ];
    final groups = groupSearchResults(' 태 산 ', rows);
    expect(groups.keys, SearchMatch.values);
    expect(groups[SearchMatch.name], [rows[3], rows[2], rows[1], rows[4]]);
    expect(groups[SearchMatch.address], [rows[0]]);
    expect(groupSearchResults('둔산동', rows).keys, [SearchMatch.address]);
    expect(groupSearchResults('장안동', rows).values.single, [rows[1]]);
    expect(groupSearchResults('   ', rows), isEmpty);
    expect(
      groupSearchResults('cu', [const Entry('C U 편의점', '', station)]).keys,
      [SearchMatch.name],
    );
  });

  test('검색 일치도별로 상호를 가나다순으로 정렬하고 같은 상호는 주소로 구분한다', () {
    const rows = [
      Entry('태산약국', '둔산동', null, id: '1'),
      Entry('태산', '중구', station, id: '2'),
      Entry('장태산', '장안동', station, id: '3'),
      Entry('한빛약국', '태산빌딩', station, id: '4'),
      Entry('태산각', '유성구', null, id: '5'),
      Entry('태산', '동구', station, id: '6'),
      Entry('(주)가나태산', '중구', station, id: '7'),
      Entry('가람카페', '태산빌딩', station, id: '8'),
      Entry('태산', '장소', station),
    ];
    for (final input in [rows, rows.reversed.toList()]) {
      final results = groupSearchResults('태산', input);
      expect(results[SearchMatch.name]!.map((e) => e.id), [
        null,
        '6',
        '2',
        '5',
        '1',
        '7',
        '3',
      ]);
      expect(results[SearchMatch.address]!.map((e) => e.name), [
        '가람카페',
        '한빛약국',
      ]);
    }
  });

  testWidgets('태산 검색에서 상호와 빌딩을 구분하고 탭 전환은 다시 조회하지 않는다', (t) async {
    t.view.physicalSize = const Size(320, 550);
    t.view.devicePixelRatio = 1;
    addTearDown(t.view.resetPhysicalSize);
    addTearDown(t.view.resetDevicePixelRatio);
    var calls = 0;
    final catalog = Catalog((p) async {
      calls++;
      return {
        'date': '2026-11-06',
        'version': 'v1',
        'total': 5,
        'mapped': 5,
        'items': [
          {'id': '1', 'name': '애플약국', 'address': '둔산동 태산빌딩'},
          {'id': '2', 'name': '장태산', 'address': '장안동'},
          {'id': '5', 'name': '태산약국', 'address': '둔산동'},
          {'id': '3', 'name': '태산각', 'address': '송촌동'},
          {'id': '4', 'name': '태산', 'address': '유성구'},
        ],
      };
    });
    await t.pumpWidget(MaterialApp(home: Lookup(catalog, const [], (_) {})));
    await t.enterText(find.byType(TextField), '태산');
    await t.pump(const Duration(milliseconds: 351));
    await t.pumpAndSettle();
    expect(find.text('상호·장소 4'), findsOneWidget);
    expect(find.byType(StoreRow), findsNWidgets(4));
    expect(
      t.widgetList<StoreRow>(find.byType(StoreRow)).map((r) => r.entry.name),
      ['태산', '태산각', '태산약국', '장태산'],
    );
    expect(find.text('애플약국'), findsNothing);
    await t.tap(find.text('주소·건물 1'));
    await t.pumpAndSettle();
    expect(find.text('애플약국'), findsOneWidget);
    expect(find.text('둔산동 태산빌딩'), findsOneWidget);
    expect(calls, 1);
    await t.enterText(find.byType(TextField), '송촌동');
    await t.pump(const Duration(milliseconds: 351));
    await t.pumpAndSettle();
    expect(find.text('태산각'), findsOneWidget);
    expect(find.text('주소·건물 1'), findsOneWidget);
    expect(calls, 2);
    expect(t.takeException(), isNull);
  });

  const stores = [
    Hit(Entry('큰손고기촌', '', station, id: '3', category: '음식점'), 0),
    Hit(Entry('김당구장', '', station, id: '2', category: '기타'), 0),
    Hit(Entry('가르텐비어청사점', '', station, id: '1', category: '음식점'), 0),
  ];

  test('지도에 표시할 상호도 가나다순이며 선택 건물에 이웃 건물이 섞이지 않는다', () {
    expect(merchantCaption(stores, 18), '가르텐비어청사점\n김당구장\n큰손고기촌');
    final groups = visibleGroups(
      [...stores, const Hit(Entry('옆집', '', LatLng(36.35126, 127.38630)), 1)],
      NLatLngBounds(
        southWest: const NLatLng(36.350, 127.385),
        northEast: const NLatLng(36.352, 127.387),
      ),
      16,
      const Size(360, 300),
      focused: station,
    );
    expect(groups.first, stores);
    expect(groups.last.single.entry.name, '옆집');
  });

  testWidgets('건물 매장은 가나다순으로 열리고 업종순으로 바꾼 뒤 올바른 매장이 선택된다', (t) async {
    final original = [...stores];
    Entry? picked;
    await t.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: Builder(
            builder: (context) => TextButton(
              child: const Text('열기'),
              onPressed: () async {
                picked = await showModalBottomSheet<Entry>(
                  context: context,
                  builder: (_) => BuildingStores(original),
                );
              },
            ),
          ),
        ),
      ),
    );
    await t.tap(find.text('열기'));
    await t.pumpAndSettle();
    Iterable<String> names() =>
        t.widgetList<StoreRow>(find.byType(StoreRow)).map((e) => e.entry.name);
    expect(names(), ['가르텐비어청사점', '김당구장', '큰손고기촌']);
    await t.tap(find.text('가나다순'));
    await t.pumpAndSettle();
    await t.tap(find.text('업종순').last);
    await t.pumpAndSettle();
    expect(names(), ['김당구장', '가르텐비어청사점', '큰손고기촌']);
    expect(original, stores);
    await t.tap(find.text('김당구장'));
    await t.pumpAndSettle();
    expect(picked?.id, '2');
  });
}
