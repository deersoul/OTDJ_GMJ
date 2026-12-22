import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'app_start.dart';
import 'brand.dart';
import 'components.dart';

/// Change this identifier when the purposes, recipients or terms change.
/// Only a complete, current decision can start either network service.
class ConsentRecord {
  static const version = '2026-12-22.1';
  final DateTime accepted;
  final bool location;
  const ConsentRecord(this.accepted, this.location);

  String encode() => jsonEncode({
    'version': version,
    'maps': true,
    'overseas': true,
    'location': location,
    'accepted': accepted.toUtc().toIso8601String(),
  });

  static ConsentRecord? parse(String? value) {
    if (value == null) return null;
    try {
      final json = jsonDecode(value);
      if (json is Map &&
          json['version'] == version &&
          json['maps'] == true &&
          json['overseas'] == true &&
          json['location'] is bool &&
          json['accepted'] is String) {
        final date = DateTime.tryParse(json['accepted']);
        if (date != null && date.isUtc) {
          return ConsentRecord(date, json['location']);
        }
      }
    } on FormatException {
      return null;
    }
    return null;
  }
}

class ConsentStore {
  const ConsentStore();
  static const _key = 'serviceConsent';

  Future<ConsentRecord?> load() async =>
      ConsentRecord.parse(await SharedPreferencesAsync().getString(_key));

  Future<void> save(ConsentRecord? record) {
    final prefs = SharedPreferencesAsync();
    return record == null
        ? prefs.remove(_key)
        : prefs.setString(_key, record.encode());
  }
}

class ConsentGate extends StatefulWidget {
  final Widget Function(bool location, VoidCallback manage) builder;
  final ConsentStore store;
  const ConsentGate({
    super.key,
    required this.builder,
    this.store = const ConsentStore(),
  });

  @override
  State<ConsentGate> createState() => _ConsentGateState();
}

class _ConsentGateState extends State<ConsentGate> {
  ConsentRecord? _record;
  bool _loading = true;
  bool _error = false;
  bool _declined = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      _record = await widget.store.load();
      _error = false;
    } catch (_) {
      _error = true;
    }
    if (mounted) setState(() => _loading = false);
  }

  Future<void> _apply(ConsentRecord? value) async {
    if (value != null || _record != null) await widget.store.save(value);
    if (!mounted) return;
    if (_record != null) {
      Navigator.of(context).popUntil((route) => route.isFirst);
    }
    setState(() {
      _record = value;
      _declined = value == null;
    });
  }

  void _manage() {
    final current = _record;
    Navigator.of(context).push<void>(
      MaterialPageRoute(
        builder: (_) => _ConsentForm(current: current, apply: _apply),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    if (_loading) {
      return const Scaffold(body: Center(child: CircularProgressIndicator()));
    }
    if (_record != null) return widget.builder(_record!.location, _manage);
    return HomeBackScope(
      child: _error || _declined
          ? Scaffold(
              body: SafeArea(
                child: Center(
                  child: SingleChildScrollView(
                    padding: const EdgeInsets.all(26),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        const Icon(
                          Icons.shield_outlined,
                          size: 54,
                          color: brandPrimary,
                        ),
                        const SizedBox(height: 20),
                        Text(
                          _error ? '동의 내역을 읽을 수 없어요' : '지도와 검색을 사용하지 않아요',
                          textAlign: TextAlign.center,
                          style: _heading,
                        ),
                        const SizedBox(height: 10),
                        Text(
                          _error
                              ? '기기 저장공간을 확인한 뒤 다시 시도해 주세요.'
                              : '필수 항목에 동의하면 지도를 열 수 있어요.\n내 위치 사용은 선택할 수 있어요.',
                          textAlign: TextAlign.center,
                        ),
                        const SizedBox(height: 20),
                        FilledButton(
                          onPressed: () {
                            setState(() {
                              _declined = false;
                              _loading = _error;
                            });
                            if (_error) _load();
                          },
                          child: Text(_error ? '다시 시도' : '동의 항목 보기'),
                        ),
                        const _Links(),
                      ],
                    ),
                  ),
                ),
              ),
            )
          : _ConsentForm(apply: _apply),
    );
  }
}

const _heading = TextStyle(
  fontSize: 21,
  fontWeight: FontWeight.w800,
  color: brandInk,
);

class _ConsentForm extends StatefulWidget {
  final ConsentRecord? current;
  final Future<void> Function(ConsentRecord?) apply;
  const _ConsentForm({this.current, required this.apply});

  @override
  State<_ConsentForm> createState() => _ConsentFormState();
}

class _ConsentFormState extends State<_ConsentForm> {
  late bool _maps = widget.current != null;
  late bool _overseas = widget.current != null;
  late bool _location = widget.current?.location ?? false;
  bool _saving = false;
  bool _failed = false;

