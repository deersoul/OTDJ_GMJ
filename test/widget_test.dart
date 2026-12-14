import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ontong_map/brand.dart';
import 'package:ontong_map/catalog.dart';
import 'package:ontong_map/components.dart';
import 'package:ontong_map/main.dart';

void main() {
  for (final recent in [
    <String>[],
    ['유성온천역', '은행동'],
  ]) {
    final heading = recent.isEmpty ? '장소 바로 찾기' : '최근 검색';
    testWidgets('$heading 버튼은 진한 글씨로 표시되고 누르면 검색된다', (tester) async {
      final labels = recent.isEmpty ? ['대전역', '둔산동', '시청역'] : recent;
      final queries = <String>[];
      final catalog = Catalog((params) async {
        queries.add(params['keyword'] as String);
        return {
          'date': '2026-11-06',
          'version': '2026-12-14T01:00:00Z',
          'total': 1,
          'mapped': 1,
          'items': [
            {
              'name': labels.first,
              'address': '대전',
              'lat': 36.35,
              'lon': 127.38,
            },
          ],
        };
      });
      await tester.pumpWidget(const OntongApp());
      final theme = tester.widget<MaterialApp>(find.byType(MaterialApp)).theme;
      await tester.pumpWidget(
        MaterialApp(theme: theme, home: Lookup(catalog, recent, (_) {})),
      );
      expect(find.text(heading), findsOneWidget);
      for (final label in labels) {
        final text = tester.renderObject<RenderParagraph>(find.text(label));
        expect(text.text.style?.color, brandInk);
      }
      await tester.tap(find.text(labels.first));
      await tester.pump(const Duration(milliseconds: 350));
      expect(queries, [labels.first]);
      expect(find.byType(StoreRow), findsOneWidget);
      await tester.tap(find.byTooltip('검색어 지우기'));
      await tester.pump();
      expect(find.byType(ActionChip), findsNWidgets(labels.length));
    });
  }

  testWidgets('내위치는 아이콘 아래에 표시되고 글자와 아이콘 모두 누를 수 있다', (tester) async {
    var taps = 0;
    Widget header(bool busy) => MaterialApp(
      home: Scaffold(
        body: SizedBox(
          width: 320,
          child: ExplorerHeader(
            locating: busy,
            onLocate: busy ? null : () => taps++,
            onSearch: () {},
            onSaved: () {},
            onInfo: () {},
          ),
        ),
      ),
    );
    await tester.pumpWidget(header(false));
    final label = find.text('내위치');
    final icon = find.byIcon(Icons.my_location_rounded);
    expect(tester.getCenter(label).dy, greaterThan(tester.getCenter(icon).dy));
    await tester.tap(label);
    await tester.tap(icon);
    expect(taps, 2);
    await tester.pumpWidget(header(true));
    expect(label, findsOneWidget);
    expect(find.byType(CircularProgressIndicator), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
  testWidgets('좌표가 없는 검색 결과도 주소로 확인할 수 있다', (tester) async {
    const entry = Entry(
      '테스트 가맹점',
      '대전 서구 테스트로 1',
      null,
      id: 'sample',
      category: '약국',
    );
    var selected = false;
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: StoreRow(
            entry,
            trailing: '위치 미확인',
            onTap: () => selected = true,
          ),
        ),
      ),
    );
    expect(find.text(entry.address), findsOneWidget);
    expect(find.text('위치 미확인'), findsOneWidget);
    await tester.tap(find.text(entry.name));
    expect(selected, isTrue);
  });
  test('반경을 미터와 킬로미터로 구분한다', () {
    expect(formatDistance(500), '500m');
    expect(formatDistance(3000), '3.0km');
  });
}
