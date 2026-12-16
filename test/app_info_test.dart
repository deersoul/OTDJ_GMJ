import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ontong_map/brand.dart';
import 'package:ontong_map/catalog.dart';
import 'package:ontong_map/components.dart';

void main() {
  testWidgets('가맹점 자료와 인허가 대조 날짜를 구분한다', (tester) async {
    final data = {
      'date': '2026-11-06',
      'total': 100,
      'mapped': 90,
      'version': '2026-12-14T01:00:00Z',
    };
    expect(CatalogInfoData.fromJson(data).licenseCheck, isNull);
    final info = CatalogInfoData.fromJson({
      ...data,
      'licenseCheck': '2026-12-14',
      'sources': {
        'good': '2026-09-30',
        'onnuri': '2026-10-31',
        'points': '2026-06-30',
        'phoneMin': '2025-01-03',
        'phoneMax': '2026-11-12',
      },
    });
    await tester.pumpWidget(MaterialApp(home: CatalogInfo(info: info)));
    await tester.scrollUntilVisible(find.text('폐업 정보 대조 · 2026.12.14'), 180);
    expect(find.textContaining('대전시 자료 기준일은 2026.11.06'), findsOneWidget);
    expect(find.textContaining('검색 가능한 지역화폐 가맹점 100건'), findsOneWidget);
    expect(find.text('온누리상품권 가맹점 · 2026.10.31'), findsOneWidget);
    expect(find.text('건물·동네 좌표 · 2026.06.30'), findsOneWidget);
    expect(find.text('착한가격업소 · 2026.09.30'), findsOneWidget);
    expect(find.text('전화번호 · 2025.01.03 ~ 2026.11.12'), findsOneWidget);
  });

  testWidgets('사용 가능 안내에 가맹점 자료 기준일을 표시한다', (tester) async {
    for (final date in ['2026.11.06', '2027.02.01']) {
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(body: MerchantStatus(date: date)),
        ),
      );
      expect(find.text('대전광역시 공개자료 · $date 기준'), findsOneWidget);
      expect(find.text('대전 지역화폐 사용 가능 가맹점입니다.'), findsOneWidget);
      expect(find.textContaining('캐시백'), findsNothing);
    }
  });
  test('가맹점·위치·연락처 원문 22개에 각각 연결한다', () {
    final all = [...primarySources, ...phoneSources];
    expect(all.map((s) => s.id).toSet(), hasLength(22));
    for (final s in all) {
      expect(s.link.host, 'www.data.go.kr');
      expect(s.link.scheme, 'https');
    }
    expect(phoneSources.first.link.path, '/data/15129441/standard.do');
    expect(primarySources.first.link.path, '/data/15178402/fileData.do');
    expect(primarySources.first.label, '대전 지역화폐 가맹점 정보 · 대전광역시');
  });
  testWidgets('앱과 데이터에서 개인정보처리방침 링크를 제공한다', (tester) async {
    await tester.pumpWidget(const MaterialApp(home: CatalogInfo()));
    final tile = find.widgetWithText(ListTile, '개인정보처리방침');
    expect(tester.widget<ListTile>(tile).onTap, isNotNull);
    expect(privacyPolicyUrl, 'https://blog.naver.com/adsl6662/224515632773');
  });
  testWidgets('비공식 안내와 출처, 라이선스 화면에 접근할 수 있다', (tester) async {
    await tester.pumpWidget(const MaterialApp(home: CatalogInfo()));
    expect(find.text('온통쓸지도'), findsOneWidget);
    expect(find.text('대전 지역화폐 가맹점 지도'), findsOneWidget);
    expect(find.text(unofficial), findsOneWidget);
    await tester.tap(find.text('공공데이터 출처와 이용 조건'));
    await tester.pumpAndSettle();
    expect(find.byType(SourcePage), findsOneWidget);
    expect(find.text(primarySources.first.label), findsOneWidget);
    await tester.pageBack();
    await tester.pumpAndSettle();
    await tester.scrollUntilVisible(find.text('오픈소스 라이선스'), 150);
    await tester.tap(find.text('오픈소스 라이선스'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 500));
    expect(find.byType(LicensePage), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
