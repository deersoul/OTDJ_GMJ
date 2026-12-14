import 'package:flutter/material.dart';

const brandTeal = Color(0xff007d80);
const brandInk = Color(0xff182f4b);
const brandPaper = Color(0xfffffdf8);
const brandMuted = Color(0xff56677a);
const appName = '온통대전-온통쓸지도';

/// Curves inspired by the coloured bands on Daejeon's first local currency card.
class RibbonSurface extends StatelessWidget {
  final Widget child;
  final bool intro;
  const RibbonSurface({super.key, required this.child, this.intro = false});
  @override
  Widget build(BuildContext context) => ClipRect(
    child: CustomPaint(painter: _Ribbons(intro), child: child),
  );
}

class _Ribbons extends CustomPainter {
  final bool intro;
  const _Ribbons(this.intro);
  @override
  void paint(Canvas canvas, Size size) {
    final area = Offset.zero & size;
    canvas.drawRect(
      area,
      Paint()
        ..shader = const LinearGradient(
          colors: [Color(0xfffffcf4), Color(0xffe8f6f4)],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ).createShader(area),
    );
    canvas.save();
    canvas.scale(size.width, size.width);
    final y = intro ? size.height / size.width * .86 : .11;
    for (final (offset, color, weight) in const [
      (0.0, Color(0xff9fdfd7), .075),
      (.051, Color(0xffffd373), .027),
      (.087, Color(0xffffa596), .024),
      (.12, Color(0xff99cce1), .02),
    ]) {
      final path = Path()
        ..moveTo(intro ? -.2 : .32, y + .21 + offset)
        ..cubicTo(.34, y + .43 + offset, .49, y - .26 + offset, .82, y + offset)
        ..cubicTo(
          1.13,
          y + .26 + offset,
          1.15,
          y - .3 + offset,
          1.45,
          y - .19 + offset,
        );
      canvas.drawPath(
        path,
        Paint()
          ..color = color
          ..style = PaintingStyle.stroke
          ..strokeWidth = weight
          ..isAntiAlias = true,
      );
    }
    canvas.restore();
  }

  @override
  bool shouldRepaint(_Ribbons old) => old.intro != intro;
}

class ExplorerHeader extends StatelessWidget {
  final VoidCallback? onSearch, onLocate;
  final VoidCallback onSaved, onInfo;
  final bool locating;
  const ExplorerHeader({
    super.key,
    required this.onSearch,
    required this.onLocate,
    required this.locating,
    required this.onSaved,
    required this.onInfo,
  });
  @override
  Widget build(BuildContext context) => RibbonSurface(
    child: SafeArea(
      bottom: false,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 6, 16, 12),
        child: Column(
          children: [
            Row(
              children: [
                Image.asset(
                  'assets/logo.png',
                  height: 44,
                  width: 40,
                  excludeFromSemantics: true,
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Semantics(
                    header: true,
                    label: appName,
                    excludeSemantics: true,
                    child: const Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          '온통대전',
                          style: TextStyle(
                            color: brandTeal,
                            fontWeight: FontWeight.w800,
                            fontSize: 12,
                            height: 1.3,
                            letterSpacing: .8,
                          ),
                        ),
                        Text(
                          '온통쓸지도',
                          style: TextStyle(
                            color: brandInk,
                            fontWeight: FontWeight.w900,
                            fontSize: 24,
                            height: 1.1,
                            letterSpacing: -1.5,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
                IconButton.filledTonal(
                  style: IconButton.styleFrom(
                    backgroundColor: Colors.white,
                    foregroundColor: brandInk,
                  ),
                  tooltip: '즐겨찾기',
                  onPressed: onSaved,
                  icon: const Icon(
                    Icons.bookmark_border_rounded,
                    size: 20,
                    semanticLabel: '즐겨찾기',
                  ),
                ),
                IconButton(
                  tooltip: '앱과 데이터',
                  onPressed: onInfo,
                  icon: const Icon(
                    Icons.info_outline_rounded,
                    size: 21,
                    color: brandInk,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 10),
            Material(
              color: Colors.white,
              borderRadius: BorderRadius.circular(17),
              clipBehavior: Clip.antiAlias,
              child: DecoratedBox(
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(17),
                  border: Border.all(color: const Color(0xffc9dedc)),
                ),
                child: Row(
                  children: [
                    Expanded(
                      child: InkWell(
                        onTap: onSearch,
                        child: const Padding(
                          padding: EdgeInsets.symmetric(
                            horizontal: 13,
                            vertical: 13,
                          ),
                          child: Row(
                            children: [
                              Icon(
                                Icons.search_rounded,
                                color: brandTeal,
                                size: 22,
                              ),
                              SizedBox(width: 9),
                              Flexible(
                                child: Text(
                                  '장소 또는 가맹점 검색',
                                  style: TextStyle(
                                    fontSize: 15,
                                    color: brandMuted,
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                    Container(
                      width: 1,
                      height: 30,
                      color: const Color(0xffdce8e5),
                    ),
                    TextButton(
                      onPressed: onLocate,
                      style: TextButton.styleFrom(
                        foregroundColor: brandTeal,
                        disabledForegroundColor: brandTeal,
                        minimumSize: const Size(56, 48),
                        padding: const EdgeInsets.symmetric(
                          horizontal: 10,
                          vertical: 4,
                        ),
                        shape: const RoundedRectangleBorder(),
                      ),
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          if (locating)
                            const SizedBox.square(
                              dimension: 20,
                              child: CircularProgressIndicator(
                                strokeWidth: 2,
                                color: brandTeal,
                              ),
                            )
                          else
                            const Icon(Icons.my_location_rounded, size: 20),
                          const SizedBox(height: 2),
                          Text(
                            '내위치',
                            semanticsLabel: locating
                                ? '현재 위치 확인 중'
                                : '내 위치로 이동',
                            style: const TextStyle(
                              fontSize: 11,
                              height: 1.15,
                              fontWeight: FontWeight.w800,
                              letterSpacing: -.3,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    ),
  );
}
