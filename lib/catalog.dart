import 'dart:convert';
import 'dart:io';
import 'dart:math' as math;
import 'package:flutter/services.dart';
import 'package:latlong2/latlong.dart';
import 'package:path/path.dart' as p;
import 'package:sqflite/sqflite.dart';

const station = LatLng(36.351256, 127.3862931);

const distance = Distance(roundResult: false);

enum Payment {
  local(1),
  onnuri(6),
  both(7),
  paper(2),
  digital(4),
  bothPaper(3),
  bothDigital(5);

  final int value;
  const Payment(this.value);
  bool get requireLocal => value.isOdd;
  Payment get group => this == local
      ? local
      : requireLocal
      ? both
      : onnuri;
  String get label => switch (group) {
    local => '대전 지역화폐',
    both => '둘 다 가능',
    _ => '온누리상품권',
  };
  String get type => switch (value & 6) {
    2 => '지류형',
    4 => '디지털형',
    _ => '전체',
  };
  Payment withType(int mask) =>
      values.firstWhere((p) => p.value == ((value & 1) | mask));
  bool accepts(int bits) =>
      (!requireLocal || bits.isOdd) &&
      (this == local || (value & bits & 6) != 0);
}

class Entry {
  final int bits;
  final String market;
  bool get local => bits.isOdd;
  bool get onnuri => bits & 6 != 0;
  String get types =>
      [if (bits & 2 != 0) '지류형', if (bits & 4 != 0) '디지털형'].join('·');
  final bool goodPrice;
  final String? phoneDate, alias;
  bool isSaved(Set<String> favorites) =>
      favorites.contains(id) || favorites.contains(alias);
  final String name, address, category, industry;
  final String? id;
  final String? phone;
  final LatLng? point;
  const Entry(
    this.name,
    this.address,
    this.point, {
    this.id,
    this.bits = 1,
    this.market = '',
    this.alias,
    this.goodPrice = false,
    this.phoneDate,
    this.phone,
    this.category = '',
    this.industry = '',
  });
  factory Entry.fromRow(Map<String, Object?> r) => Entry(
    r['name'] as String,
    (r['address'] ?? r['detail']) as String,
    r['lat'] == null
        ? null
        : LatLng((r['lat'] as num).toDouble(), (r['lon'] as num).toDouble()),
    id: r['id'] as String?,
    bits: r['bits'] as int? ?? 1,
    market: r['market'] as String? ?? '',
    alias: r['alias'] as String?,
    goodPrice: r['id'] != null && r['good'] == true,
    phoneDate: (r['phoneDate'] as String?)?.replaceAll('-', '.'),
    phone: r['phone'] as String?,
    category: r['category'] as String? ?? '',
    industry: r['industry'] as String? ?? '',
  );
}

enum SearchMatch {
  name('상호·장소'),
  address('주소·건물');

  final String label;
  const SearchMatch(this.label);
}

final _whitespace = RegExp(r'\s+');
final _leadingSymbols = RegExp(r'^[^가-힣ㄱ-ㅎㅏ-ㅣa-z0-9]+');
String _compact(String text) => text.replaceAll(_whitespace, '').toLowerCase();

final _businessPrefix = RegExp(r'^(?:㈜|\(주\)|주식회사|\(유\)|유한회사)');
String _sortName(String text) {
  final compact = _compact(text);
  final clean = compact
      .replaceFirst(_businessPrefix, '')
      .replaceFirst(_leadingSymbols, '');
  return clean.isEmpty ? compact : clean;
}

int _initialGroup(String text) {
  if (text.isEmpty) return 3;
  final first = text.codeUnitAt(0);
  if (first >= 0xac00 && first <= 0xd7a3 ||
      first >= 0x3131 && first <= 0x3163) {
    return 0;
  }
  if (first >= 97 && first <= 122) return 1;
  if (first >= 48 && first <= 57) return 2;
  return 3;
}

/// Korean names first, then Latin, numbers and symbols. Never use the
/// server's hash order as the primary order for a building.
int compareMerchantNames(Entry a, Entry b) {
  final left = _sortName(a.name), right = _sortName(b.name);
  final group = _initialGroup(left).compareTo(_initialGroup(right));
  if (group != 0) return group;
  final name = left.compareTo(right);
  if (name != 0) return name;
  final address = a.address.compareTo(b.address);
  if (address != 0) return address;
  return (a.id ?? '').compareTo(b.id ?? '');
}

