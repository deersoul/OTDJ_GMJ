import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';
import 'dart:ui' as ui;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

// Rebuild with flutter test tool/render_brand_test.dart from the project root.
const blue = Color(0xff3437af);
const lime = Color(0xffdcff69);
const ice = Color(0xffeff2ff);
Paint ink(Color c) => Paint()..color = c;

void mark(Canvas c, {bool rounded = false}) {
  final box = const Rect.fromLTWH(0, 0, 100, 100);
  c.drawRRect(
    RRect.fromRectAndRadius(box, Radius.circular(rounded ? 24 : 0)),
    Paint()
      ..shader = const LinearGradient(
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
        colors: [Color(0xff5452e5), Color(0xff272997)],
      ).createShader(box),
  );
  final pin = Path()
    ..moveTo(50, 87)
    ..cubicTo(44, 87, 17, 58, 17, 43)
    ..cubicTo(17, 24, 31, 11, 50, 11)
    ..cubicTo(69, 11, 83, 24, 83, 43)
    ..cubicTo(83, 58, 56, 87, 50, 87)
    ..close();
  c.drawPath(pin, ink(lime));
  // Three scalloped storefront awnings and a friendly smile.
  final roof = Path()
    ..moveTo(30.5, 40)
    ..lineTo(35, 29)
    ..quadraticBezierTo(35.5, 27, 38, 27)
    ..lineTo(62, 27)
    ..quadraticBezierTo(64.5, 27, 65, 29)
    ..lineTo(69.5, 40)
    ..cubicTo(69.5, 48.5, 56.5, 48.5, 56.5, 40)
    ..cubicTo(56.5, 48.5, 43.5, 48.5, 43.5, 40)
    ..cubicTo(43.5, 48.5, 30.5, 48.5, 30.5, 40)
    ..close();
  c.drawPath(roof, ink(blue));
  c.drawPath(
    Path()
      ..moveTo(39, 54)
      ..quadraticBezierTo(50, 65, 61, 54),
    ink(blue)
      ..strokeWidth = 5
      ..strokeCap = StrokeCap.round
      ..style = PaintingStyle.stroke,
  );
}

Future<void> render(
  String path,
  int width,
  int height,
  void Function(Canvas) draw, {
  bool alpha = false,
}) async {
  final r = ui.PictureRecorder();
  draw(Canvas(r));
  final picture = r.endRecording();
  final image = await picture.toImage(width, height);
  final output = File(path);
  await output.parent.create(recursive: true);
  final bytes = await image.toByteData(
    format: alpha ? ui.ImageByteFormat.png : ui.ImageByteFormat.rawRgba,
  );
  final data = bytes!.buffer.asUint8List();
  await output.writeAsBytes(alpha ? data : rgbPng(width, height, data));
  image.dispose();
  picture.dispose();
}

// Encode opaque iOS icons and Play feature graphics without an alpha channel.
Uint8List rgbPng(int width, int height, Uint8List data) {
  final dst = BytesBuilder()..add([137, 80, 78, 71, 13, 10, 26, 10]);
  Uint8List be(int x) => (ByteData(4)..setUint32(0, x)).buffer.asUint8List();
  void chunk(String kind, List<int> body) {
    final bytes = [...ascii.encode(kind), ...body];
    var crc = 0xffffffff;
    for (final v in bytes) {
      crc ^= v;
      for (var i = 0; i < 8; i++) {
        crc = (crc >>> 1) ^ ((crc & 1) == 0 ? 0 : 0xedb88320);
      }
    }
    dst
      ..add(be(body.length))
      ..add(bytes)
      ..add(be(crc ^ 0xffffffff));
  }

  chunk('IHDR', [...be(width), ...be(height), 8, 2, 0, 0, 0]);
  final rows = Uint8List(height * (1 + width * 3));
  int p = 0, q = 0;
  for (int y = 0; y < height; y++) {
    q++;
    for (int x = 0; x < width; x++) {
      for (int j = 0; j < 3; j++) {
        rows[q++] = data[p++];
      }
      p++;
    }
  }
  chunk('IDAT', zlib.encode(rows));
  chunk('IEND', []);
  return dst.toBytes();
}

