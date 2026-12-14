import 'dart:async';
import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';
import 'brand.dart';
import 'catalog.dart';

const styles = <String, (IconData, Color)>{
  '음식점': (Icons.restaurant_rounded, Color(0xffad4d30)),
  '카페·빵집': (Icons.local_cafe_rounded, Color(0xff87592b)),
  '편의점·마트': (Icons.storefront_rounded, Color(0xff276eaa)),
  '약국': (Icons.local_pharmacy_rounded, Color(0xff287656)),
  '병원': (Icons.local_hospital_rounded, Color(0xffa4435a)),
  '교육': (Icons.school_rounded, Color(0xff6656a2)),
  '미용': (Icons.content_cut_rounded, Color(0xff995375)),
  '주유소': (Icons.local_gas_station_rounded, Color(0xff775f20)),
  '기타': (Icons.shopping_bag_outlined, Color(0xff4d6563)),
  '충전소': (Icons.ev_station_rounded, Color(0xff287656)),
};
Future<void> openLink(BuildContext context, Uri uri) async {
  try {
    if (await launchUrl(uri, mode: LaunchMode.externalApplication)) return;
  } catch (_) {}
  if (context.mounted) {
    ScaffoldMessenger.of(
      context,
    ).showSnackBar(const SnackBar(content: Text('링크를 열 수 없습니다.')));
  }
}

class StoreContact extends StatelessWidget {
  final Entry store;
  final Future<void> Function(BuildContext, Uri) open;
  const StoreContact(this.store, {super.key, this.open = openLink});

  // Only allow formatted business numbers. Never forward dialer control codes.
  static final _number = RegExp(
    r'^(?:042-[2-9]\d{2,3}-\d{4}|070-\d{4}-\d{4}|050[2-8]-\d{3,4}-\d{4}|1[568]\d{2}-\d{4})$',
  );

  @override
  Widget build(BuildContext context) {
    final phone = store.phone;
    if (phone != null && _number.hasMatch(phone)) {
      return SizedBox(
        width: double.infinity,
        child: FilledButton.icon(
          onPressed: () => open(
            context,
            Uri(scheme: 'tel', path: phone.replaceAll('-', '')),
          ),
          icon: const Icon(Icons.call_rounded, size: 19),
          label: Text('전화하기  $phone', textAlign: TextAlign.center),
        ),
      );
    }
    // Drop floor/unit details. Keep the district and building to distinguish branches.
    final address = store.address.split(RegExp(r'[,（(]')).first.trim();
    final query = '$address ${store.name}'.trim();
    return SizedBox(
      width: double.infinity,
      child: OutlinedButton.icon(
        onPressed: () => open(
          context,
          Uri(
            scheme: 'https',
            host: 'map.naver.com',
            pathSegments: ['p', 'search', query],
          ),
        ),
        icon: const Icon(Icons.open_in_new_rounded, size: 18),
        label: const Text('네이버에서 업체 정보 보기', textAlign: TextAlign.center),
      ),
    );
  }
}

class StoreRow extends StatelessWidget {
  final Entry entry;
  final String? trailing;
  final VoidCallback onTap;
  const StoreRow(this.entry, {super.key, required this.onTap, this.trailing});
  @override
  Widget build(BuildContext context) {
    final (icon, color) =
        styles[entry.category] ?? (Icons.place_outlined, brandTeal);
    return ListTile(
      onTap: onTap,
      contentPadding: const EdgeInsets.symmetric(horizontal: 18, vertical: 2),
      leading: Container(
        width: 40,
        height: 40,
        decoration: BoxDecoration(
          color: color.withValues(alpha: .10),
          borderRadius: BorderRadius.circular(13),
        ),
        child: Icon(icon, color: color, size: 21),
      ),
      title: Text(
        entry.name,
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: const TextStyle(fontWeight: FontWeight.w700, color: brandInk),
      ),
      subtitle: Text(
        entry.address.isEmpty ? entry.category : entry.address,
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: const TextStyle(fontSize: 12, color: brandMuted),
      ),
      trailing: trailing == null
          ? const Icon(Icons.chevron_right, size: 18)
          : Text(
              trailing!,
              style: const TextStyle(
                color: brandTeal,
                fontWeight: FontWeight.w700,
              ),
            ),
    );
  }
}

