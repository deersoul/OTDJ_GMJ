import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:share_plus/share_plus.dart';
import 'package:url_launcher/url_launcher.dart';
import 'brand.dart';
import 'catalog.dart';

const reportEmail = 'deersoul6662@naver.com';
const reportTypes = [
  '폐업한 매장이에요',
  '지역화폐 결제가 안 돼요',
  '온누리상품권 결제가 안 돼요',
  '위치가 잘못됐어요',
  '중복 등록된 매장이에요',
];

enum Directions {
  naver('네이버지도', '자동차 길찾기', Icons.directions_car_outlined),
  kakao('카카오맵', '앱 또는 웹에서 길찾기', Icons.map_outlined),
  tmap('티맵', '자동차 길안내', Icons.navigation_outlined);

  final String label, detail;
  final IconData icon;
  const Directions(this.label, this.detail, this.icon);
}

String _line(String value) => value.replaceAll(RegExp(r'[\r\n]+'), ' ').trim();

/// Never supply the user's location or the local name of a saved area.
Uri? routeUri(Entry store, Directions app, {bool ios = false}) {
  final p = store.point;
  if (p == null) return null;
  final lat = p.latitude, lon = p.longitude;
  final name = Uri.encodeComponent(_line(store.name));
  final package = ios ? 'kr.ontongmap.ontongMap' : 'kr.ontongmap.ontong_map';
  return switch (app) {
    Directions.naver => Uri.parse(
      'nmap://route/car?dlat=$lat&dlng=$lon&dname=$name&appname=$package',
    ),
    Directions.kakao => Uri.parse(
      'https://map.kakao.com/link/to/$name,$lat,$lon',
    ),
    Directions.tmap => Uri.parse(
      'tmap://route?goalname=$name&goalx=$lon&goaly=$lat',
    ),
  };
}

String publicStoreText(Entry store, CatalogInfoData info) => [
  _line(store.name),
  _line(store.address),
  if (store.local) '대전 지역화폐 · ${info.date} 기준',
  if (store.onnuri) '온누리상품권 ${store.types} · ${info.sourceDate("onnuri")} 기준',
  if (store.goodPrice) '착한가격업소 · ${info.sourceDate("good")} 기준',
].join('\n');

String shareText(Entry store, CatalogInfoData info) {
  final address = store.address.split(RegExp(r'[,（(]')).first.trim();
  final link = Uri(
    scheme: 'https',
    host: 'map.naver.com',
    pathSegments: ['p', 'search', _line('$address ${store.name}').trim()],
  );
  return '${publicStoreText(store, info)}\n\n네이버지도에서 보기\n$link\n\n온통쓸지도 · 방문 전 매장에 확인해 주세요.';
}

String reportBody(Entry store, CatalogInfoData info, String reason) =>
    '신고 사유  $reason\n\n${publicStoreText(store, info)}\n\n추가 설명(선택)\n';

Uri reportUri(Entry store, CatalogInfoData info, String reason) {
  final subject = Uri.encodeComponent('[온통쓸지도] 가맹점 정보 오류 신고 · $reason');
  final body = Uri.encodeComponent(
    reportBody(store, info, reason).replaceAll('\n', '\r\n'),
  );
  return Uri.parse('mailto:$reportEmail?subject=$subject&body=$body');
}

Future<bool> _launch(Uri uri) async {
  try {
    return await launchUrl(uri, mode: LaunchMode.externalApplication);
  } catch (_) {
    return false;
  }
}

Future<void> _share(String text, Rect origin) async {
  await SharePlus.instance.share(
    ShareParams(text: text, sharePositionOrigin: origin),
  );
}

class StoreActions extends StatelessWidget {
  final Entry store;
  final CatalogInfoData info;
  final Future<bool> Function(Uri) launch;
  final Future<void> Function(String, Rect) share;
  const StoreActions(
    this.store,
    this.info, {
    super.key,
    this.launch = _launch,
    this.share = _share,
  });