/// Show all name matches together. An address match is only a fallback
/// when the name does not contain the query.
Map<SearchMatch, List<Entry>> groupSearchResults(
  String input,
  List<Entry> rows,
) {
  final q = _compact(input);
  if (q.isEmpty) return {};
  final exact = <Entry>[], prefix = <Entry>[], partial = <Entry>[];
  final addresses = <Entry>[];
  for (final e in rows) {
    final name = _compact(e.name);
    if (name == q) {
      exact.add(e);
    } else if (name.startsWith(q)) {
      prefix.add(e);
    } else if (name.contains(q)) {
      partial.add(e);
    } else if (_compact(e.address).contains(q) ||
        _compact(e.market).contains(q)) {
      addresses.add(e);
    }
  }
  // Keep places ahead of merchants within each tier, then sort by name.
  int compareResults(Entry a, Entry b) {
    if ((a.id == null) != (b.id == null)) return a.id == null ? -1 : 1;
    return compareMerchantNames(a, b);
  }

  for (final group in [exact, prefix, partial, addresses]) {
    group.sort(compareResults);
  }
  final names = [...exact, ...prefix, ...partial];
  return {
    if (names.isNotEmpty) SearchMatch.name: names,
    if (addresses.isNotEmpty) SearchMatch.address: addresses,
  };
}

class Hit {
  final Entry entry;
  final double meters;
  final int weight;
  const Hit(this.entry, this.meters, {this.weight = 1});
}

// Never reorder the server's pages or the list used to draw map pins.
List<Hit> orderedHits(List<Hit> items, {required bool alphabetical}) {
  return [...items]..sort((a, b) {
    if (!alphabetical) {
      final order = a.meters.compareTo(b.meters);
      if (order != 0) return order;
    }
    return compareMerchantNames(a.entry, b.entry);
  });
}

class AreaResult {
  final List<Hit> items;
  final List<Hit> pins;
  final int count;
  final String version;

  // Rows consumed in the grid, including entries outside the actual viewport.
  final int? nextGridRow;
  const AreaResult(
    this.items,
    this.pins,
    this.count,
    this.version, {
    this.nextGridRow,
  });
  bool get hasMore => items.length < count;

  AreaResult append(AreaResult page) {
    if (version != page.version || count != page.count || page.items.isEmpty) {
      throw const HttpException('Catalog changed while loading list');
    }
    return AreaResult(
      [...items, ...page.items],
      pins,
      count,
      version,
      nextGridRow: page.nextGridRow,
    );
  }
}

String formatDistance(double m) =>
    m < 1000 ? '${m.round()}m' : '${(m / 1000).toStringAsFixed(1)}km';

class CatalogInfoData {
  final String date, version;
  final String? licenseCheck;
  final Map<String, dynamic> sources;
  String sourceDate(String key) =>
      (sources[key] as String?)?.replaceAll('-', '.') ?? '확인 전';
  final int total, mapped;
  CatalogInfoData.fromJson(
    Map<String, dynamic> data, [
    CatalogInfoData? previous,
  ]) : sources =
           data['sources'] as Map<String, dynamic>? ??
           (previous?.version == data['version']
               ? previous!.sources
               : const {}),
       date = (data['date'] as String).replaceAll('-', '.'),
       licenseCheck = (data['licenseCheck'] as String?)?.replaceAll('-', '.'),
       version = data['version'] as String,
       total = data['total'] as int,
       mapped = data['mapped'] as int;
}

typedef CatalogRequest =
    Future<Map<String, dynamic>> Function(Map<String, dynamic> params);

class Catalog {
  final CatalogRequest request;
  final void Function()? _close;
  CatalogInfoData? info;
  Catalog(this.request, [this._close]);

