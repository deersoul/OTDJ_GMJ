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

class PaymentBar extends StatelessWidget {
  final Payment value;
  final ValueChanged<Payment>? onChanged;
  const PaymentBar(this.value, this.onChanged, {super.key});
  @override
  Widget build(BuildContext context) {
    final current = value.group;
    return Padding(
      padding: const EdgeInsets.fromLTRB(12, 4, 12, 0),
      child: Row(
        children: [
          Expanded(
            child: DecoratedBox(
              decoration: BoxDecoration(
                color: const Color(0xffefeffa),
                borderRadius: BorderRadius.circular(13),
              ),
              child: Padding(
                padding: const EdgeInsets.all(3),
                child: Row(
                  children: [
                    for (final p in [
                      Payment.local,
                      Payment.onnuri,
                      Payment.both,
                    ])
                      Expanded(
                        flex: p == Payment.both ? 8 : 10,
                        child: Semantics(
                          selected: current == p,
                          child: TextButton(
                            style: TextButton.styleFrom(
                              minimumSize: const Size(0, 40),
                              tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                              padding: const EdgeInsets.symmetric(
                                horizontal: 3,
                              ),
                              backgroundColor: p == current
                                  ? brandPrimary
                                  : Colors.transparent,
                              foregroundColor: p == current
                                  ? Colors.white
                                  : brandInk,
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(10),
                              ),
                            ),
                            onPressed: onChanged == null
                                ? null
                                : () {
                                    if (p == current) return;
                                    onChanged!(
                                      p == Payment.local ||
                                              current == Payment.local
                                          ? p
                                          : p.withType(value.value & 6),
                                    );
                                  },
                            child: FittedBox(
                              fit: BoxFit.scaleDown,
                              child: Text(
                                p.label,
                                style: const TextStyle(
                                  fontWeight: FontWeight.w700,
                                  fontSize: 14,
                                ),
                              ),
                            ),
                          ),
                        ),
                      ),
                  ],
                ),
              ),
            ),
          ),
          if (current != Payment.local)
            PopupMenuButton<int>(
              tooltip: '온누리상품권 종류',
              enabled: onChanged != null,
              initialValue: value.value & 6,
              onSelected: (mask) {
                final next = value.withType(mask);
                if (next != value) onChanged?.call(next);
              },
              itemBuilder: (_) => [
                for (final mask in [6, 2, 4])
                  CheckedPopupMenuItem(
                    value: mask,
                    checked: value.value & 6 == mask,
                    child: Text(value.withType(mask).type),
                  ),
              ],
              child: Padding(
                padding: const EdgeInsets.fromLTRB(8, 12, 0, 12),
                child: Row(
                  children: [
                    Text(
                      value.type,
                      style: const TextStyle(
                        color: brandPrimary,
                        fontSize: 13,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    const Icon(
                      Icons.expand_more_rounded,
                      color: brandPrimary,
                      size: 18,
                    ),
                  ],
                ),
              ),
            ),
        ],
      ),
    );
  }
}

class OnnuriLabel extends StatelessWidget {
  final Entry entry;
  const OnnuriLabel(this.entry, {super.key});
  @override
  Widget build(BuildContext context) => Container(
    margin: const EdgeInsets.symmetric(vertical: 3),
    decoration: BoxDecoration(
      color: const Color(0xffe4f6ee),
      borderRadius: BorderRadius.circular(6),
    ),
    padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 3),
    child: Text(
      '${entry.local ? "지역화폐 + " : ""}온누리 ${entry.types}',
      style: const TextStyle(
        color: Color(0xff076148),
        fontSize: 11,
        fontWeight: FontWeight.w700,
      ),
    ),
  );
}