class Lookup extends StatefulWidget {
  final Catalog catalog;
  final List<String> recent;
  final void Function(String) remember;
  const Lookup(this.catalog, this.recent, this.remember, {super.key});
  @override
  State<Lookup> createState() => _LookupState();
}

class _LookupState extends State<Lookup> {
  final field = TextEditingController();
  Timer? timer;
  List<Entry> results = [];
  bool busy = false, failed = false;
  int revision = 0;
  void search(String value) {
    final token = ++revision;
    timer?.cancel();
    setState(() {
      results = [];
      busy = value.trim().isNotEmpty;
      failed = false;
    });
    if (!busy) return;
    timer = Timer(const Duration(milliseconds: 350), () async {
      try {
        final entries = await widget.catalog.search(value);
        if (mounted && token == revision) {
          setState(() {
            results = entries;
            busy = false;
          });
        }
      } catch (_) {
        if (mounted && token == revision) {
          setState(() {
            busy = false;
            failed = true;
          });
        }
      }
    });
  }

  @override
  void dispose() {
    timer?.cancel();
    field.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final empty = field.text.trim().isEmpty;
    return Scaffold(
      appBar: AppBar(title: const Text('장소·가맹점 검색')),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 6, 16, 12),
            child: TextField(
              autofocus: true,
              controller: field,
              onChanged: search,
              decoration: InputDecoration(
                hintText: '상호명, 동네 또는 도로명',
                prefixIcon: const Icon(Icons.search),
                suffixIcon: empty
                    ? null
                    : IconButton(
                        tooltip: '검색어 지우기',
                        onPressed: () {
                          field.clear();
                          search('');
                        },
                        icon: const Icon(Icons.close),
                      ),
              ),
            ),
          ),
          if (busy) const LinearProgressIndicator(),
          Expanded(
            child: empty
                ? ListView(
                    padding: const EdgeInsets.all(18),
                    children: [
                      Text(
                        widget.recent.isEmpty ? '장소 바로 찾기' : '최근 검색',
                        style: const TextStyle(fontWeight: FontWeight.bold),
                      ),
                      const SizedBox(height: 10),
                      Wrap(
                        spacing: 8,
                        children:
                            (widget.recent.isEmpty
                                    ? ['대전역', '둔산동', '시청역']
                                    : widget.recent)
                                .map(
                                  (s) => ActionChip(
                                    label: Text(s),
                                    onPressed: () {
                                      field.text = s;
                                      search(s);
                                    },
                                  ),
                                )
                                .toList(),
                      ),
                    ],
                  )
                : results.isEmpty
                ? Center(
                    child: Text(
                      busy
                          ? '검색 중…'
                          : failed
                          ? '검색에 실패했습니다. 다시 입력해 주세요.'
                          : '일치하는 장소나 가맹점이 없습니다.',
                    ),
                  )
                : ListView.separated(
                    keyboardDismissBehavior:
                        ScrollViewKeyboardDismissBehavior.onDrag,
                    itemCount: results.length,
                    separatorBuilder: (_, __) =>
                        const Divider(height: 1, indent: 75),
                    itemBuilder: (_, i) {
                      final e = results[i];
                      return StoreRow(
                        e,
                        trailing: e.id == null
                            ? '장소'
                            : e.point == null
                            ? '위치 미확인'
                            : '가맹점',
                        onTap: () {
                          widget.remember(field.text.trim());
                          Navigator.pop(context, e);
                        },
                      );
                    },
                  ),
          ),
        ],
      ),
    );
  }
}

