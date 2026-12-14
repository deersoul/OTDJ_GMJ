import 'package:flutter/material.dart';
import 'brand.dart';
import 'components.dart';

const _first = '주유소';
Iterable<String> get _categories => [
  _first,
  ...styles.keys.where((c) => c != _first),
];

Set<String> _toggled(Set<String> current, String category) {
  final next = {...current};
  if (!next.remove(category)) next.add(category);
  return next;
}

class CategoryFilter extends StatelessWidget {
  final Set<String> selected;
  final ValueChanged<Set<String>>? onChanged;
  const CategoryFilter({
    super.key,
    required this.selected,
    required this.onChanged,
  });

  Future<void> _open(BuildContext context) async {
    var draft = {...selected};
    final result = await showModalBottomSheet<Set<String>>(
      context: context,
      useSafeArea: true,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (sheet) => StatefulBuilder(
        builder: (context, update) => SafeArea(
          top: false,
          child: ConstrainedBox(
            constraints: BoxConstraints(
              maxHeight: MediaQuery.sizeOf(context).height * .76,
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Padding(
                  padding: const EdgeInsets.fromLTRB(20, 0, 16, 4),
                  child: Row(
                    children: [
                      const Expanded(
                        child: Text(
                          '업종 선택',
                          style: TextStyle(
                            fontSize: 22,
                            fontWeight: FontWeight.w900,
                            color: brandInk,
                          ),
                        ),
                      ),
                      TextButton(
                        onPressed: () => update(() => draft = {}),
                        child: const Text('전체 보기'),
                      ),
                    ],
                  ),
                ),
                const Padding(
                  padding: EdgeInsets.fromLTRB(20, 0, 20, 12),
                  child: Text(
                    '보고 싶은 업종을 하나 이상 체크하세요. 선택을 모두 해제하면 전체 가맹점을 표시합니다.',
                    style: TextStyle(color: brandMuted, fontSize: 13),
                  ),
                ),
                Flexible(
                  child: SingleChildScrollView(
                    padding: const EdgeInsets.symmetric(horizontal: 16),
                    child: LayoutBuilder(
                      builder: (context, box) {
                        final columns =
                            box.maxWidth >= 300 &&
                                MediaQuery.textScalerOf(context).scale(14) <= 20
                            ? 2
                            : 1;
                        return Wrap(
                          spacing: 8,
                          runSpacing: 8,
                          children: [
                            for (final name in _categories)
                              SizedBox(
                                width:
                                    (box.maxWidth - (columns - 1) * 8) /
                                    columns,
                                child: Material(
                                  color: draft.contains(name)
                                      ? const Color(0xffe3f4f0)
                                      : Colors.white,
                                  shape: RoundedRectangleBorder(
                                    borderRadius: BorderRadius.circular(12),
                                    side: BorderSide(
                                      color: draft.contains(name)
                                          ? brandPrimary
                                          : const Color(0xffd5dfe2),
                                    ),
                                  ),
                                  child: CheckboxListTile(
                                    key: ValueKey('sheet-$name'),
                                    value: draft.contains(name),
                                    onChanged: (_) => update(
                                      () => draft = _toggled(draft, name),
                                    ),
                                    controlAffinity:
                                        ListTileControlAffinity.leading,
                                    contentPadding: const EdgeInsets.symmetric(
                                      horizontal: 4,
                                    ),
                                    dense: true,
                                    activeColor: brandPrimary,
                                    title: Text(
                                      name,
                                      style: const TextStyle(
                                        color: brandInk,
                                        fontSize: 14,
                                        fontWeight: FontWeight.w700,
                                      ),
                                    ),
                                  ),
                                ),
                              ),
                          ],
                        );
                      },
                    ),
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 14, 16, 16),
                  child: FilledButton(
                    onPressed: () => Navigator.pop(sheet, draft),
                    child: Text(
                      draft.isEmpty ? '전체 업종 보기' : '선택한 ${draft.length}개 업종 적용',
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
    if (context.mounted && result != null) onChanged?.call(result);
  }

  @override
  Widget build(BuildContext context) => SizedBox(
    height: 52,
    child: Row(
      children: [
        Padding(
          padding: const EdgeInsets.only(left: 12, right: 6),
          child: TextButton.icon(
            onPressed: onChanged == null ? null : () => _open(context),
            icon: const Icon(Icons.tune_rounded, size: 17),
            label: Text(
              selected.isEmpty ? '업종' : '업종 ${selected.length}',
              style: const TextStyle(fontWeight: FontWeight.w800),
            ),
          ),
        ),
        Container(height: 19, width: 1, color: const Color(0xffd5dfe2)),
        Expanded(
          child: ListView(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.symmetric(horizontal: 8),
            children: [
              for (final name in ['전체', ..._categories])
                Padding(
                  padding: const EdgeInsets.only(right: 6),
                  child: Builder(
                    builder: (_) {
                      final checked = name == '전체'
                          ? selected.isEmpty
                          : selected.contains(name);
                      final color = checked ? Colors.white : brandInk;
                      return FilterChip(
                        key: ValueKey('quick-$name'),
                        showCheckmark: false,
                        selected: checked,
                        avatar: Icon(
                          checked
                              ? Icons.check_box_rounded
                              : Icons.check_box_outline_blank_rounded,
                          size: 17,
                          color: checked ? Colors.white : brandMuted,
                        ),
                        label: Text(
                          name,
                          style: TextStyle(
                            color: color,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        onSelected: onChanged == null
                            ? null
                            : (_) => onChanged!(
                                name == '전체'
                                    ? <String>{}
                                    : _toggled(selected, name),
                              ),
                      );
                    },
                  ),
                ),
            ],
          ),
        ),
      ],
    ),
  );
}
