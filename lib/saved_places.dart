import 'package:flutter/material.dart';
import 'package:latlong2/latlong.dart';
import 'brand.dart';
import 'catalog.dart';
import 'components.dart';
import 'local_choices.dart';

class SavedPlaces extends StatefulWidget {
  final LatLng? center;
  final List<SavedRegion> regions;
  final Future<void> Function(List<SavedRegion>) save;
  final Future<List<Entry>> Function() loadStores;
  const SavedPlaces({
    super.key,
    required this.center,
    required this.regions,
    required this.save,
    required this.loadStores,
  });
  @override
  State<SavedPlaces> createState() => _SavedPlacesState();
}

class _SavedPlacesState extends State<SavedPlaces> {
  late List<SavedRegion> regions = widget.regions;
  bool stores = false, writing = false;
  Future<List<Entry>>? favorites;

  Future<void> _write(List<SavedRegion> next) async {
    setState(() => writing = true);
    try {
      await widget.save(next);
      if (mounted) setState(() => regions = next);
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('지역 변경을 저장하지 못했어요. 다시 시도해 주세요.')),
        );
      }
    } finally {
      if (mounted) setState(() => writing = false);
    }
  }

  Future<void> _edit([SavedRegion? old]) async {
    var name = old?.name ?? '';
    final form = GlobalKey<FormState>();
    final next = await showDialog<String>(
      context: context,
      builder: (ctx) {
        void submit() {
          if (form.currentState!.validate()) Navigator.pop(ctx, name.trim());
        }

        return AlertDialog(
          title: Text(old == null ? '현재 지도 중심 저장' : '지역 이름 변경'),
          scrollable: true,
          content: Form(
            key: form,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                if (old == null)
                  const Text(
                    '지도 중심을 약 100m 단위로 반올림해 이름과 함께 이 기기에만 저장해요.',
                    style: TextStyle(fontSize: 14, color: brandMuted),
                  ),
                const SizedBox(height: 16),
                TextFormField(
                  initialValue: name,
                  autofocus: true,
                  maxLength: 20,
                  decoration: const InputDecoration(
                    labelText: '지역 이름',
                    hintText: '집, 회사, 둔산동',
                    border: OutlineInputBorder(),
                  ),
                  validator: (s) {
                    if (s == null || s.trim().isEmpty) return '이름을 입력해 주세요.';
                    if (regions.any((r) => r != old && r.name == s.trim())) {
                      return '이미 저장한 이름이에요.';
                    }
                    return null;
                  },
                  onChanged: (v) => name = v,
                  onFieldSubmitted: (_) => submit(),
                ),
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx),
              child: const Text('취소'),
            ),
            FilledButton(onPressed: submit, child: const Text('저장')),
          ],
        );
      },
    );
    if (!mounted || next == null) return;
    final region = SavedRegion(next, old?.place.point ?? widget.center!);
    await _write(
      old == null
          ? [...regions, region]
          : [for (final r in regions) r == old ? region : r],
    );
  }

  Future<void> _remove(SavedRegion item) async {
    final yes = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('저장한 지역 삭제'),
        content: Text('‘${item.name}’의 이름과 저장한 위치를 지울까요?'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('취소'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('삭제'),
          ),
        ],
      ),
    );
    if (mounted && yes == true) await _write([...regions]..remove(item));
  }

  Widget _regions() => ListView(
    padding: const EdgeInsets.all(18),
    children: [
      FilledButton.icon(
        onPressed: writing || widget.center == null ? null : () => _edit(),
        icon: const Icon(Icons.add_location_alt_outlined),
        label: const Text('현재 지도 중심 저장'),
      ),
      if (writing) const LinearProgressIndicator(),
      const SizedBox(height: 14),
      Text(
        widget.center == null
            ? '지도를 연 뒤 원하는 지역으로 옮겨 저장해 주세요.'
            : regions.isEmpty
            ? '집이나 회사 주변으로 지도를 옮긴 뒤 저장해 보세요.'
            : '지역을 누르면 선택한 반경과 조건으로 주변을 검색해요.',
        style: const TextStyle(color: brandMuted, fontSize: 13),
      ),
      const SizedBox(height: 10),
      for (final item in regions)
        ListTile(
          contentPadding: EdgeInsets.zero,
          leading: const CircleAvatar(
            backgroundColor: brandMist,
            child: Icon(Icons.place_outlined, color: brandPrimary),
          ),
          title: Text(
            item.name,
            style: const TextStyle(
              color: brandInk,
              fontWeight: FontWeight.bold,
            ),
          ),
          onTap: writing ? null : () => Navigator.pop(context, item.place),
          trailing: PopupMenuButton<String>(
            enabled: !writing,
            tooltip: '${item.name} 관리',
            onSelected: (s) => s == 'edit' ? _edit(item) : _remove(item),
            itemBuilder: (_) => const [
              PopupMenuItem(value: 'edit', child: Text('이름 변경')),
              PopupMenuItem(value: 'delete', child: Text('삭제')),
            ],
          ),
        ),
    ],
  );

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('즐겨찾기')),
    body: SafeArea(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
            child: SegmentedButton<bool>(
              showSelectedIcon: false,
              style: SegmentedButton.styleFrom(
                selectedBackgroundColor: brandPrimary,
                selectedForegroundColor: Colors.white,
              ),
              segments: const [
                ButtonSegment(value: false, label: Text('자주 찾는 지역')),
                ButtonSegment(value: true, label: Text('저장한 매장')),
              ],
              selected: {stores},
              onSelectionChanged: (v) => setState(() {
                stores = v.single;
                if (stores) favorites ??= widget.loadStores();
              }),
            ),
          ),
          Expanded(
            child: !stores
                ? _regions()
                : FutureBuilder<List<Entry>>(
                    future: favorites,
                    builder: (ctx, snap) {
                      if (snap.hasError) {
                        return Center(
                          child: TextButton(
                            onPressed: () =>
                                setState(() => favorites = widget.loadStores()),
                            child: const Text('매장 목록 다시 불러오기'),
                          ),
                        );
                      }
                      if (!snap.hasData) {
                        return const Center(child: CircularProgressIndicator());
                      }
                      final entries = snap.requireData;
                      if (entries.isEmpty) {
                        return const Center(
                          child: Text('매장 상세의 북마크를 눌러 저장해 보세요.'),
                        );
                      }
                      return ListView.builder(
                        itemCount: entries.length,
                        itemBuilder: (_, i) => StoreRow(
                          entries[i],
                          onTap: () => Navigator.pop(ctx, entries[i]),
                        ),
                      );
                    },
                  ),
          ),
        ],
      ),
    ),
  );
}

