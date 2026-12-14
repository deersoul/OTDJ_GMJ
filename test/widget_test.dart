import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ontong_map/brand.dart';
import 'package:ontong_map/catalog.dart';
import 'package:ontong_map/components.dart';

void main() {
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