  static Future<Catalog> open() async {
    // Remove only the read-only data files copied by earlier preview builds.
    final dir = await getDatabasesPath();
    for (final v in ['v1', 'v2']) {
      final path = p.join(dir, 'ontong-20261106-semas202506-$v.db');
      if (await databaseExists(path)) await deleteDatabase(path);
      final partial = File('$path.part');
      if (await partial.exists()) await partial.delete();
    }
    final config = jsonDecode(
      await rootBundle.loadString('assets/config/supabase.local.json'),
    );
    final endpoint = Uri.parse(config['SUPABASE_URL'] as String);
    final key = config['SUPABASE_PUBLISHABLE_KEY'] as String;
    if (endpoint.scheme != 'https' ||
        !endpoint.host.endsWith('.supabase.co') ||
        !key.startsWith('sb_publishable_')) {
      throw const FormatException('Invalid public Supabase configuration');
    }
    final client = HttpClient()..connectionTimeout = const Duration(seconds: 8);
    Future<Map<String, dynamic>> send(Map<String, dynamic> params) async {
      final req = await client.postUrl(
        endpoint.resolve(switch (params['mode']) {
          null => '/rest/v1/rpc/ontong_catalog_v3',
          'viewport' || 'street' => '/rest/v1/rpc/ontong_view_v4',
          _ => '/rest/v1/rpc/ontong_map_v3',
        }),
      );
      req.followRedirects = false;
      req.headers.contentType = ContentType.json;
      req.headers.set('apikey', key);
      req.add(utf8.encode(jsonEncode(params)));
      final response = await req.close();
      final data = await response.transform(utf8.decoder).join();
      if (response.statusCode != 200) {
        throw HttpException('Catalog HTTP ${response.statusCode}');
      }
      return jsonDecode(data) as Map<String, dynamic>;
    }

    return Catalog(
      (params) => send(params).timeout(const Duration(seconds: 15)),
      () => client.close(force: true),
    );
  }

  // Session-only LRU. Version checks always reach the server.
  final _cache = <String, ({DateTime expires, Map<String, dynamic> data})>{};
  final _inFlight = <String, Future<Map<String, dynamic>>>{};
  static const pageSize = 40;

  void close() {
    _cache.clear();
    _close?.call();
  }

  Future<Map<String, dynamic>> _read(Map<String, dynamic> params) {
    final key = jsonEncode(params);
    final cached = _cache.remove(key);
    if (cached != null && cached.expires.isAfter(DateTime.now())) {
      _cache[key] = cached;
      return Future.value(cached.data);
    }
    return _inFlight.putIfAbsent(
      key,
      () => _fetch(params, params.isEmpty ? null : key).whenComplete(() {
        _inFlight.remove(key);
      }),
    );
  }

  Future<Map<String, dynamic>> _fetch(
    Map<String, dynamic> params,
    String? key,
  ) async {
    final data = await request(params);
    final next = CatalogInfoData.fromJson(data, info);
    final current = info;
    if (current != null && next.version != current.version) {
      if (DateTime.parse(
        next.version,
      ).isBefore(DateTime.parse(current.version))) {
        throw const HttpException('Stale catalog response');
      }
      _cache.clear();
    }
    info = next;
    if (key != null) {
      while (_cache.length >= 32) {
        _cache.remove(_cache.keys.first);
      }
      _cache[key] = (
        expires: DateTime.now().add(const Duration(minutes: 10)),
        data: data,
      );
    }
    return data;
  }

  Future<void> checkVersion() async {
    await _read({});
  }

  static Hit _cluster(LatLng center, LatLng point, int weight) {
    final entry = Entry(
      '',
      '',
      point,
      id: 'cell-${point.latitude}-${point.longitude}',
    );
    return Hit(entry, distance(center, point), weight: weight);
  }

  static List<Hit> _decode(
    LatLng center,
    List? rows,
    List? marked, {
    bool allGood = false,
  }) {
    final goodIds = marked?.toSet() ?? const <String>{};
    if (rows == null) return [];
    return rows.map((row) {
      if (row.length == 3) {
        return _cluster(
          center,
          LatLng((row[0] as num).toDouble(), (row[1] as num).toDouble()),
          row[2] as int,
        );
      }
      final point = LatLng(
        (row[3] as num).toDouble(),
        (row[4] as num).toDouble(),
      );
      final entry = Entry(
        row[1],
        row.length > 5 ? row[5] : '',
        point,
        id: row[0],
        bits: row.length > 6 ? row[6] as int : 1,
        goodPrice:
            allGood ||
            (row.length > 7 && row[7] == true) ||
            goodIds.contains(row[0]),
        category: row[2],
      );
      return Hit(entry, distance(center, point));
    }).toList();
  }

