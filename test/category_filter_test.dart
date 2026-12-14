import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ontong_map/category_filter.dart';

void main() {
  testWidgets('주유소가 첫 업종이며 단일·복수 선택과 해제가 적용된다', (tester) async {
    Set<String> selected = {};
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: StatefulBuilder(
            builder: (_, update) => CategoryFilter(
              selected: selected,
              onChanged: (next) => update(() => selected = next),
            ),
          ),
        ),
      ),
    );
    Future<void> tap(Finder f) async {
      await tester.tap(f);
      await tester.pumpAndSettle();
    }

    Future<void> open() => tap(find.byIcon(Icons.tune_rounded));
    await open();
    expect(
      tester.widget<CheckboxListTile>(find.byType(CheckboxListTile).first).key,
      const ValueKey('sheet-주유소'),
    );
    await tap(find.byKey(const ValueKey('sheet-주유소')));
    await tap(find.text('선택한 1개 업종 적용'));
    expect(selected, {'주유소'});
    await open();
    await tap(find.byKey(const ValueKey('sheet-음식점')));
    await tap(find.text('선택한 2개 업종 적용'));
    expect(selected, {'주유소', '음식점'});
    await tap(find.byKey(const ValueKey('quick-주유소')));
    expect(selected, {'음식점'});
    await tap(find.byKey(const ValueKey('quick-전체')));
    expect(selected, isEmpty);
  });
}
