// Opt-in smoke test against the configured public project, never run by flutter test alone.
import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:ontong_map/catalog.dart';

void main() {
  test('공개 가맹점 API 응답 크기 및 중복 전송 검사', () async {
    final config = jsonDecode(
      await File('assets/config/supabase.local.json').readAsString(),
    );
    final base = Uri.parse(config['SUPABASE_URL']);
    final key = config['SUPABASE_PUBLISHABLE_KEY'] as String;
    expect(base.scheme, 'https');
    expect(base.host, endsWith('.supabase.co'));
    expect(key, startsWith('sb_publishable_'));
    final client = HttpClient()..autoUncompress = false;
    addTearDown(() => client.close(force: true));
    var bytes = 0, requests = 0;
    final catalog = Catalog((params) async {
      final api = params.containsKey('mode')
          ? 'ontong_map_v3'
          : 'ontong_catalog_v3';
      final req = await client.postUrl(base.resolve('/rest/v1/rpc/$api'));
      req.followRedirects = false;
      req.headers.contentType = ContentType.json;
      req.headers.set('apikey', key);
      req.headers.set('accept-encoding', 'gzip');
      req.add(utf8.encode(jsonEncode(params)));
      final response = await req.close();
      expect(response.statusCode, 200);
      final body = await response.fold<List<int>>([], (a, b) => a..addAll(b));
      requests++;
      bytes += body.length;
      final plain = response.headers.value('content-encoding') == 'gzip'
          ? gzip.decode(body)
          : body;
      return jsonDecode(utf8.decode(plain)) as Map<String, dynamic>;
    });
    void report(String label) {
      // ignore: avoid_print
      print('$label  $requests requests  $bytes bytes');
      requests = 0;
      bytes = 0;
    }

    await catalog.checkVersion();
    expect(
      catalog.info!.sources.keys,
      containsAll(['points', 'good', 'phoneMin', 'phoneMax']),
    );
    report('version');
    final good = await catalog.goodPriceArea(station, 1000, {});
    expect(good.items, isNotEmpty);
    expect(
      good.items.every((h) => h.meters <= 1000 && h.entry.goodPrice),
      isTrue,
    );
    expect(requests, 1);
    report('착한가격업소 1km ${good.count}건');
    await catalog.goodPriceArea(station, 1000, {});
    expect(requests, 0);
    report('착한가격업소 반복');
    final firstGood = good.items.first.entry;
    final details = await catalog.detail(firstGood);
    expect(details.goodPrice, isTrue);
    final results = await catalog.search(firstGood.name);
    expect(results.any((e) => e.id == firstGood.id && e.goodPrice), isTrue);
    report('착한가격업소 상세와 이름 검색');
    for (final radius in [500, 3000]) {
      final first = await catalog.nearby(station, radius, {});
      expect(first.items.length, 40);
      expect(first.pins.fold<int>(0, (n, p) => n + p.weight), first.count);
      expect(first.items.every((h) => h.meters <= radius), true);
      report('시청역 ${radius}m ${first.count}건');
      await catalog.nearby(station, radius, {});
      expect(requests, 0);
      final page = await catalog.nearby(station, radius, {}, offset: 40);
      final combined = first.append(page);
      expect(combined.items.map((e) => e.entry.id).toSet().length, 80);
      report('목록 추가');
    }
    const box = [36.32, 36.41, 127.32, 127.46];
    final food = await catalog.viewport(station, box, {'음식점'});
    expect(food.pins.fold<int>(0, (n, p) => n + p.weight), food.count);
    report('음식점 ${food.count}건');
    await catalog.viewport(station, box, {'음식점'});
    expect(requests, 0);
    final entry = await catalog.detail(food.items.first.entry);
    expect(entry.industry, isNotEmpty);
    expect(entry.id, food.items.first.entry.id);
    report('상세');
    await catalog.detail(food.items.first.entry);
    expect(requests, 0);
    report('상세 반복');
  }, timeout: const Timeout(Duration(seconds: 90)));
}