class CatalogInfo extends StatelessWidget {
  final CatalogInfoData? info;
  const CatalogInfo({super.key, this.info});
  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('앱과 데이터')),
    body: ListView(
      padding: const EdgeInsets.all(20),
      children: [
        Image.asset('assets/logo.png', height: 70),
        const SizedBox(height: 12),
        const Text(
          '온통대전-온통쓸지도',
          textAlign: TextAlign.center,
          style: TextStyle(fontWeight: FontWeight.w900, fontSize: 22),
        ),
        const SizedBox(height: 6),
        const Text('대전광역시 공공데이터를 활용한 민간 가맹점 지도', textAlign: TextAlign.center),
        const SizedBox(height: 28),
        const Text(
          '가맹점 정보',
          style: TextStyle(fontWeight: FontWeight.bold, fontSize: 18),
        ),
        Text(
          info == null
              ? '자료 기준일 확인 전'
              : '${info!.date} 기준 가맹점 ${info!.total}곳 중 건물 위치가 확인된 ${info!.mapped}곳을 지도에 표시합니다.',
        ),
        const Text(
          '대전시가 분기별로 공개하는 자료를 하루 두 번 확인합니다. 결제와 캐시백 적용 여부는 방문 전 매장에 확인해 주세요.',
        ),
        ListTile(
          contentPadding: EdgeInsets.zero,
          title: const Text('대전광역시 · 온통대전 가맹점 정보'),
          trailing: const Icon(Icons.open_in_new),
          onTap: () => openLink(
            context,
            Uri.parse('https://www.data.go.kr/data/15178402/fileData.do'),
          ),
        ),
        const Divider(),
        const Text(
          '지도 위치',
          style: TextStyle(fontWeight: FontWeight.bold, fontSize: 18),
        ),
        const Text(
          '소상공인시장진흥공단 상가(상권)정보 대전 자료(2025년 6월)의 도로명과 건물번호를 대조했습니다. 핀은 건물 단위 위치입니다. 역 출입구는 대전교통공사 엘리베이터 위치정보를 사용합니다.',
        ),
        for (final (title, url) in [
          ('상가(상권)정보', 'https://www.data.go.kr/data/15083033/fileData.do'),
          ('역 출입구 자료', 'https://www.data.go.kr/data/15043922/fileData.do'),
        ])
          ListTile(
            contentPadding: EdgeInsets.zero,
            title: Text(title),
            trailing: const Icon(Icons.open_in_new),
            onTap: () => openLink(context, Uri.parse(url)),
          ),
        const Divider(),
        const Text(
          '매장 연락처',
          style: TextStyle(fontWeight: FontWeight.bold, fontSize: 18),
        ),
        const Text(
          '대전 자치구 공공자료와 전국주유소표준데이터에서 상호와 주소를 대조했습니다. 번호가 바뀌었을 수 있으니 통화 시 매장명을 확인해 주세요. 번호가 없을 때는 버튼을 누르면 매장 주소와 상호로 네이버지도를 검색합니다.',
        ),
        const Divider(),
        const Text(
          '내 위치와 저장 정보',
          style: TextStyle(fontWeight: FontWeight.bold, fontSize: 18),
        ),
        const Text(
          '앱을 열면 권한을 허용한 경우에만 현재 위치를 확인해 지도를 이동합니다. 위치 정보는 기기에 저장하지 않습니다. 검색할 때 검색어, 지도 범위, 선택 업종 또는 즐겨찾기 식별자를 검색 서버에 보냅니다. 거리는 기기에서 계산합니다. 같은 검색의 결과는 최대 10분 동안 메모리에서 재사용하며 가맹점 목록은 파일로 저장하지 않습니다. 지도 표시에는 네이버지도 SDK와 네트워크 연결을 사용하며, 내 위치로 이동하면 해당 지역의 지도를 요청합니다. 즐겨찾기와 최근 검색어는 기기에 저장합니다. 가맹점을 누르면 앱 안에서 지도와 매장 정보를 확인할 수 있습니다.',
        ),
      ],
    ),
  );
}