  Future<void> _submit(bool agree) async {
    if (_saving) return;
    setState(() {
      _saving = true;
      _failed = false;
    });
    try {
      await widget.apply(
        agree ? ConsentRecord(DateTime.now().toUtc(), _location) : null,
      );
    } catch (_) {
      if (mounted) {
        setState(() {
          _failed = true;
          _saving = false;
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final previous = widget.current;
    final ready = _maps && _overseas;
    final editing = previous != null;
    final view = Scaffold(
      appBar: editing ? AppBar(title: const Text('이용 동의 관리')) : null,
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.fromLTRB(16, 20, 16, 14),
          children: [
            if (previous == null) ...[
              Row(
                children: [
                  Image.asset('assets/logo.png', width: 38, height: 38),
                  const SizedBox(width: 10),
                  const Expanded(child: Text(appName, style: _heading)),
                ],
              ),
            ] else ...[
              Text(
                '마지막 동의  ${previous.accepted.toLocal().toString().split(".").first}\n동의 문안  ${ConsentRecord.version}',
                style: const TextStyle(
                  color: brandPrimary,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ],
            const SizedBox(height: 8),
            const Text(
              '지도와 검색에 필요한 동의를 확인해 주세요.',
              style: TextStyle(height: 1.5, color: brandMuted),
            ),
            const SizedBox(height: 14),
            _Choice(
              '네이버 지도 이용정보',
              '필수 · 지도 요청과 IP 기록',
              '네이버클라우드㈜와 네이버㈜가 지도 제공과 품질 개선을 위해 지도 요청·이용 정보를 제공받아 국내에서 보관·활용합니다.\n\n'
                  '지도 생성 시 앱 인증과 SDK 사용 기록이 전송됩니다. 표시할 지도 조각 번호를 요청하며, 내 위치 표시에 쓰는 GPS 좌표 자체는 Android 지도 SDK가 전송하거나 기록하지 않습니다.\n\n'
                  'IP와 요청 헤더(앱·기기 모델·운영체제 등)가 포함된 서버 로그와 SDK 사용 현황은 14일, 개발자 계정의 요청·이용 기록은 최대 1개월, 과금 기록은 5년간 보관합니다. 과금 기록에 이용자의 IP·위치·기기 식별자는 포함되지 않습니다.',
              _maps,
              _saving ? null : (v) => setState(() => _maps = v),
            ),
            _Choice(
              '검색 서비스 국외 처리',
              '필수 · EU에 IP·지역 저장',
              'Supabase Pte. Ltd.가 서울 서버에서 검색어·조회 영역·업종·결제수단·매장 정보를 처리합니다.\n'
                  '싱가포르 · privacy@supabase.io\n\n'
                  '자료 확인·검색 시 IP, 접속 지역 추정치, 요청 시각·경로·접속 환경과 응답 상태 등이 암호화된 통신으로 유럽연합(EU) 데이터센터에 전송·저장됩니다. 위치 권한 없이도 접속 지역을 추정할 수 있습니다.\n\n'
                  '서비스 운영과 오류 진단용 API·DB 로그는 1일간 보관합니다. 장애·보안 대응 때 Supabase, Inc.(미국) 등 해외 담당자가 필요한 기록을 원격 조회할 수 있습니다. 별도 보안·지원 기록에는 다른 보관 기간이 적용될 수 있습니다.',
              _overseas,
              _saving ? null : (v) => setState(() => _overseas = v),
            ),
            _Choice(
              '내 위치 사용',
              '선택 · 내 위치에서 시작',
              '앱을 열거나 내위치를 누르면 기기 위치를 확인해 지도에 표시하고 거리를 계산합니다. 주변을 조회할 때 Supabase에 보낸 격자 범위·건물 좌표와 순서로 위치를 추정할 수 있습니다. 이동 경로를 기록하지 않습니다.\n\n'
                  '선택하지 않아도 시청역에서 시작해 지도를 옮기거나 검색할 수 있습니다. 백그라운드에서 위치를 추적하지 않습니다.',
              _location,
              _saving ? null : (v) => setState(() => _location = v),
            ),
            const Text(
              '위치를 꺼도 IP로 지역을 추정할 수 있어요. 검색어와 조회 범위를 Supabase에 보내요. 내 주변을 찾을 때는 현재 위치도 추정할 수 있어요.',
              style: TextStyle(height: 1.45, color: brandMuted, fontSize: 13),
            ),
            const _Links(),
            if (!editing)
              const Text(
                '필수 동의를 거부하면 지도와 검색이 꺼져요.',
                textAlign: TextAlign.center,
                style: TextStyle(color: brandMuted, height: 1.5, fontSize: 13),
              ),
            if (editing)
              const Text(
                '필수 동의를 철회하면 동의 기록을 지우고 지도를 닫습니다. 최근 검색어, 즐겨찾기, 저장한 지역과 검색 조건은 기기에 남습니다.',
              ),
            if (_failed)
              const Text(
                '저장하지 못했습니다. 변경이 적용되지 않았어요. 다시 시도해 주세요.',
                style: TextStyle(color: Colors.red),
              ),
            const SizedBox(height: 14),
            FilledButton(
              style: FilledButton.styleFrom(
                minimumSize: const Size.fromHeight(52),
              ),
              onPressed:
                  !ready ||
                      _saving ||
                      (editing && previous.location == _location)
                  ? null
                  : () => _submit(true),
              child: Text(editing ? '변경사항 저장' : '동의하고 시작하기'),
            ),
            TextButton(
              onPressed: _saving ? null : () => _submit(false),
              child: Text(editing ? '동의 철회하고 지도 닫기' : '동의하지 않기'),
            ),
          ],
        ),
      ),
    );
    return editing ? PopScope(canPop: !_saving, child: view) : view;
  }
}

class _Choice extends StatelessWidget {
  final String title, summary, description;
  final bool value;
  final ValueChanged<bool>? update;
  const _Choice(
    this.title,
    this.summary,
    this.description,
    this.value,
    this.update,
  );

  void _showDetails(BuildContext context) {
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      showDragHandle: true,
      builder: (sheet) => SafeArea(
        top: false,
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(24, 0, 24, 20),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Semantics(header: true, child: Text(title, style: _heading)),
              const SizedBox(height: 16),
              Text(
                description,
                style: const TextStyle(
                  height: 1.65,
                  fontSize: 16,
                  color: brandInk,
                ),
              ),
              if (title != '내 위치 사용') ...[
                const SizedBox(height: 12),
                const Text('동의하지 않기를 선택하거나 필수 동의를 철회하면 지도와 검색을 사용할 수 없습니다.'),
              ],
              const SizedBox(height: 16),
              const Text(
                '동의 항목과 문안 버전, 시각은 이 기기에만 저장해요. 앱과 데이터 → 이용 동의 관리에서 변경하거나 철회할 수 있어요.',
                style: TextStyle(height: 1.5, color: brandMuted),
              ),
              const SizedBox(height: 20),
              FilledButton(
                style: FilledButton.styleFrom(
                  minimumSize: const Size.fromHeight(48),
                ),
                onPressed: () => Navigator.pop(sheet),
                child: const Text('닫기'),
              ),
            ],
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) => Card(
    color: value ? brandMist : Colors.white,
    elevation: 0,
    margin: const EdgeInsets.only(bottom: 10),
    shape: RoundedRectangleBorder(
      side: BorderSide(color: value ? brandPrimary : const Color(0xffdfe2ef)),
      borderRadius: BorderRadius.circular(16),
    ),
    // The details button is outside the checkbox's merged semantics and tap area.
    child: Row(
      children: [
        Expanded(
          child: ListTileTheme(
            data: const ListTileThemeData(horizontalTitleGap: 3),
            child: CheckboxListTile(
              controlAffinity: ListTileControlAffinity.leading,
              contentPadding: EdgeInsets.zero,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(16),
              ),
              value: value,
              title: Text(
                title,
                style: const TextStyle(
                  fontSize: 15,
                  letterSpacing: -0.4,
                  fontWeight: FontWeight.w700,
                  color: brandInk,
                ),
              ),
              subtitle: Text(
                summary,
                style: const TextStyle(
                  fontSize: 13,
                  height: 1.4,
                  color: brandMuted,
                ),
              ),
              onChanged: update == null ? null : (v) => update!(v == true),
            ),
          ),
        ),
        TextButton(
          style: TextButton.styleFrom(
            padding: const EdgeInsets.symmetric(horizontal: 8),
          ),
          onPressed: () => _showDetails(context),
          child: Text(
            '자세히 보기',
            semanticsLabel: '$title 자세히 보기',
            style: const TextStyle(fontSize: 13),
          ),
        ),
      ],
    ),
  );
}

class _Links extends StatelessWidget {
  const _Links();

  @override
  Widget build(BuildContext context) => Wrap(
    alignment: WrapAlignment.center,
    children: [
      TextButton(
        onPressed: () => openLink(context, Uri.parse(privacyPolicyUrl)),
        child: const Text('개인정보처리방침'),
      ),
      TextButton(
        onPressed: () => openLink(
          context,
          Uri.parse('https://www.ncloud.com/policy/terms/maps'),
        ),
        child: const Text('네이버 지도 약관'),
      ),
    ],
  );
}
