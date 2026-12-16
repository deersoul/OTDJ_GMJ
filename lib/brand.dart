import 'package:flutter/material.dart';

const brandPrimary = Color(0xff3d40b9);
const brandInk = Color(0xff1b2147);
const brandPaper = Color(0xfffdfdff);
const brandMuted = Color(0xff565f78);
const brandMist = Color(0xffeff2ff);
const brandLime = Color(0xffdcff69);
const appName = '온통쓸지도';
const appCategory = '대전 지역화폐';
const privacyPolicyUrl = 'https://blog.naver.com/adsl6662/224515632773';
const appDescription = '대전 지역화폐 가맹점 지도';
const unofficial = '대전광역시, 소상공인시장진흥공단, 지역화폐·온누리상품권 운영사를 대표하지 않는 비공식 앱입니다.';

class StreetSurface extends StatelessWidget {
  final Widget child;
  final bool intro;
  const StreetSurface({super.key, required this.child, this.intro = false});
  @override
  Widget build(BuildContext context) => ClipRect(
    child: CustomPaint(painter: _Streets(intro), child: child),
  );
}

class _Streets extends CustomPainter {
  final bool intro;
  const _Streets(this.intro);
  @override
  void paint(Canvas canvas, Size size) {
    final area = Offset.zero & size;
    canvas.drawRect(area, Paint()..color = brandMist);
    canvas.save();
    canvas.translate(
      size.width * (intro ? .5 : .7),
      size.height * (intro ? .5 : .43),
    );
    canvas.rotate(-.34);
    final streets = Paint()
      ..color = const Color(0xbbffffff)
      ..strokeWidth = intro ? 7 : 4;
    final grid = intro ? 94.0 : 52.0;
    final extent = size.longestSide * 1.5;
    for (double i = -grid * (extent / grid).ceil(); i < extent; i += grid) {
      canvas.drawLine(Offset(i, -extent), Offset(i, extent), streets);
      canvas.drawLine(Offset(-extent, i), Offset(extent, i), streets);
    }
    final path = Path()
      ..moveTo(-2 * grid, extent)
      ..lineTo(-2 * grid, grid)
      ..quadraticBezierTo(-2 * grid, 0, -grid, 0)
      ..lineTo(grid, 0)
      ..quadraticBezierTo(grid * 1.5, 0, grid * 1.5, -grid * .5)
      ..lineTo(grid * 1.5, -extent);
    canvas.drawPath(
      path,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = intro ? 10 : 6
        ..color = const Color(0xffc0c8fc),
    );
    for (final pt in [
      Offset(-2 * grid, grid * 2),
      Offset(0, 0),
      Offset(grid * 1.5, -grid * 2),
    ]) {
      canvas.drawCircle(pt, intro ? 11 : 7, Paint()..color = brandPrimary);
      canvas.drawCircle(pt, intro ? 6 : 4, Paint()..color = brandLime);
    }
    canvas.restore();
    canvas.drawRect(
      area,
      Paint()
        ..shader =
            (intro
                    ? const RadialGradient(
                        colors: [brandMist, brandMist, Color(0x00eff2ff)],
                        stops: [0, .34, 1],
                        radius: .92,
                      )
                    : const LinearGradient(
                        colors: [brandMist, brandMist, Color(0x66eff2ff)],
                        stops: [0, .36, .73],
                      ))
                .createShader(area),
    );
  }

  @override
  bool shouldRepaint(_Streets old) => old.intro != intro;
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
  Widget build(BuildContext context) => StreetSurface(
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
                  width: 44,
                  excludeFromSemantics: true,
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Semantics(
                    header: true,
                    label: '$appCategory $appName',
                    excludeSemantics: true,
                    child: const Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          appCategory,
                          style: TextStyle(
                            color: brandPrimary,
                            fontWeight: FontWeight.w800,
                            fontSize: 12,
                            height: 1.3,
                            letterSpacing: .8,
                          ),
                        ),
                        Text(
                          appName,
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
                  border: Border.all(color: const Color(0xffd4dbef)),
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
                                color: brandPrimary,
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
                        foregroundColor: brandPrimary,
                        disabledForegroundColor: brandPrimary,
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
                                color: brandPrimary,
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
