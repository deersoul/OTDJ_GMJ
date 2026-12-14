import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ontong_map/catalog.dart';
import 'package:ontong_map/components.dart';

void main() {
  const record = {
    'id': 'sample',
    'name': '대전카페 & 빵/차 #1',
    'address': '대전 서구 둔산로 10, 3층 (둔산동)',
    'industry': '커피전문점',
    'phone': '042-234-5678',
  };
  test('목록, 키워드, 즐겨찾기의 상세 번호를 기존 응답에서 읽는다', () async {
    var calls = 0;
    final catalog = Catalog((params) async {
      calls++;
      return {
        'date': '2026-11-06',
        'version': '2026-12-14T01:00:00Z',
        'total': 1,
        'mapped': 0,
        'items': [record],
      };
    });
    final detail = await catalog.detail(
      const Entry('카페', '', null, id: 'sample'),
    );
    final search = await catalog.search('대전카페');
    final saved = await catalog.saved(['sample']);
    for (final e in [detail, search.single, saved.single]) {
      expect((await catalog.detail(e)).phone, record['phone']);
    }
    expect(calls, 2);
  });

  Future<void> show(WidgetTester tester, Entry e, List<Uri> launched) =>
      tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: SizedBox(
              width: 270,
              child: StoreContact(e, open: (_, uri) async => launched.add(uri)),
            ),
          ),
        ),
      );

  testWidgets('전화하기를 누를 때만 숫자로 된 전화 링크를 연다', (tester) async {
    final launched = <Uri>[];
    await show(tester, Entry.fromRow(record), launched);
    expect(launched, isEmpty);
    expect(find.textContaining('네이버'), findsNothing);
    await tester.tap(find.textContaining('전화하기  042-234-5678'));
    expect(launched.single.toString(), 'tel:0422345678');
    expect(tester.takeException(), isNull);
  });

  testWidgets('번호가 없거나 유효하지 않으면 상호와 도로명으로 네이버지도를 연다', (tester) async {
    for (final phone in [
      null,
      '',
      '042-234-5678#',
      '010-1234-5678',
      'tel:112',
    ]) {
      final launched = <Uri>[];
      final row = {...record}..remove('phone');
      if (phone != null) row['phone'] = phone;
      await show(tester, Entry.fromRow(row), launched);
      expect(find.textContaining('전화하기'), findsNothing);
      await tester.tap(find.text('네이버에서 업체 정보 보기'));
      final uri = launched.single;
      expect(uri.scheme, 'https');
      expect(uri.host, 'map.naver.com');
      expect(uri.pathSegments, ['p', 'search', '대전 서구 둔산로 10 대전카페 & 빵/차 #1']);
      expect(uri.hasFragment, isFalse);
      expect(tester.takeException(), isNull);
    }
  });
}
