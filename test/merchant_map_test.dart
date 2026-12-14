import 'package:flutter/material.dart';
import 'package:flutter_naver_map/flutter_naver_map.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:latlong2/latlong.dart';
import 'package:ontong_map/catalog.dart';
import 'package:ontong_map/merchant_map.dart';

void main() {
  final bounds = NLatLngBounds(
    southWest: const NLatLng(36.350, 127.385),
    northEast: const NLatLng(36.352, 127.387),
  );
  const size = Size(360, 300);
  const hits = [
    Hit(Entry('빵집', '', station), 0),
    Hit(Entry('약국', '', station), 0),
    Hit(Entry('카페', '', LatLng(36.35126, 127.38630)), 1),
    Hit(Entry('영역 밖', '', LatLng(36.36, 127.4)), 1300),
  ];

  test('같은 칸의 숫자 핀이 확대 시 좌표별 상호로 나뉜다', () {
    final overview = visibleGroups(hits, bounds, 16, size);
    expect(merchantCaption(overview.single, 16), '3');
    final detail = visibleGroups(hits, bounds, 18, size);
    expect(detail.map((g) => merchantCaption(g, 18)), ['빵집\n약국', '카페']);
    expect(detail.expand((g) => g), hits.take(3));
  });

  test('한 건물에 매장이 많아도 남은 개수를 표시하고 모든 매장을 보존한다', () {
    final stores = List.generate(7, (i) => Hit(Entry('가게$i', '', station), 0));
    final group = visibleGroups(stores, bounds, 20, size).single;
    expect(merchantCaption(group, 18), endsWith('가게2\n외 4곳'));
    expect(merchantCaption(group, 20), endsWith('가게4\n외 2곳'));
    expect(group, stores);
  });

  test('넓은 지도에서도 화면에 묶인 모든 가맹점 수를 더한다', () {
    const points = [
      Hit(Entry('대표 매장', '', station), 0, weight: 415),
      Hit(Entry('다른 매장', '', station), 0, weight: 326),
      Hit(Entry('단독 매장', '', station), 0),
    ];
    expect(
      merchantCaption(visibleGroups(points, bounds, 12, size).single, 12),
      '742',
    );
    expect(merchantCaption([points.first], 12), '415');
  });
}
