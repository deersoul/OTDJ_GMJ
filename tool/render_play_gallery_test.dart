// Run with flutter test --no-pub tool/render_play_gallery_test.dart.
// Keep 화면원본 under root to reproduce the gallery without the emulator.
import 'dart:io';
import 'dart:math' as math;
import 'dart:ui' as ui;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ontong_map/brand.dart';
import 'render_brand_test.dart' as brand;

const indigo = Color(0xff393ac1);
const ink = Color(0xff141946);
const lime = brandLime;
const white = Colors.white;
const lilac = Color(0xffb4bdff);
const glow = Color(0xff5c54ee);
const shadow = Color(0xff252697);
const spec = [
  ('대전 지역화폐', '어디서 쓸까?', Color(0xff4846df), Color(0xff222581), white, lime),
  ('가게 이름과', '주소를 따로 검색', Color(0xffeff3ff), Color(0xffadbdfd), ink, indigo),
  ('주유소도 카페도', '한 번에 선택', Color(0xffe1ff81), Color(0xffc0ec59), ink, indigo),
  ('지도를 옮겨서', '이 지역 재검색', Color(0xff4145d7), Color(0xff242885), white, lime),
  ('건물 안 가게도', '가나다순 정렬', Color(0xffeef1ff), Color(0xffb7bfff), ink, indigo),
  ('자주 가는 곳은', '즐겨찾기에 쏙', Color(0xff20235b), Color(0xff3736b1), white, lime),
];
Paint fill(Color color) => Paint()
  ..color = color
  ..isAntiAlias = true;
Paint pen(Color color, double weight) => fill(color)
  ..style = PaintingStyle.stroke
  ..strokeWidth = weight
  ..strokeCap = StrokeCap.round
  ..strokeJoin = StrokeJoin.round;
RRect box(double x, double y, double w, double h, double r) =>
    RRect.fromRectAndRadius(Rect.fromLTWH(x, y, w, h), Radius.circular(r));
void twinkle(Canvas c, double x, double y, double a, Color color) {
  final p = Path()
    ..moveTo(0, -1)
    ..quadraticBezierTo(.09, -.12, .93, 0)
    ..quadraticBezierTo(.09, .12, 0, 1)
    ..quadraticBezierTo(-.09, .12, -.93, 0)
    ..quadraticBezierTo(-.09, -.12, 0, -1);
  c.save();
  c.translate(x, y);
  c.scale(a);
  c.drawPath(p, fill(color));
  c.restore();
}