  // Match the one-cell edge strip in ontong_view_v4. Never round inward.
  static List<double> _grid(List<double> box) => [
    for (var i = 0; i < 4; i++)
      (i.isEven ? (box[i] * 1000).floor() : (box[i] * 1000).ceil()) / 1000,
  ];

  static bool _inside(LatLng p, List<double> box) =>
      p.latitude >= box[0] &&
      p.latitude <= box[1] &&
      p.longitude >= box[2] &&
      p.longitude <= box[3];

  Future<AreaResult> viewport(
    LatLng center,
    List<double> box,
    Set<String> groups, {
    Payment payment = Payment.local,
    int offset = 0,
    bool street = false,
    AreaResult? previous,
    bool Function()? cancelled,
  }) async {
    final grid = _grid(box);
    final categories = groups.toList()..sort();
    bool visible(Hit hit) => _inside(hit.entry.point!, box);
    var cursor = previous?.nextGridRow ?? offset;
    var count = previous?.count;
    String? version = previous?.version;
    var pins = <Hit>[];
    while (true) {
      final data = await _read({
        if (payment != Payment.local) 'pay': payment.value,
        'mode': street ? 'street' : 'viewport',
        'box': grid,
        'groups': categories,
        'skip_rows': cursor,
      });
      final current = data['version'] as String;
      if (version != null && version != current) {
        if (previous != null) return AreaResult([], [], 0, current);
        throw const HttpException('Catalog changed during search');
      }
      version = current;
      final rows = _decode(center, data['items'], data['goodIds']);
      final total = data['count'] as int;
      if (cursor == 0) {
        final allPins = data['pins'] == null
            ? rows
            : _decode(center, data['pins'], data['goodIds']);
        pins = allPins.where(visible).toList();
        final excluded = allPins
            .where((h) => !visible(h))
            .fold<int>(0, (n, h) => n + h.weight);
        count = total - excluded;
      }
      cursor += rows.length;
      final items = rows.where(visible).toList();
      // Skip a page entirely in the padding, never fetch extra pages just
      // to fill a partial page. Cancel as soon as a new query supersedes it.
      if (items.isNotEmpty ||
          rows.isEmpty ||
          cursor >= total ||
          count == offset ||
          (cancelled?.call() ?? false)) {
        return AreaResult(
          items,
          pins,
          count ?? total,
          current,
          nextGridRow: cursor,
        );
      }
    }
  }

  /// Only send an outward-rounded area. The exact radius stays on the device.
  Future<AreaResult> goodPriceArea(
    LatLng center,
    int radius,
    Set<String> groups, {
    Payment payment = Payment.local,
    List<double>? bounds,
  }) async {
    final dy = radius / 110000;
    final dx = dy / math.max(.01, math.cos(center.latitude * math.pi / 180));
    final box =
        bounds ??
        [
          center.latitude - dy,
          center.latitude + dy,
          center.longitude - dx,
          center.longitude + dx,
        ];
    final data = await _read({
      if (payment != Payment.local) 'pay': payment.value,
      'mode': 'good',
      'groups': groups.toList()..sort(),
      'box': _grid(box),
    });
    final hits = _decode(center, data['items'], null, allGood: true).where((
      hit,
    ) {
      if (groups.isNotEmpty && !groups.contains(hit.entry.category)) {
        return false;
      }
      if (bounds == null) return hit.meters <= radius;
      return _inside(hit.entry.point!, box);
    }).toList();
    return AreaResult(hits, hits, hits.length, data['version'] as String);
  }

