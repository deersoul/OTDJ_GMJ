import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ontong_map/app_start.dart';
import 'package:ontong_map/brand.dart';

void main() {
  testWidgets('첫 프레임부터 2초간 로고와 이름을 보여준 뒤 홈으로 이동한다', (tester) async {
    await tester.pumpWidget(
      const MaterialApp(
        home: AppStart(home: Scaffold(body: Text('지도 홈'))),
      ),
    );
    expect(find.byType(Image), findsOneWidget);
    expect(find.text(appName), findsOneWidget);
    await tester.pump(const Duration(milliseconds: 1999));
    expect(find.text('지도 홈'), findsNothing);
    await tester.pump(const Duration(milliseconds: 1));
    expect(find.text('지도 홈'), findsOneWidget);
    expect(find.text(appName), findsNothing);
  });
}