void pictogram(Canvas c, int n) {
  final dark = spec[n].$5 == white;
  final back = dark ? shadow : const Color(0xff282579);
  final edge = dark ? lilac : const Color(0xff7d83ed);
  final accent = dark ? lime : indigo;
  final shine = dark ? white : glow;
  void stack(Path p, Color front, {Color? side, double d = 11}) {
    for (var i = d; i > 0; i--) {
      c.drawPath(p.shift(Offset(-i * .32, i)), fill(side ?? back));
    }
    c.drawPath(p, fill(front));
  }

  c.save();
  c.rotate([.17, -.14, .16, .12, -.13, .15][n]);
  switch (n) {
    case 0:
      // Reuse the same storefront pin as the launch icon.
      c.scale(2.46);
      c.translate(-50, -50);
      c.clipRect(const Rect.fromLTWH(16, 10, 68, 80));
      final pin = Path()
        ..moveTo(50, 87)
        ..cubicTo(44, 87, 17, 58, 17, 43)
        ..cubicTo(17, 24, 31, 11, 50, 11)
        ..cubicTo(69, 11, 83, 24, 83, 43)
        ..cubicTo(83, 58, 56, 87, 50, 87)
        ..close();
      stack(pin, lime, side: const Color(0xff85b632), d: 4);
      c.clipPath(pin);
      brand.mark(c);
      break;
    case 1:
      final stem = Path()..addRRect(box(-15, -6, 30, 88, 14));
      c.save();
      c.translate(20, 23);
      c.rotate(-.75);
      stack(stem, indigo);
      c.restore();
      final ring = Path()
        ..addOval(Rect.fromCircle(center: const Offset(-14, -19), radius: 71));
      stack(ring, glow);
      c.drawCircle(const Offset(-14, -19), 51, fill(white));
      c.drawCircle(const Offset(-14, -19), 40, fill(lime));
      c.drawArc(
        const Rect.fromLTWH(-42, -47, 56, 56),
        3.52,
        .92,
        false,
        pen(white, 8),
      );
      break;
    case 2:
      stack(Path()..addRRect(box(-81, -82, 162, 156, 38)), indigo);
      for (final y in [-32.0, 23.0]) {
        c.drawPath(
          Path()
            ..moveTo(-50, y)
            ..lineTo(-39, y + 11)
            ..lineTo(-20, y - 12),
          pen(lime, 12),
        );
        c.drawLine(Offset(4, y), Offset(46, y), pen(white, 12));
      }
      break;
    case 3:
      for (int i = 0; i < 3; i++) {
        final x = -90.0 + i * 60, y = i == 1 ? -47.0 : -69.0;
        final v = i == 1 ? -22.0 : 22.0;
        stack(
          Path()
            ..moveTo(x, y)
            ..relativeLineTo(60, v)
            ..relativeLineTo(0, 129)
            ..relativeLineTo(-60, -v)
            ..close(),
          [white, lilac, white][i],
          d: 8,
        );
      }
      c.drawPath(
        Path()
          ..moveTo(-90, 26)
          ..lineTo(-30, 46)
          ..lineTo(-10, -12)
          ..lineTo(30, 1)
          ..lineTo(90, -25),
        pen(glow, 12),
      );
      c.drawCircle(const Offset(-10, -12), 22, fill(indigo));
      c.drawCircle(const Offset(-10, -12), 12, fill(lime));
      break;
    case 4:
      stack(Path()..addRRect(box(-68, -57, 136, 133, 14)), indigo);
      c.drawRRect(box(-46, -2, 33, 43, 6), fill(white));
      c.drawRRect(box(5, -2, 39, 78, 6), fill(lime));
      for (int i = 0; i < 5; i++) {
        final x = -85.0 + i * 34;
        final a = -65.0 + i * 26;
        final p = Path()
          ..moveTo(a, -75)
          ..relativeLineTo(26, 0)
          ..lineTo(x + 34, -34)
          ..lineTo(x + 34, -29)
          ..cubicTo(x + 34, -5, x, -5, x, -29)
          ..close();
        stack(p, [glow, white, glow, white, glow][i], d: 7);
      }
      break;
    case 5:
      final ribbon = Path()
        ..moveTo(-65, 74)
        ..lineTo(-65, -64)
        ..quadraticBezierTo(-65, -85, -44, -85)
        ..lineTo(44, -85)
        ..quadraticBezierTo(65, -85, 65, -64)
        ..lineTo(65, 74)
        ..quadraticBezierTo(65, 87, 53, 80)
        ..lineTo(0, 46)
        ..lineTo(-53, 80)
        ..quadraticBezierTo(-65, 87, -65, 74);
      stack(ribbon, lime, side: const Color(0xff8db935));
      c.drawPath(
        Path()
          ..moveTo(-31, -19)
          ..lineTo(-8, 5)
          ..lineTo(30, -40),
        pen(indigo, 16),
      );
      break;
  }
  c.restore();
  twinkle(c, 96, -76, 24, accent);
  twinkle(c, -100, 51, 16, shine);
  c.drawCircle(const Offset(-91, -88), 7, fill(edge));
}

