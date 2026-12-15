import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ontong_map/catalog.dart';
import 'package:ontong_map/components.dart';
import 'package:ontong_map/good_price_data.dart';

void main() {
  test('주변 목록 정렬을 바꿔도 지도와 서버 페이지 순서는 유지된다', () {
    const a = Hit(Entry('가게', '나동', station), 300);
    const b = Hit(Entry('한식당', '가동', station), 5);
    const c = Hit(Entry('가게', '가동', station), 10);
    final area = const AreaResult(
      [b, a],
      [b],
      3,
      'v',
    ).append(const AreaResult([c], [], 3, 'v'));
    expect(orderedHits(area.items, alphabetical: true), [c, a, b]);
    expect(orderedHits(area.items, alphabetical: false), [b, c, a]);
    expect(area.items, [b, a, c]);
    expect(area.pins, [b]);
  });

  final id = goodPriceCells.keys.firstWhere((k) => goodPriceCells[k] != null);
  final cell = goodPriceCells[id]!;
  final lat = (cell.$1 + .5) / 100, lon = (cell.$2 + .5) / 100;
  final row = {
    'id': id,
    'name': '가나',
    'address': '서구',
    'category': '음식점',
    'lat': lat,
    'lon': lon,
  };
  Map<String, dynamic> response(List items) => {
    'items': items,
    'version': 'v1',
    'date': '2026-11-06',
    'total': 500,
    'mapped': 400,
  };

  test('착한가격업소는 서버가 반환한 매장만 반경·화면·업종에 맞춰 표시한다', () async {
    int calls = 0;
    final catalog = Catalog((args) async {
      calls++;
      expect(args['ids'], contains(id));
      return response([
        row,
        {...row, 'id': 'other'},
      ]);
    });
    final point = Entry.fromRow(row).point!;
    final area = await catalog.goodPriceArea(point, 300, {'음식점'});
    expect(area.items.single.entry.id, id);
    expect(area.pins.single.entry.id, id);
    expect((await catalog.goodPriceArea(point, 300, {'주유소'})).count, 0);
    expect(
      (await catalog.goodPriceArea(
        point,
        300,
        {},
        bounds: [lat + .001, lat + .002, lon - .001, lon + .001],
      )).count,
      0,
    );
    expect(calls, 1);
    final closed = Catalog((_) async => response([]));
    expect((await closed.goodPriceArea(point, 500, {})).pins, isEmpty);
  });

  test('같은 격자라도 지정 반경과 지도 경계를 넘는 매장은 핀·목록·개수에서 제외한다', () async {
    final center = Entry.fromRow(row).point!;
    final catalog = Catalog(
      (_) async => response([
        {...row, 'lat': lat + .0035},
      ]),
    );
    final small = await catalog.goodPriceArea(center, 300, {});
    expect(small.items, isEmpty);
    expect(small.pins, isEmpty);
    expect(small.count, 0);
    expect((await catalog.goodPriceArea(center, 500, {})).count, 1);
    final box = [lat, lat + .0035, lon - .001, lon + .001];
    expect(
      (await catalog.goodPriceArea(center, 300, {}, bounds: box)).count,
      1,
    );
    box[1] -= .00001;
    final cropped = await catalog.goodPriceArea(center, 3000, {}, bounds: box);
    expect(cropped.items, isEmpty);
    expect(cropped.pins, isEmpty);
    expect(cropped.count, 0);
  });

  test('대전 전체 화면에서도 요청당 200개를 넘지 않는다', () async {
    final requested = <String>[];
    final catalog = Catalog((args) async {
      final ids = args['ids'] as List<String>;
      expect(ids.length, lessThanOrEqualTo(200));
      requested.addAll(ids);
      return response([]);
    });
    await catalog.goodPriceArea(station, 500, {}, bounds: [36, 37, 127, 128]);
    expect(
      requested,
      goodPriceCells.keys.where((k) => goodPriceCells[k] != null),
    );
  });

  testWidgets('같은 상호 검색 시 일치한 가맹점에만 착한가격업소 배지가 표시된다', (t) async {
    t.view.physicalSize = const Size(320, 600);
    t.view.devicePixelRatio = 1;
    addTearDown(t.view.resetPhysicalSize);
    addTearDown(t.view.resetDevicePixelRatio);
    final catalog = Catalog(
      (_) async => response([
        row,
        {...row, 'id': 'other'},
        {...row, 'id': null},
      ]),
    );
    await t.pumpWidget(MaterialApp(home: Lookup(catalog, const [], (_) {})));
    await t.enterText(find.byType(TextField), '가나');
    await t.pump(const Duration(milliseconds: 351));
    await t.pumpAndSettle();
    expect(find.byType(StoreRow), findsNWidgets(3));
    expect(find.text('착한가격업소'), findsOneWidget);
    expect(
      t
          .widget<StoreRow>(
            find.ancestor(
              of: find.byType(GoodPriceBadge),
              matching: find.byType(StoreRow),
            ),
          )
          .entry
          .id,
      id,
    );
    expect(t.takeException(), isNull);
  });

  testWidgets('좁은 화면에서 거리순·가나다순 및 지정 업소 선택', (t) async {
    bool sort = false, filter = false;
    await t.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: SizedBox(
            width: 320,
            child: NearbyControls(
              alphabetical: false,
              goodPriceOnly: false,
              onSort: (v) => sort = v,
              onFilter: (v) => filter = v,
            ),
          ),
        ),
      ),
    );
    await t.tap(find.text('가나다순'));
    expect(sort, isTrue);
    await t.tap(find.text('거리순'));
    expect(sort, isFalse);
    await t.tap(find.text('착한가격업소만'));
    expect(filter, isTrue);
    expect(t.takeException(), isNull);
  });
}