class MerchantStatus extends StatelessWidget {
  final String date;
  const MerchantStatus({super.key, required this.date});

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Text(
        '대전광역시 공개자료 · $date 기준',
        style: const TextStyle(color: brandMuted, fontSize: 13),
      ),
      const SizedBox(height: 4),
      const Text(
        '$appCategory 사용 가능 가맹점입니다.',
        style: TextStyle(
          color: brandPrimary,
          fontSize: 16,
          fontWeight: FontWeight.w800,
        ),
      ),
    ],
  );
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

class NearbyControls extends StatelessWidget {
  final bool alphabetical, goodPriceOnly;
  final ValueChanged<bool> onSort, onFilter;
  const NearbyControls({
    super.key,
    required this.alphabetical,
    required this.goodPriceOnly,
    required this.onSort,
    required this.onFilter,
  });

  @override
  Widget build(BuildContext context) {
    Widget order(String label, bool value) => Semantics(
      selected: value == alphabetical,
      child: TextButton(
        style: TextButton.styleFrom(
          padding: const EdgeInsets.symmetric(horizontal: 9),
          minimumSize: const Size(48, 40),
          foregroundColor: alphabetical == value ? brandPrimary : brandMuted,
          textStyle: TextStyle(
            fontSize: 13,
            fontWeight: alphabetical == value
                ? FontWeight.w800
                : FontWeight.w500,
          ),
        ),
        onPressed: () => onSort(value),
        child: Text(label),
      ),
    );
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 10),
      child: Wrap(
        alignment: WrapAlignment.spaceBetween,
        crossAxisAlignment: WrapCrossAlignment.center,
        children: [
          Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              order('거리순', false),
              const SizedBox(height: 13, child: VerticalDivider(width: 1)),
              order('가나다순', true),
            ],
          ),
          FilterChip(
            selected: goodPriceOnly,
            onSelected: onFilter,
            avatar: goodPriceOnly
                ? null
                : const Icon(Icons.sell_outlined, size: 16),
            selectedColor: const Color(0xffe0f6ec),
            checkmarkColor: const Color(0xff076442),
            label: const Text(
              '착한가격업소만',
              style: TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.w700,
                color: Color(0xff076442),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class GoodPriceBadge extends StatelessWidget {
  const GoodPriceBadge({super.key});

  @override
  Widget build(BuildContext context) => const DecoratedBox(
    decoration: BoxDecoration(
      color: Color(0xffe0f6ec),
      borderRadius: BorderRadius.all(Radius.circular(7)),
    ),
    child: Padding(
      padding: EdgeInsets.symmetric(horizontal: 7, vertical: 3),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(Icons.sell_outlined, size: 14, color: Color(0xff076442)),
          SizedBox(width: 4),
          Flexible(
            child: Text(
              '착한가격업소',
              style: TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w800,
                color: Color(0xff076442),
              ),
            ),
          ),
        ],
      ),
    ),
  );
}

class StoreRow extends StatelessWidget {
  final Entry entry;
  final String? trailing;
  final VoidCallback onTap;
  final int addressLines;
  final bool showCategory;
  const StoreRow(
    this.entry, {
    super.key,
    required this.onTap,
    this.trailing,
    this.addressLines = 1,
    this.showCategory = false,
  });
  @override
  Widget build(BuildContext context) {
    final (icon, color) =
        styles[entry.category] ?? (Icons.place_outlined, brandPrimary);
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
      subtitle: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          if (entry.onnuri) OnnuriLabel(entry),
          if (entry.goodPrice)
            const Padding(
              padding: EdgeInsets.symmetric(vertical: 3),
              child: GoodPriceBadge(),
            ),
          Text(
            entry.address.isEmpty
                ? entry.category
                : showCategory
                ? '${entry.category} · ${entry.address}'
                : entry.address,
            maxLines: addressLines,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(fontSize: 12, color: brandMuted),
          ),
        ],
      ),
      trailing: trailing == null
          ? const Icon(Icons.chevron_right, size: 18)
          : Text(
              trailing!,
              style: const TextStyle(
                color: brandPrimary,
                fontWeight: FontWeight.w700,
              ),
            ),
    );
  }
}

