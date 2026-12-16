import 'dart:convert';
import 'package:latlong2/latlong.dart';

import 'catalog.dart';

const regionKey = 'savedRegions.v1';
const filtersKey = 'rememberedFilters.v1';
const radii = [300, 500, 1000, 3000];

/// Keep only an approximate, user-selected map center. No timestamps or GPS history.
class SavedRegion {
  final String name;
  final int lat, lon;
  const SavedRegion._(this.name, this.lat, this.lon);
  factory SavedRegion(String name, LatLng center) => SavedRegion._(
    name.trim(),
    (center.latitude * 1000).round(),
    (center.longitude * 1000).round(),
  );
  Entry get place => Entry(name, '', LatLng(lat / 1000, lon / 1000));
  String encode() => jsonEncode([name, lat, lon]);
  static List<SavedRegion> read(List<String>? values) {
    final result = <String, SavedRegion>{};
    for (final raw in values ?? const <String>[]) {
      try {
        if (jsonDecode(raw) case [String name, int lat, int lon]) {
          if (name.trim().isNotEmpty &&
              lat.abs() <= 90000 &&
              lon.abs() <= 180000) {
            result[name] = SavedRegion._(name, lat, lon);
          }
        }
      } on FormatException {
        continue;
      }
    }
    return result.values.toList();
  }
}

enum Condition {
  categories('업종'),
  payment('결제수단과 상품권 종류'),
  radius('검색 반경'),
  alphabetical('목록 정렬'),
  good('착한가격업소만');

  final String title;
  const Condition(this.title);
}

/// A missing field always means that remembering it is disabled.
class Filters {
  final Set<String> groups;
  final Payment payment;
  final int radius;
  final bool alphabetical, good;
  const Filters({
    this.groups = const {},
    this.payment = Payment.local,
    this.radius = 500,
    this.alphabetical = false,
    this.good = false,
  });
  String description(Condition c) => switch (c) {
    Condition.categories => groups.isEmpty ? '전체 업종' : groups.join(', '),
    Condition.payment =>
      payment == Payment.local
          ? payment.label
          : '${payment.label} · ${payment.type}',
    Condition.radius => formatDistance(radius.toDouble()),
    Condition.alphabetical => alphabetical ? '가나다순' : '거리순',
    Condition.good => good ? '켜짐' : '꺼짐',
  };
  String encode(Set<Condition> enabled) => jsonEncode({
    for (final c in enabled)
      c.name: switch (c) {
        Condition.categories => groups.toList()..sort(),
        Condition.payment => payment.value,
        Condition.radius => radius,
        Condition.alphabetical => alphabetical,
        Condition.good => good,
      },
  });
  static (Filters, Set<Condition>) read(
    String? raw,
    Iterable<String> categories,
  ) {
    Map<String, dynamic> values = {};
    try {
      if (jsonDecode(raw ?? "{}") case Map<String, dynamic> fields) {
        values = fields;
      }
    } on FormatException {
      return (const Filters(), <Condition>{});
    }
    final groups = values['categories'];
    final radius = values['radius'];
    final payment = Payment.values
        .where((p) => p.value == values['payment'])
        .firstOrNull;
    return (
      Filters(
        groups: groups is List
            ? categories.where(groups.contains).toSet()
            : const {},
        radius: radius is int && radii.contains(radius) ? radius : 500,
        payment: payment ?? Payment.local,
        alphabetical: values['alphabetical'] == true,
        good: values['good'] == true,
      ),
      {
        for (final c in Condition.values)
          if (values.containsKey(c.name)) c,
      },
    );
  }
}