void design(Canvas c, ui.Image snap, int i, double h, double inset) {
  final d = spec[i];
  final page = Rect.fromLTWH(0, 0, 1080, h);
  final square = snap.width == snap.height, cover = h == 1728;
  final dark = d.$5 == white;
  c.drawRect(
    page,
    Paint()
      ..shader = LinearGradient(
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
        colors: [d.$3, d.$4],
      ).createShader(page),
  );
  // A street grid and a single itinerary echo the header on the map screen.
  c.save();
  c.translate(540, h * .6);
  c.rotate(-.33);
  final grid = pen(
    (dark ? white : indigo).withValues(alpha: dark ? 0.065 : .075),
    11,
  );
  for (int t = -10; t <= 10; t++) {
    double p = t * 148.0;
    c.drawLine(Offset(-1800, p), Offset(1800, p), grid);
    c.drawLine(Offset(p, -1800), Offset(p, 1800), grid);
  }
  c.restore();
  c.drawRect(
    Rect.fromLTWH(0, 0, 1080, h * .6),
    Paint()
      ..shader = LinearGradient(
        begin: Alignment.topCenter,
        end: Alignment.bottomCenter,
        colors: [d.$3, d.$3.withValues(alpha: 0)],
      ).createShader(Rect.fromLTWH(0, 0, 1080, h * .38)),
  );
  final route = Path()
    ..moveTo(1120, -65)
    ..lineTo(910, 118)
    ..quadraticBezierTo(830, 190, 925, 249)
    ..lineTo(1012, 298)
    ..quadraticBezierTo(1091, 344, 1103, 371);
  c.drawPath(route, pen((dark ? white : indigo).withValues(alpha: .13), 17));
  c.save();
  if (i.isOdd) {
    c.translate(1080, 0);
    c.scale(-1, 1);
  }
  final trail = Path()
    ..moveTo(-20, h * .30)
    ..lineTo(163, h * .44)
    ..lineTo(87, h * .49)
    ..quadraticBezierTo(35, h * .51, 35, h * .55)
    ..lineTo(35, h * .72)
    ..quadraticBezierTo(35, h * .76, 110, h * .79)
    ..lineTo(677, h - 180)
    ..lineTo(716, h + 20);
  c.drawPath(trail, pen((dark ? lilac : indigo).withValues(alpha: .46), 15));
  c.drawCircle(Offset(35, h * .65), 20, fill(indigo));
  c.drawCircle(Offset(35, h * .65), 10, fill(lime));
  c.restore();
  final top = square
      ? 355.0
      : cover
      ? 296.0
      : 338.0;
  final factor = cover
      ? 0.91
      : square
      ? 1.015
      : 1.0;
  c.save();
  c.translate(895, top * .495);
  c.scale(factor * 1.12);
  pictogram(c, i);
  c.restore();
  void title(String text, double y, Color color) {
    final f = 104 * factor;
    final tp = TextPainter(
      text: TextSpan(
        text: text,
        style: TextStyle(
          color: color,
          fontFamily: 'Square',
          fontSize: f,
          letterSpacing: -f * .048,
          height: 1.09,
        ),
      ),
      textDirection: TextDirection.ltr,
    )..layout();
    final k = math.min(1.0, 684.0 / tp.width);
    c.save();
    c.translate(square ? 57 : 78, y - tp.height * k * .49);
    c.scale(k);
    tp.paint(c, Offset.zero);
    c.restore();
    tp.dispose();
  }

  title(d.$1, top * .33, d.$5);
  title(d.$2, top * .67, d.$6);
  // Keep the original aspect ratio and all the app's content, including map attribution.
  final view = Rect.fromLTRB(
    0,
    inset,
    snap.width.toDouble(),
    snap.height - inset * (square ? .86 : .76),
  );
  final w = square
      ? 984.0
      : cover
      ? 925.0
      : inset == 44
      ? 890.0
      : 910.0;
  final dest = Rect.fromLTWH((1080 - w) / 2, top, w, w / view.size.aspectRatio);
  final mask = RRect.fromRectAndRadius(dest, Radius.circular(square ? 36 : 48));
  for (final (blur, y, opacity) in [(37.0, 19.0, .25), (9.0, 5.0, .11)]) {
    c.drawRRect(
      mask.shift(Offset(0, y)),
      fill(ink.withValues(alpha: opacity))
        ..maskFilter = MaskFilter.blur(BlurStyle.normal, blur),
    );
  }
  c.drawRRect(
    mask.inflate(6),
    fill(white.withValues(alpha: dark ? 0.52 : .97)),
  );
  c.save();
  c.clipRRect(mask);
  c.drawImageRect(
    snap,
    view,
    dest,
    Paint()..filterQuality = FilterQuality.high,
  );
  c.restore();
}

Future<ui.Image> decode(String path) async {
  final codec = await ui.instantiateImageCodec(await File(path).readAsBytes());
  final img = (await codec.getNextFrame()).image;
  codec.dispose();
  return img;
}