  Future<AreaResult> nearby(
    LatLng center,
    int radius,
    Set<String> groups, {
    Payment payment = Payment.local,
    int offset = 0,
    bool Function()? cancelled,
  }) async {
    final dy = radius / 110000;
    final dx = dy / math.max(.01, math.cos(center.latitude * math.pi / 180));
    final area = [
      center.latitude - dy,
      center.latitude + dy,
      center.longitude - dx,
      center.longitude + dx,
    ];
    final box = _grid(area);
    final categories = groups.toList()..sort();
    final index = await _read({
      if (payment != Payment.local) 'pay': payment.value,
      'mode': 'buildings',
      'box': box,
      'groups': categories,
    });
    final version = index['version'] as String;
    if (cancelled?.call() ?? false) return AreaResult([], [], 0, version);

    // Keep the precise GPS coordinates on-device. The index contains only
    // public building coordinates and counts, never full merchant rows.
    final buildings = <({LatLng point, int count, double meters})>[];
    var count = 0;
    for (final row in (index['buildings'] as List? ?? const [])) {
      final point = LatLng(
        (row[0] as num).toDouble(),
        (row[1] as num).toDouble(),
      );
      final meters = distance(center, point);
      if (meters > radius) continue;
      final n = row[2] as int;
      buildings.add((point: point, count: n, meters: meters));
      count += n;
    }
    if (offset >= count) return AreaResult([], [], count, version);
    buildings.sort((a, b) {
      final byDistance = a.meters.compareTo(b.meters);
      if (byDistance != 0) return byDistance;
      final byLat = a.point.latitude.compareTo(b.point.latitude);
      return byLat != 0
          ? byLat
          : a.point.longitude.compareTo(b.point.longitude);
    });

    final cells = <(int, int), ({LatLng point, int count})>{};
    final locations = <LatLng>[];
    var skip = offset, needed = pageSize;
    for (final b in buildings) {
      if (offset == 0) {
        final x = ((b.point.longitude - area[2]) * 6 / dx).floor().clamp(0, 11);
        final y = ((b.point.latitude - area[0]) * 6 / dy).floor().clamp(0, 11);
        final key = (x, y);
        final prior = cells[key];
        cells[key] = (
          point: prior?.point ?? b.point,
          count: (prior?.count ?? 0) + b.count,
        );
      }
      if (needed <= 0) continue;
      if (skip >= b.count && locations.isEmpty) {
        skip -= b.count;
      } else {
        needed -= b.count - (locations.isEmpty ? skip : 0);
        locations.add(b.point);
      }
    }
    List<double> pair(LatLng p) => [p.latitude, p.longitude];
    final page = await _read({
      if (payment != Payment.local) 'pay': payment.value,
      'mode': 'locations',
      'groups': categories,
      'locations': locations.map(pair).toList(),
      'skip_rows': skip,
      'preview': [
        for (final cell in cells.values)
          if (cell.count == 1 && !locations.contains(cell.point))
            pair(cell.point),
      ],
    });
    if (version != page['version']) {
      throw const HttpException('Catalog changed during search');
    }
    final items = _decode(center, page['items'], page['goodIds']);
    final singles = {
      for (final hit in [
        ...items,
        ..._decode(center, page['pins'], page['goodIds']),
      ])
        hit.entry.point!: hit,
    };
    final pins = [
      for (final cell in cells.values)
        if (cell.count == 1)
          singles[cell.point]!
        else
          _cluster(center, cell.point, cell.count),
    ];
    return AreaResult(items, pins, count, version);
  }

  Future<Entry> detail(Entry entry) async {
    if (entry.industry.isNotEmpty || entry.id == null) return entry;
    final results = await _entries({
      'ids': [entry.id!],
    });
    if (results.isEmpty) throw const HttpException('Merchant no longer listed');
    return results.single;
  }

  Future<List<Entry>> _entries(Map<String, dynamic> params) async {
    final data = await _read(params);
    return [for (final row in data['items'] as List) Entry.fromRow(row)];
  }

  Future<List<Entry>> search(
    String input, {
    Payment payment = Payment.local,
  }) async {
    final q = input.trim();
    if (q.isEmpty) return [];
    return _entries({
      'keyword': q,
      if (payment != Payment.local) 'pay': payment.value,
    });
  }

  Future<List<Entry>> saved(Iterable<String> ids) async {
    final list = ids.toList();
    final records = <Entry>[];
    for (var i = 0; i < list.length; i += 200) {
      records.addAll(await _entries({'ids': list.skip(i).take(200).toList()}));
    }
    return {for (final e in records) e.id: e}.values.toList()
      ..sort(compareMerchantNames);
  }
}
