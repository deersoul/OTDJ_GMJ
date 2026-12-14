import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ontong_map/catalog.dart';
import 'package:ontong_map/components.dart';

void main() {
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