const channels = ['01_모바일', '02_폴더블', '03_태블릿_7인치'];
const shots = [
  ['coffeeMap', 'query2', 'filter2', 'medarea', 'mall', 'saved'],
  ['foldmain', 'cover2', 'cover3', 'foldarea', 'fold5', 'fold6'],
  ['tabmain', 'tab2', 'tab3', 'tabarea', 'tab5', 'tab6'],
];
const filenames = [
  '01_가맹점지도',
  '02_상호주소검색',
  '03_업종선택',
  '04_이동후재검색',
  '05_건물별정렬',
  '06_즐겨찾기',
];
const root = 'dist/온통쓸지도_v0.1.14_마켓';
const captureDir = 'build/play14';
void main() {
  test('Render store gallery', () async {
    final f = File('C:/Windows/Fonts/NanumSquareEB.ttf');
    await (FontLoader('Square')
          ..addFont(Future.value(ByteData.sublistView(await f.readAsBytes()))))
        .load();
    final searchPreviews = <ui.Image>[];
    for (int j = 0; j < 3; j++) {
      final thumbs = <ui.Image>[];
      for (int i = 0; i < 6; i++) {
        final name = shots[j][i];
        final cover = name.startsWith('cover');
        final folder = channels[j];
        final state = j == 1 ? (cover ? '_접힘' : '_펼침') : '';
        final file = '${filenames[i]}$state.png';
        final raw = '$root/화면원본/$folder/$file';
        final capture = '$captureDir/$name.png';
        final output = '$root/홍보용/$folder/$file';
        if (File(raw).existsSync() &&
            File(output).existsSync() &&
            !File(capture).existsSync()) {
          thumbs.add(await decode(output));
          continue;
        }
        final p = File(capture).existsSync() ? capture : raw;
        expect(File(p).existsSync(), isTrue, reason: 'Missing capture $p');
        final src = await decode(p);
        final square = src.width == src.height;
        final double h = square
            ? 1440
            : cover
            ? 1728
            : 1920;
        final double inset = square
            ? 60
            : cover
            ? 72
            : j == 0
            ? 63
            : 44;
        final double scale = square
            ? 1.5
            : cover
            ? 1200 / 1080
            : 1;
        await brand.render(
          output,
          (1080 * scale).round(),
          (h * scale).round(),
          (c) {
            c.scale(scale);
            design(c, src, i, h, inset);
          },
        );
        if (p == capture) {
          await brand.render(
            raw,
            src.width,
            src.height,
            (c) => c.drawImage(src, Offset.zero, Paint()),
          );
        }
        thumbs.add(await decode(output));
        debugPrint('$file / $name');
        src.dispose();
      }
      if (thumbs.length == 6) {
        final double height = j == 1 ? 1340 : 1570;
        await brand.render(
          '$root/${channels[j]}_미리보기.png',
          1350,
          height.toInt(),
          (c) {
            c.drawColor(const Color(0xfff3f4fa), BlendMode.src);
            for (int i = 0; i < 6; i++) {
              final t = thumbs[i];
              final view =
                  Offset.zero & Size(t.width.toDouble(), t.height.toDouble());
              final frame = Rect.fromLTWH(
                20 + (i % 3) * 443,
                20 + (i ~/ 3) * ((height - 20) / 2),
                424,
                (height - 60) / 2,
              );
              final rect = Alignment.center.inscribe(
                applyBoxFit(BoxFit.contain, view.size, frame.size).destination,
                frame,
              );
              c.drawImageRect(
                t,
                view,
                rect,
                Paint()..filterQuality = FilterQuality.high,
              );
            }
          },
        );
      }
      searchPreviews.add(thumbs[1].clone());
      for (final t in thumbs) {
        t.dispose();
      }
    }
    await brand.render('$root/검색화면_미리보기.png', 1656, 984, (c) {
      c.drawColor(const Color(0xfff3f4fa), BlendMode.src);
      for (final (index, preview) in searchPreviews.indexed) {
        final imageRect =
            Offset.zero &
            Size(preview.width.toDouble(), preview.height.toDouble());
        final cell = Rect.fromLTWH(12 + 548.0 * index, 12, 536, 960);
        final dest = Alignment.center.inscribe(
          applyBoxFit(BoxFit.contain, imageRect.size, cell.size).destination,
          cell,
        );
        c.drawImageRect(
          preview,
          imageRect,
          dest,
          Paint()..filterQuality = FilterQuality.high,
        );
      }
    });
    for (final preview in searchPreviews) {
      preview.dispose();
    }
  }, timeout: const Timeout(Duration(minutes: 5)));
}