void graphic(Canvas c) {
  c.drawColor(ice, BlendMode.src);
  c.save();
  c.translate(790, 250);
  c.rotate(-.3);
  final streets = Paint()
    ..color = Colors.white
    ..strokeWidth = 13;
  for (int i = -3; i <= 3; i++) {
    final x = 130.0 * i;
    c.drawLine(Offset(x, -400), Offset(x, 400), streets);
    c.drawLine(Offset(-360, x), Offset(380, x), streets);
  }
  final route = Path()
    ..moveTo(-195, 430)
    ..lineTo(-195, 130)
    ..quadraticBezierTo(-195, 65, -130, 65)
    ..lineTo(80, 65)
    ..quadraticBezierTo(130, 65, 130, 15)
    ..lineTo(130, -400);
  c.drawPath(
    route,
    Paint()
      ..color = const Color(0xffaebafa)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 19,
  );
  for (final pt in [const Offset(-195, 195), const Offset(130, -195)]) {
    c.drawCircle(pt, 24, ink(blue));
    c.drawCircle(pt, 13, ink(lime));
  }
  c.restore();
  c.drawRect(
    const Rect.fromLTWH(0, 0, 650, 500),
    Paint()
      ..shader = const LinearGradient(
        colors: [ice, ice, Color(0x00eff2ff)],
        stops: [0, .63, 1],
      ).createShader(const Rect.fromLTWH(0, 0, 650, 500)),
  );
  c.save();
  c.translate(632, 109);
  c.scale(2.82);
  mark(c, rounded: true);
  c.restore();
  void label(String s, double x, double y, double size, Color color) {
    final tp = TextPainter(
      text: TextSpan(
        text: s,
        style: TextStyle(
          color: color,
          fontFamily: 'Square',
          fontSize: size,
          letterSpacing: -size * .045,
        ),
      ),
      textDirection: TextDirection.ltr,
    )..layout();
    tp.paint(c, Offset(x, y));
    tp.dispose();
  }

  label('대전 지역화폐', 90, 132, 36, blue);
  label('온통쓸지도', 84, 188, 100, const Color(0xff171b42));
  label('내 주변 가맹점을 한눈에', 90, 325, 32, blue);
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  test('render original store and launcher artwork', () async {
    Future<void> icon(
      String path,
      int size, {
      bool rounded = false,
      bool alpha = false,
    }) => render(path, size, size, (c) {
      c.scale(size / 100);
      mark(c, rounded: rounded);
    }, alpha: alpha);
    await icon('assets/logo.png', 512, rounded: true, alpha: true);
    await icon('market/icon-512.png', 512, alpha: true);
    for (final entry in {
      'mdpi': 48,
      'hdpi': 72,
      'xhdpi': 96,
      'xxhdpi': 144,
      'xxxhdpi': 192,
    }.entries) {
      await icon(
        'android/app/src/main/res/mipmap-${entry.key}/ic_launcher.png',
        entry.value,
        rounded: true,
        alpha: true,
      );
    }
    const ios = 'ios/Runner/Assets.xcassets/AppIcon.appiconset';
    final items =
        jsonDecode(File('$ios/Contents.json').readAsStringSync())['images']
            as List;
    for (final item in items) {
      if (item['filename'] == null) continue;
      final size =
          double.parse(item['size'].split('x').first) *
          int.parse(item['scale'][0]);
      await icon('$ios/${item['filename']}', size.round());
    }
    final font = File(
      Platform.environment['ONTONG_FONT'] ??
          'C:/Windows/Fonts/NanumSquareEB.ttf',
    );
    await (FontLoader('Square')
          ..addFont(Future.value(ByteData.sublistView(font.readAsBytesSync()))))
        .load();
    await render('market/feature-1024x500.png', 1024, 500, graphic);
  });
}