class BuildingStores extends StatefulWidget {
  final List<Hit> matches;
  const BuildingStores(this.matches, {super.key});

  @override
  State<BuildingStores> createState() => _BuildingStoresState();
}

class _BuildingStoresState extends State<BuildingStores> {
  bool byCategory = false;

  @override
  Widget build(BuildContext context) {
    // Sort a copy so the map's selected marker and nearest list stay intact.
    final stores = widget.matches.map((h) => h.entry).toList()
      ..sort((a, b) {
        if (byCategory) {
          final category = a.category.compareTo(b.category);
          if (category != 0) return category;
        }
        return compareMerchantNames(a, b);
      });
    return SafeArea(
      top: false,
      child: Column(
        children: [
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 18),
            child: Row(
              children: [
                Expanded(
                  child: Text(
                    '이곳의 가맹점 ${stores.length}곳',
                    style: const TextStyle(
                      fontSize: 18,
                      fontWeight: FontWeight.bold,
                      color: brandInk,
                    ),
                  ),
                ),
                DropdownButtonHideUnderline(
                  child: DropdownButton<bool>(
                    value: byCategory,
                    icon: const Icon(
                      Icons.expand_more_rounded,
                      color: brandPrimary,
                    ),
                    style: const TextStyle(
                      fontSize: 14,
                      fontWeight: FontWeight.w700,
                      color: brandPrimary,
                    ),
                    items: const [
                      DropdownMenuItem(value: false, child: Text('가나다순')),
                      DropdownMenuItem(value: true, child: Text('업종순')),
                    ],
                    onChanged: (v) {
                      if (v != null) setState(() => byCategory = v);
                    },
                  ),
                ),
              ],
            ),
          ),
          const Divider(height: 1),
          Expanded(
            child: ListView.builder(
              key: ValueKey(byCategory),
              itemCount: stores.length,
              itemBuilder: (_, i) => StoreRow(
                stores[i],
                showCategory: true,
                onTap: () => Navigator.pop(context, stores[i]),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class Lookup extends StatefulWidget {
  final Catalog catalog;
  final List<String> recent;
  final void Function(String) remember;
  final Payment payment;
  final List<Entry> regions;
  const Lookup(
    this.catalog,
    this.recent,
    this.remember, {
    super.key,
    this.payment = Payment.local,
    this.regions = const [],
  });
  @override
  State<Lookup> createState() => _LookupState();
}

class _LookupState extends State<Lookup> {
  final field = TextEditingController();
  Timer? timer;
  Map<SearchMatch, List<Entry>> matches = {};
  SearchMatch selected = SearchMatch.name;
  bool busy = false, failed = false;
  int revision = 0;
  void search(String value) {
    final token = ++revision;
    timer?.cancel();
    setState(() {
      matches = {};
      busy = value.trim().isNotEmpty;
      failed = false;
    });
    if (!busy) return;
    timer = Timer(const Duration(milliseconds: 350), () async {
      try {
        final entries = await widget.catalog.search(
          value,
          payment: widget.payment,
        );
        if (mounted && token == revision) {
          setState(() {
            matches = groupSearchResults(value, entries);
            if (matches.isNotEmpty) selected = matches.keys.first;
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
    final results = matches[selected] ?? const <Entry>[];
    return Scaffold(
      appBar: AppBar(
        title: const Text('장소·가맹점 검색'),
        bottom: widget.payment == Payment.local
            ? null
            : PreferredSize(
                preferredSize: const Size.fromHeight(30),
                child: Text(
                  '${widget.payment.label} · ${widget.payment.type}',
                  style: const TextStyle(
                    color: brandPrimary,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ),
      ),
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
          if (matches.isNotEmpty)
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 12),
              child: Row(
                children: [
                  for (final group in matches.entries)
                    Expanded(
                      child: Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 2),
                        child: TextButton(
                          style: TextButton.styleFrom(
                            padding: const EdgeInsets.symmetric(horizontal: 2),
                            foregroundColor: selected == group.key
                                ? Colors.white
                                : brandInk,
                            backgroundColor: selected == group.key
                                ? brandPrimary
                                : brandMist,
                          ),
                          onPressed: () => setState(() => selected = group.key),
                          child: Semantics(
                            selected: selected == group.key,
                            child: Text(
                              '${group.key.label} ${group.value.length}',
                              textAlign: TextAlign.center,
                              style: const TextStyle(
                                fontSize: 13,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ),
                        ),
                      ),
                    ),
                ],
              ),
            ),
          Expanded(
            child: empty
                ? ListView(
                    padding: const EdgeInsets.all(18),
                    children: [
                      if (widget.regions.isNotEmpty) ...[
                        const Text(
                          '자주 찾는 지역',
                          style: TextStyle(fontWeight: FontWeight.bold),
                        ),
                        const SizedBox(height: 8),
                        Wrap(
                          spacing: 8,
                          children: [
                            for (final area in widget.regions)
                              ActionChip(
                                avatar: const Icon(
                                  Icons.place_outlined,
                                  color: brandPrimary,
                                  size: 18,
                                ),
                                label: Text(area.name),
                                onPressed: () => Navigator.pop(context, area),
                              ),
                          ],
                        ),
                        const SizedBox(height: 14),
                      ],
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
                    key: ValueKey(selected),
                    keyboardDismissBehavior:
                        ScrollViewKeyboardDismissBehavior.onDrag,
                    itemCount: results.length,
                    separatorBuilder: (_, __) =>
                        const Divider(height: 1, indent: 75),
                    itemBuilder: (_, i) {
                      final e = results[i];
                      return StoreRow(
                        e,
                        addressLines: selected == SearchMatch.address ? 3 : 1,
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

const supportEmail = 'deersoul6662@naver.com';
const operatorName = '개발자 사슴';
const dataPolicyUrl = 'https://www.data.go.kr/ugs/selectPortalPolicyView.do';

class PublicSource {
  final String label, id;
  final bool standard;
  const PublicSource(this.label, this.id, {this.standard = false});
  Uri get link => Uri.https(
    'www.data.go.kr',
    '/data/$id/${standard ? "standard" : "fileData"}.do',
  );
}

const primarySources = [
  PublicSource('$appCategory 가맹점 정보 · 대전광역시', '15178402'),
  PublicSource('소상공인시장진흥공단 · 전국 온누리상품권 가맹점 현황', '3060079'),
  PublicSource('소상공인시장진흥공단 · 상가(상권)정보', '15083033'),
  PublicSource('대전교통공사 · 엘리베이터 위치정보', '15043922'),
];
const phoneSources = [
  PublicSource('전국주유소표준데이터', '15129441', standard: true),
  PublicSource('대덕구 · 의료기관정보', '3060378'),
  PublicSource('대덕구 · 이용업소', '15113322'),
  PublicSource('동구 · 약국 현황', '3081010'),
  PublicSource('동구 · 제과점 현황', '15142545'),
  PublicSource('동구 · 즉석판매제조가공업소 현황', '15067212'),
  PublicSource('서구 · 의원현황', '15054199'),
  PublicSource('서구 · 휴게음식점 현황', '15104537'),
  PublicSource('서구 · 모범음식점 현황', '15104114'),
  PublicSource('서구 · 미용업현황', '15006911'),
  PublicSource('유성구 · 약국 현황', '15155034'),
  PublicSource('유성구 · 공중위생업 현황', '15006814'),
  PublicSource('유성구 · 이용업현황', '15113265'),
  PublicSource('중구 · 병원 및 의원 정보', '3033799'),
  PublicSource('중구 · 약국 정보', '3033806'),
  PublicSource('중구 · 안경업소 현황', '15035706'),
  PublicSource('중구 · 휴게음식점', '15139462'),
  PublicSource('중구 · 제과점', '15139463'),
];

class SourcePage extends StatelessWidget {
  const SourcePage({super.key});
  @override
  Widget build(BuildContext context) {
    Widget link(PublicSource source) => ListTile(
      contentPadding: EdgeInsets.zero,
      title: Text(source.label),
      subtitle: Text(
        source.standard ? '포털 이용정책 및 제공기관별 조건 확인' : '이용허락범위 제한 없음',
      ),
      trailing: const Icon(Icons.open_in_new_rounded, size: 18),
      onTap: () => openLink(context, source.link),
    );
    return Scaffold(
      appBar: AppBar(title: const Text('공공데이터 출처와 이용 조건')),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.fromLTRB(20, 8, 20, 32),
          children: [
            const Text('가맹점과 위치', style: _sectionTitle),
            const Text(
              '상호·업종과 건물 주소가 같고 상세 주소의 차이가 표기 방식으로 판단되면 한 곳으로 표시합니다. 대전 상가 자료의 건물 좌표를 사용하며 새 자료에 없는 건물은 기존 좌표를 유지합니다. 역 위치는 엘리베이터 출입구 기준입니다. 핀은 매장 입구와 다를 수 있습니다.',
            ),
            const Text(
              '공단의 전국 온누리상품권 가맹점 현황에서 대전의 지류형·디지털형 등록 정보를 추려 업종을 분류하고 건물 좌표를 연결합니다. 두 자료에서 상호와 도로명·건물번호가 일치하는 단일 후보만 연결합니다. 표기가 다르면 누락될 수 있으며 표시가 없어도 결제가 가능할 수 있습니다.',
            ),
            for (final source in primarySources) link(source),
            const Divider(height: 32),
            const Text('착한가격업소', style: _sectionTitle),
            const Text(
              '행정안전부 자료와 상호·구·도로명·건물번호가 일치하는 가맹점에 표시합니다. 지정 자료는 매주 갱신을 확인하며, 표기가 다르거나 중복 후보가 있으면 빠질 수 있습니다. 현재 지정 여부와 실제 가격은 매장에 확인해 주세요.',
            ),
            link(const PublicSource('행정안전부 · 착한가격업소 현황', '3045247')),
            const Divider(height: 32),
            const Text('폐업 정보', style: _sectionTitle),
            const Text(
              '행정안전부 지방행정 인허가 자료 중 대전 지역 22종을 사용합니다. 주유소, 음식점, 카페, 제과점, 약국, 병의원, 미용실 등에서 업종·상호·도로명주소를 대조합니다. 휴업 중이거나 매장이 확실하지 않으면 제외하지 않습니다.',
            ),
            ListTile(
              contentPadding: EdgeInsets.zero,
              title: const Text('행정안전부 · 업종별 인허가 자료'),
              subtitle: const Text('석유판매업 등 22종의 출처와 이용 방법'),
              trailing: const Icon(Icons.open_in_new_rounded, size: 18),
              onTap: () => openLink(
                context,
                Uri.https(
                  'github.com',
                  '/deersoul/OTDJ_GMJ/blob/main/docs/licenses.md',
                ),
              ),
            ),
            const Divider(height: 32),
            const Text('공개 연락처', style: _sectionTitle),
            const Text(
              '대전 자치구 자료와 전국주유소표준데이터를 별도로 갱신합니다. 상호와 건물 주소가 일치하는 공개 사업장 번호만 표시하며, 번호가 없거나 매칭이 불분명하면 네이버지도 검색을 제공합니다. 통화 전 매장명을 확인해 주세요.',
            ),
            for (final source in phoneSources) link(source),
            const Divider(height: 32),
            const Text('자료 이용 안내', style: _sectionTitle),
            const Text(
              '원자료의 이용 조건과 기준일은 공공데이터포털에서 확인할 수 있습니다. 공공자료의 이용허락은 제3자의 로고와 상표, 지도에 관한 권리를 포함하지 않습니다. 배경지도는 네이버 지도 SDK로 표시합니다.',
            ),
            ListTile(
              contentPadding: EdgeInsets.zero,
              title: const Text('공공데이터포털 이용정책'),
              trailing: const Icon(Icons.open_in_new_rounded),
              onTap: () => openLink(context, Uri.parse(dataPolicyUrl)),
            ),
          ],
        ),
      ),
    );
  }
}

const _sectionTitle = TextStyle(
  fontWeight: FontWeight.w800,
  fontSize: 18,
  color: brandInk,
  height: 1.8,
);

class CatalogInfo extends StatelessWidget {
  final CatalogInfoData? info;
  final VoidCallback? manageConsent;
  final void Function(BuildContext)? configureFilters;
  const CatalogInfo({
    super.key,
    this.info,
    this.manageConsent,
    this.configureFilters,
  });
  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('앱과 데이터')),
    body: SafeArea(
      child: ListView(
        padding: const EdgeInsets.fromLTRB(20, 8, 20, 32),
        children: [
          Container(
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(20),
              color: brandMist,
            ),
            padding: const EdgeInsets.all(20),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Image.asset(
                      'assets/logo.png',
                      height: 52,
                      width: 52,
                      excludeFromSemantics: true,
                    ),
                    const SizedBox(width: 14),
                    const Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            appName,
                            style: TextStyle(
                              fontSize: 22,
                              color: brandInk,
                              fontWeight: FontWeight.w900,
                            ),
                          ),
                          Text(
                            appDescription,
                            style: TextStyle(
                              fontSize: 13,
                              color: brandPrimary,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 14),
                const Text(
                  unofficial,
                  style: TextStyle(
                    fontWeight: FontWeight.w700,
                    height: 1.45,
                    color: brandInk,
                  ),
                ),
                const SizedBox(height: 4),
                const Text(
                  '각 공개자료의 기준일을 매장별로 표시합니다. 폐업이나 이전 정보는 늦게 반영될 수 있습니다.',
                  style: TextStyle(height: 1.45, color: brandMuted),
                ),
              ],
            ),
          ),
          const SizedBox(height: 16),
          ListTile(
            contentPadding: EdgeInsets.zero,
            leading: const Icon(
              Icons.privacy_tip_outlined,
              color: brandPrimary,
            ),
            title: const Text('개인정보처리방침'),
            trailing: const Icon(Icons.open_in_new_rounded),
            onTap: () => openLink(context, Uri.parse(privacyPolicyUrl)),
          ),
          if (configureFilters != null)
            ListTile(
              contentPadding: EdgeInsets.zero,
              leading: const Icon(Icons.filter_alt_outlined, color: brandPrimary),
              title: const Text('검색 조건 기억'),
              subtitle: const Text('업종 · 결제수단 · 반경 · 정렬 · 착한가격업소'),
              trailing: const Icon(Icons.chevron_right),
              onTap: () => configureFilters!(context),
            ),
          if (manageConsent != null)
            ListTile(
              contentPadding: EdgeInsets.zero,
              leading: const Icon(Icons.tune_rounded, color: brandPrimary),
              title: const Text('이용 동의 관리'),
              subtitle: const Text('내 위치 설정 · 동의 내역 확인 및 철회'),
              trailing: const Icon(Icons.chevron_right),
              onTap: manageConsent,
            ),
          ListTile(
            contentPadding: EdgeInsets.zero,
            leading: const Icon(Icons.dataset_outlined, color: brandPrimary),
            title: const Text('공공데이터 출처와 이용 조건'),
            trailing: const Icon(Icons.chevron_right),
            onTap: () => Navigator.of(
              context,
            ).push(MaterialPageRoute<void>(builder: (_) => const SourcePage())),
          ),
          ListTile(
            contentPadding: EdgeInsets.zero,
            leading: const Icon(Icons.code_rounded, color: brandPrimary),
            title: const Text('오픈소스 라이선스'),
            trailing: const Icon(Icons.chevron_right),
            onTap: () => showLicensePage(
              context: context,
              applicationName: appName,
              applicationIcon: Image.asset('assets/logo.png', width: 52),
              applicationLegalese: '$appDescription · $operatorName',
            ),
          ),
          const Divider(),
          const Text('가맹점 정보', style: _sectionTitle),
          Text(
            info == null
                ? '자료 기준일 확인 전'
                : '대전시 자료 기준일은 ${info!.date}입니다. 검색 가능한 지역화폐 가맹점 ${info!.total}건 중 건물 위치가 확인된 ${info!.mapped}건을 지도에 표시합니다.',
          ),
          const Text(
            '대전시 가맹점 자료는 하루 두 번, 온누리상품권·좌표·착한가격업소·전화번호 자료는 매주 새 자료가 있는지 확인합니다.',
          ),
          if (info != null) ...[
            const SizedBox(height: 14),
            const Text('자료별 기준일', style: _sectionTitle),
            Text('온누리상품권 가맹점 · ${info!.sourceDate("onnuri")}'),
            Text('지역화폐 가맹점 · ${info!.date}'),
            Text("건물·동네 좌표 · ${info!.sourceDate('points')}"),
            Text("착한가격업소 · ${info!.sourceDate('good')}"),
            Text(
              "전화번호 · ${info!.sourceDate('phoneMin')} ~ ${info!.sourceDate('phoneMax')}",
            ),
            Text('폐업 정보 대조 · ${info!.licenseCheck ?? "확인 전"}'),
          ],
          const SizedBox(height: 6),
          const Text(
            '좌표는 최신 상가 자료에 없는 건물의 이전 위치를 포함합니다. 역 출입구는 고정 자료입니다. 전화번호는 제공 기관마다 기준일이 다르며 매장 상세에서 확인할 수 있습니다.',
          ),
          const SizedBox(height: 14),
          const Text('폐업 가맹점 제외', style: _sectionTitle),
          const Text(
            '지역화폐 가맹점은 매일 지원 업종의 인허가 자료를 대조해 폐업이 확인된 매장을 숨깁니다. 지역화폐 자료와 연결되지 않은 온누리 매장, 인허가 자료가 없는 업종이나 신고 반영이 늦은 곳은 폐업 후에도 표시될 수 있습니다.',
          ),
          const SizedBox(height: 14),
          const Text('내 위치와 저장 정보', style: _sectionTitle),
          const Text(
            '허용한 경우 앱을 열거나 내위치를 누르면 위치를 확인합니다. 권한 없이도 검색할 수 있습니다. 네이버지도는 표시할 지역을 요청합니다. 검색 서버에 검색어·격자 범위·건물 좌표·업종·결제수단 필터 또는 매장 식별자를 보냅니다. 주변 조회 조건으로 현재 위치를, IP로 접속 지역을 추정할 수 있습니다. 같은 조건의 결과는 최대 10분간 메모리에서 재사용합니다. 최근 검색어 6개와 즐겨찾기, 권한 요청 여부, 직접 저장한 지역과 기억하도록 설정한 검색 조건은 기기에 저장합니다.',
          ),
          const Divider(height: 32),
          const Text('운영 및 문의', style: _sectionTitle),
          ListTile(
            contentPadding: EdgeInsets.zero,
            title: const Text(operatorName),
            subtitle: const Text(supportEmail),
            trailing: const Icon(Icons.mail_outline_rounded),
            onTap: () =>
                openLink(context, Uri(scheme: 'mailto', path: supportEmail)),
          ),
        ],
      ),
    ),
  );
}