  Future<void> _copyOption(
    BuildContext context,
    String title,
    String text,
    String action,
  ) async {
    await showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        scrollable: true,
        title: Text(title),
        content: SelectableText(text),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('닫기'),
          ),
          FilledButton(
            onPressed: () async {
              await Clipboard.setData(ClipboardData(text: text));
              if (ctx.mounted) Navigator.pop(ctx);
            },
            child: Text(action),
          ),
        ],
      ),
    );
  }

  Future<void> _directions(BuildContext context) async {
    final app = await showModalBottomSheet<Directions>(
      context: context,
      showDragHandle: true,
      isScrollControlled: true,
      useSafeArea: true,
      builder: (ctx) => SafeArea(
        top: false,
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Text(
                '길찾기',
                style: TextStyle(
                  fontSize: 19,
                  fontWeight: FontWeight.w800,
                  color: brandInk,
                ),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(22, 6, 22, 12),
                child: Text(
                  '${store.name} · 건물 기준 위치',
                  textAlign: TextAlign.center,
                  style: const TextStyle(color: brandMuted),
                ),
              ),
              for (final d in Directions.values)
                ListTile(
                  leading: CircleAvatar(
                    backgroundColor: brandMist,
                    child: Icon(d.icon, color: brandPrimary),
                  ),
                  title: Text(d.label),
                  subtitle: Text(d.detail),
                  trailing: const Icon(Icons.open_in_new_rounded, size: 18),
                  onTap: () => Navigator.pop(ctx, d),
                ),
            ],
          ),
        ),
      ),
    );
    if (app == null || !context.mounted) return;
    final uri = routeUri(store, app, ios: Platform.isIOS);
    if (uri != null && !await launch(uri) && context.mounted) {
      await _copyOption(context, '${app.label} 열기 실패', store.address, '주소 복사');
    }
  }

  Future<void> _report(BuildContext context) async {
    String? reason;
    final picked = await showModalBottomSheet<String>(
      context: context,
      showDragHandle: true,
      useSafeArea: true,
      isScrollControlled: true,
      builder: (ctx) => StatefulBuilder(
        builder: (sheet, update) => SafeArea(
          top: false,
          child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(20, 0, 20, 18),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                const Text(
                  '가맹점 정보 오류 신고',
                  style: TextStyle(
                    color: brandInk,
                    fontSize: 19,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                const SizedBox(height: 8),
                Text(
                  '${store.name}\n${store.address}',
                  style: const TextStyle(color: brandMuted),
                ),
                const SizedBox(height: 8),
                for (final type in reportTypes)
                  ListTile(
                    contentPadding: EdgeInsets.zero,
                    dense: true,
                    selected: reason == type,
                    leading: Icon(
                      reason == type
                          ? Icons.radio_button_checked
                          : Icons.radio_button_unchecked,
                      color: reason == type ? brandPrimary : brandMuted,
                    ),
                    title: Text(type, style: const TextStyle(fontSize: 15)),
                    onTap: () => update(() => reason = type),
                  ),
                const SizedBox(height: 8),
                const Text(
                  '매장 정보와 신고 사유가 메일 초안에 들어갑니다. 메일 앱에서 직접 보내야 접수돼요. 개인정보나 결제 정보는 적지 마세요.\n받는 사람  $reportEmail',
                  style: TextStyle(
                    color: brandMuted,
                    fontSize: 13,
                    height: 1.5,
                  ),
                ),
                const SizedBox(height: 12),
                FilledButton.icon(
                  icon: const Icon(Icons.mail_outline),
                  label: const Text('메일 작성'),
                  onPressed: reason == null
                      ? null
                      : () => Navigator.pop(sheet, reason),
                ),
              ],
            ),
          ),
        ),
      ),
    );
    if (picked == null || !context.mounted) return;
    if (!await launch(reportUri(store, info, picked)) && context.mounted) {
      await _copyOption(
        context,
        '메일 앱을 열 수 없어요',
        '$reportEmail\n\n${reportBody(store, info, picked)}',
        '신고 내용 복사',
      );
    }
  }

  @override
  Widget build(BuildContext context) => Row(
    children: [
      if (store.point != null) ...[
        Expanded(
          child: _button(
            Icons.directions_outlined,
            '길찾기',
            () => _directions(context),
          ),
        ),
        const SizedBox(width: 6),
      ],
      Expanded(
        child: Builder(
          builder: (anchor) => _button(Icons.ios_share_rounded, '공유', () async {
            final text = shareText(store, info);
            try {
              final box = anchor.findRenderObject()! as RenderBox;
              await share(text, box.localToGlobal(Offset.zero) & box.size);
            } catch (_) {
              if (context.mounted) {
                await _copyOption(context, '공유창을 열 수 없어요', text, '내용 복사');
              }
            }
          }),
        ),
      ),
      const SizedBox(width: 6),
      Expanded(
        child: _button(Icons.flag_outlined, '오류 신고', () => _report(context)),
      ),
    ],
  );

  Widget _button(IconData icon, String label, VoidCallback tap) => TextButton(
    style: TextButton.styleFrom(
      backgroundColor: brandMist,
      foregroundColor: brandPrimary,
      padding: const EdgeInsets.symmetric(horizontal: 3, vertical: 10),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
    ),
    onPressed: tap,
    child: Wrap(
      alignment: WrapAlignment.center,
      crossAxisAlignment: WrapCrossAlignment.center,
      spacing: 4,
      children: [
        Icon(icon, size: 18),
        Text(
          label,
          style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 13),
        ),
      ],
    ),
  );
}
