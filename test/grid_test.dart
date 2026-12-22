import 'package:flutter_test/flutter_test.dart';
import 'package:ontong_map/catalog.dart';

void main() {
  const meta = {
    'date': '2026-12-22',
    'version': '2026-12-22T00:00:00Z',
    'total': 100,
    'mapped': 100,
  };
  const box = [36.35123, 36.35327, 127.38621, 127.38831];
  const inside = ['a', '시청', '약국', 36.35123, 127.38621, '서구', 7, true];
  const outside = ['b', '외곽', '약국', 36.35122, 127.38621, '서구', 7, false];
  const more = ['c', '시청역', '약국', 36.35327, 127.38831, '서구', 7, false];

  test('인접 화면은 같은 격자 한 번으로 조회하고 정확한 화면에서 다시 필터링한다', () async {
    final calls = <Map<String, dynamic>>[];
    final catalog = Catalog((p) async {
      calls.add(p);
      return {
        ...meta,
        'count': 3,
        'items': [inside, outside, more],
      };
    });
    final a = await catalog.viewport(station, box, {
      '약국',
    }, payment: Payment.bothDigital);
    final b = await catalog.viewport(
      station,
      [36.35121, ...box.skip(1)],
      {'약국'},
      payment: Payment.bothDigital,
    );
    expect(calls.single['box'], [36.351, 36.354, 127.386, 127.389]);
    expect(calls.single['pay'], 5);
    expect(a.count, 2);
    expect(a.items.map((h) => h.entry.id), ['a', 'c']);
    expect(a.pins.first.entry.goodPrice, isTrue);
    expect(b.count, 3);
    expect(b.pins, hasLength(3));
    expect(a.hasMore, isFalse);
  });

  test('체크한 범위 밖의 묶음 수를 빼고 원본 페이지 위치에서 이어 읽는다', () async {
    final offsets = <int>[];
    final catalog = Catalog((p) async {
      offsets.add(p['skip_rows'] as int);
      return {
        ...meta,
        'count': 42,
        'items': offsets.length == 1
            ? [inside, for (var i = 0; i < 39; i++) outside]
            : [more, outside],
        'pins': offsets.length == 1
            ? [
                inside,
                more,
                [36.35122, 127.38621, 40],
              ]
            : null,
      };
    });
    final page = await catalog.viewport(station, box, {});
    expect(page.count, 2);
    expect(page.items, hasLength(1));
    expect(page.pins, hasLength(2));
    final next = await catalog.viewport(
      station,
      box,
      {},
      offset: 1,
      previous: page,
    );
    final all = page.append(next);
    expect(all.items.map((h) => h.entry.id), ['a', 'c']);
    expect(all.hasMore, isFalse);
    expect(offsets, [0, 40]);
  });

  test('화면 밖만 있는 첫 페이지를 넘기되 표시할 핀이 없으면 멈춘다', () async {
    for (final visible in [true, false]) {
      var calls = 0;
      final catalog = Catalog((p) async {
        calls++;
        return {
          ...meta,
          'count': 41,
          'items': calls == 1 ? List.filled(40, outside) : [inside],
          'pins': calls == 1
              ? [
                  [36.35122, 127.38621, visible ? 40 : 41],
                  if (visible) inside,
                ]
              : null,
        };
      });
      final page = await catalog.viewport(station, box, {}, street: true);
      expect(page.count, visible ? 1 : 0);
      expect(page.items.length, page.count);
      expect(calls, visible ? 2 : 1);
    }
  });

  test('겹친 자료 버전 확인은 한 요청으로 합치고 이후의 새 확인은 허용한다', () async {
    var calls = 0;
    final catalog = Catalog((p) async {
      calls++;
      return meta;
    });
    await Future.wait([catalog.checkVersion(), catalog.checkVersion()]);
    expect(calls, 1);
    await catalog.checkVersion();
    expect(calls, 2);
  });

  test('요청이 취소되면 화면 밖 항목을 건너뛰는 후속 페이지도 보내지 않는다', () async {
    var calls = 0;
    final catalog = Catalog((p) async {
      calls++;
      return {
        ...meta,
        'count': 41,
        'items': List.filled(40, outside),
        'pins': [
          [36.35122, 127.38621, 40],
          inside,
        ],
      };
    });
    await catalog.viewport(station, box, {}, cancelled: () => true);
    expect(calls, 1);
  });
}