Future<void> showRememberOptions(
  BuildContext context,
  Filters current,
  Set<Condition> initial,
  Future<void> Function(Set<Condition>) save,
) async {
  final draft = {...initial};
  var writing = false;
  String? error;
  await showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    showDragHandle: true,
    builder: (sheet) => StatefulBuilder(
      builder: (ctx, update) => SafeArea(
        top: false,
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(20, 0, 20, 18),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const Text(
                '검색 조건 기억',
                style: TextStyle(
                  fontWeight: FontWeight.w800,
                  fontSize: 20,
                  color: brandInk,
                ),
              ),
              const SizedBox(height: 6),
              const Text(
                '선택한 항목의 마지막 설정을 다음 실행에도 사용해요. 끄고 저장하면 기기에서 해당 설정을 지워요.',
                style: TextStyle(fontSize: 13, color: brandMuted),
              ),
              for (final option in Condition.values)
                SwitchListTile.adaptive(
                  contentPadding: EdgeInsets.zero,
                  value: draft.contains(option),
                  title: Text(option.title),
                  subtitle: Text(current.description(option)),
                  onChanged: writing
                      ? null
                      : (v) => update(() {
                          if (v) {
                            draft.add(option);
                          } else {
                            draft.remove(option);
                          }
                        }),
                ),
              if (error != null)
                Text(
                  error!,
                  style: TextStyle(color: Theme.of(ctx).colorScheme.error),
                ),
              FilledButton(
                onPressed: writing
                    ? null
                    : () async {
                        update(() => writing = true);
                        try {
                          await save({...draft});
                          if (ctx.mounted) Navigator.pop(ctx);
                        } catch (_) {
                          if (ctx.mounted) {
                            update(() {
                              writing = false;
                              error = '저장하지 못했어요. 다시 시도해 주세요.';
                            });
                          }
                        }
                      },
                child: const Text('저장'),
              ),
            ],
          ),
        ),
      ),
    ),
  );
}
