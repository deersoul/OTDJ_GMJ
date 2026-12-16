import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ontong_map/catalog.dart';
import 'package:ontong_map/components.dart';

void main() {
  test('지역화폐와 온누리 교집합은 지류·디지털 중 선택한 형식만 허용한다', () {
    for (final payment in Payment.values) {
      final expected = <int, List<int>>{
        1: [1, 3, 5, 7],
        2: [2, 3, 6, 7],
        3: [3, 7],
        4: [4, 5, 6, 7],
        5: [5, 7],
        6: [2, 3, 4, 5, 6, 7],
        7: [3, 5, 7],
      };
      expect([
        for (int i = 1; i <= 7; i++)
          if (payment.accepts(i)) i,
      ], expected[payment.value]);
    }
  });
  test('선택 조건별로 캐시를 분리하고 반경·핀·착한가격 검색에 같은 조건을 적용한다', () async {
    final calls = <Map<String, dynamic>>[];
    final catalog = Catalog((p) async {
      calls.add(p);
      final point = [station.latitude, station.longitude];
      return {
        'date': '2026-11-06',
        'version': '2026-12-16',
        'mapped': 1,
        'total': 1,
        'sources': {'onnuri': '2026-10-31'},
        'count': 1,
        'buildings': [
          [...point, 1],
        ],
        'items': p.containsKey('keyword')
            ? [
                {
                  'id': 'a',
                  'address': '대전',
                  'name': '약국',
                  'market': '중앙시장',
                  'bits': 7,
                },
              ]
            : [
                ['a', '약국', '약국', ...point, '대전', 7, true],
              ],
      };
    });
    const pay = Payment.bothDigital;
    await catalog.search('중앙시장');
    final stores = await catalog.search('중앙시장', payment: pay);
    await catalog.search('중앙시장', payment: pay);
    expect(
      groupSearchResults('중앙시장', stores)[SearchMatch.address]!.single.types,
      '지류형·디지털형',
    );
    final a = await catalog.nearby(station, 500, {'약국'}, payment: pay);
    expect(a.pins.single.entry.bits, 7);
    expect(a.items.single.entry.goodPrice, true);
    await catalog.viewport(station, [36, 37, 127, 128], {}, payment: pay);
    await catalog.goodPriceArea(station, 500, {}, payment: pay);
    expect(calls.map((p) => p['pay']), [null, 5, 5, 5, 5, 5]);
    expect(catalog.info!.sourceDate('onnuri'), '2026.10.31');
  });
  testWidgets('작은 화면에서 결제수단과 종류를 전환한다', (tester) async {
    var pay = Payment.local;
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: SizedBox(
            width: 320,
            child: StatefulBuilder(
              builder: (_, update) =>
                  PaymentBar(pay, (p) => update(() => pay = p)),
            ),
          ),
        ),
      ),
    );
    for (final label in ['온누리상품권', '전체', '디지털형', '둘 다 가능']) {
      await tester.tap(
        label == '디지털형'
            ? find.widgetWithText(CheckedPopupMenuItem<int>, label)
            : find.text(label).last,
      );
      await tester.pumpAndSettle();
    }
    expect(pay, Payment.bothDigital);
    expect(tester.takeException(), isNull);
  });
}
