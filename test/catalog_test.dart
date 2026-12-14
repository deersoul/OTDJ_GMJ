import 'package:flutter_test/flutter_test.dart';
import 'package:ontong_map/catalog.dart';

void main() {
  const meta = {
    'date': '2026-11-06',
    'version': '2026-12-14T01:00:00Z',
    'total': 87355,
    'mapped': 73269,
  };
  const store = {
    'id': 'a',
    'name': '시청점',
    'address': '대전 서구',
    'lat': 36.3512,
    'lon': 127.3863,
  };
  test('시작 시 버전만 확인하고 빈 검색과 빈 즐겨찾기는 전송하지 않는다', () async {
    final calls = <Map<String, dynamic>>[];
    final catalog = Catalog((p) async {
      calls.add(p);
      return meta;
    });
    await catalog.checkVersion();
    expect(catalog.info!.date, '2026.11.06');
    expect(await catalog.search('  '), isEmpty);
    expect(await catalog.saved([]), isEmpty);
    expect(calls, [{}]);
  });
  const box = [36.2, 36.5, 127.2, 127.6];
  const short = ['a', '시청점', '약국', 36.3512, 127.3863, '대전 서구'];
  test('폐업 대조 후 같은 범위의 캐시에서 핀과 집계가 함께 사라진다', () async {
    var closed = false;
    final catalog = Catalog(
      (p) async => {
        ...meta,
        if (closed) 'version': '2026-12-15T01:00:00Z',
        if (p.isNotEmpty) ...{
          'count': closed ? 0 : 1,
          'items': closed ? null : [short],
          'pins': null,
        },
      },
    );
    for (final street in [true, false]) {
      final result = await catalog.viewport(station, box, {}, street: street);
      expect(result.pins, hasLength(1));
    }
    closed = true;
    await catalog.checkVersion();
    for (final street in [true, false]) {
      final result = await catalog.viewport(station, box, {}, street: street);
      expect(result.pins, isEmpty);
      expect(result.items, isEmpty);
      expect(result.count, 0);
    }
  });

  test('반경 검색은 건물 수를 먼저 받고 현재 목록과 실제 반경만 표시한다', () async {
    final calls = <Map<String, dynamic>>[];
    final catalog = Catalog((p) async {
      calls.add(p);
      if (p['mode'] == 'buildings') {
        return {
          ...meta,
          'buildings': [
            [36.3461, 127.3863, 1],
            [36.3512, 127.3863, 1],
          ],
        };
      }
      return {
        ...meta,
        'items': [short],
      };
    });
    final result = await catalog.nearby(station, 500, {'약국', '주유소'});
    expect(result.items.single.entry.id, 'a');
    expect(result.pins.single.entry.id, 'a');
    expect(result.count, 1);
    expect(calls.first, {
      'mode': 'buildings',
      'box': [36.346, 36.356, 127.38, 127.392],
      'groups': ['약국', '주유소'],
    });
    expect(calls.last['locations'], [
      [36.3512, 127.3863],
    ]);
    await catalog.nearby(station, 500, {'주유소', '약국'});
    expect(calls.length, 2);
  });
  test('한 건물이 두 페이지에 걸쳐도 요청한 40건 이후부터 이어진다', () async {
    final calls = <Map<String, dynamic>>[];
    final catalog = Catalog((p) async {
      calls.add(p);
      if (p['mode'] == 'buildings') {
        return {
          ...meta,
          'buildings': [
            [36.3512, 127.3863, 43],
            [36.353, 127.385, 1],
          ],
        };
      }
      final next = p['skip_rows'] == 40;
      return {
        ...meta,
        'items': [
          for (var i = next ? 40 : 0; i < (next ? 43 : 40); i++)
            ['id$i', ...short.skip(1)],
          if (next) ['other', '매장', '주유소', 36.353, 127.385],
        ],
        'pins': next
            ? null
            : [
                ['other', '매장', '주유소', 36.353, 127.385],
              ],
      };
    });
    final first = await catalog.nearby(station, 3000, {});
    expect(first.items.length, 40);
    expect(first.hasMore, isTrue);
    expect(first.pins.map((h) => h.weight), [43, 1]);
    expect(calls.length, 2);
    final all = first.append(
      await catalog.nearby(station, 3000, {}, offset: 40),
    );
    expect(all.items.map((h) => h.entry.id).toSet().length, 44);
    expect(all.hasMore, isFalse);
    expect(calls.length, 3);
    expect(calls.last['skip_rows'], 40);
  });
  test('이전 검색 취소 시 건물 목록 이후 추가 조회를 보내지 않는다', () async {
    var calls = 0;
    final catalog = Catalog((p) async {
      calls++;
      return {
        ...meta,
        'buildings': [
          [36.3512, 127.3863, 1],
        ],
      };
    });
    await catalog.nearby(station, 300, {}, cancelled: () => true);
    expect(calls, 1);
  });

  test('넓은 지도 첫 페이지의 전체 집계는 다음 목록 페이지에도 유지된다', () async {
    final calls = <Map<String, dynamic>>[];
    final catalog = Catalog((p) async {
      calls.add(p);
      final first = p['skip_rows'] == 0;
      return {
        ...meta,
        'count': 2,
        'items': [
          first ? short : ['b', ...short.skip(1)],
        ],
        'pins': first
            ? [
                [36.3512, 127.3863, 2],
              ]
            : null,
      };
    });
    final groups = {'음식점', '주유소'};
    final page = await catalog.viewport(station, box, groups);
    expect(calls.single, {
      'mode': 'viewport',
      'box': box,
      'groups': ['음식점', '주유소'],
      'skip_rows': 0,
    });
    expect(page.hasMore, true);
    expect(page.pins.single.weight, 2);
    final result = page.append(
      await catalog.viewport(station, box, groups, offset: 1),
    );
    expect(result.items.map((i) => i.entry.id), ['a', 'b']);
    expect(result.pins, same(page.pins));
    expect(result.hasMore, false);
  });

  test('동일 영역의 중복 요청을 합치고 업종, 확대, 버전 변경을 구분한다', () async {
    var calls = 0;
    var version = meta['version'];
    final catalog = Catalog((p) async {
      calls++;
      return {
        ...meta,
        'version': version,
        'count': 1,
        'items': [short],
      };
    });
    await Future.wait([
      catalog.viewport(station, box, {}),
      catalog.viewport(station, box, {}),
    ]);
    await catalog.viewport(station, [36.20000001, ...box.skip(1)], {});
    expect(calls, 1);
    await catalog.viewport(station, box, {'주유소'});
    await catalog.viewport(station, box, {}, street: true);
    expect(calls, 3);
    version = '2027-02-01T00:00:00Z';
    await catalog.checkVersion();
    await catalog.viewport(station, box, {});
    expect(calls, 5);
  });

  test('상세 정보는 선택 시 한 번만 조회하고 실패한 요청은 재시도한다', () async {
    var calls = 0;
    final catalog = Catalog((p) async {
      calls++;
      if (calls == 1) throw Exception('network');
      if (p['mode'] == 'viewport') {
        return {
          ...meta,
          'count': 1,
          'items': [short],
        };
      }
      expect(p, {
        'ids': ['a'],
      });
      return {
        ...meta,
        'items': [
          {...store, 'industry': '한약방', 'address': '상세주소'},
        ],
      };
    });
    await expectLater(catalog.viewport(station, box, {}), throwsException);
    final summary = (await catalog.viewport(
      station,
      box,
      {},
    )).items.first.entry;
    expect(calls, 2);
    expect(summary.industry, isEmpty);
    expect((await catalog.detail(summary)).address, '상세주소');
    expect((await catalog.detail(summary)).industry, '한약방');
    expect(calls, 3);
  });

  test('서버가 갱신된 경우 이전 목록과 다른 버전의 매장을 섞지 않는다', () {
    const old = AreaResult([], [], 5, 'before');
    const updated = AreaResult(
      [Hit(Entry('새 매장', '대전', station), 0)],
      [],
      5,
      'after',
    );
    expect(() => old.append(updated), throwsException);
  });

  test('실행 및 복귀 시 전체 목록을 받지 않고 최신 기준일로 갱신한다', () async {
    var i = 0;
    final catalog = Catalog((p) async {
      expect(p, isEmpty);
      return i++ == 0
          ? meta
          : {...meta, 'date': '2027-02-01', 'version': '2027-02-01T02:00:00Z'};
    });
    await catalog.checkVersion();
    expect(catalog.info!.date, '2026.11.06');
    await catalog.checkVersion();
    expect(catalog.info!.date, '2027.02.01');
  });
}
