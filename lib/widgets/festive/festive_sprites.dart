import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/painting.dart';

abstract final class FestiveSprites {
  static const cell = 64.0;
  static const bulbScale = 4.0;
  static const bulbAnchor = Offset(cell / 2, 8);

  static const dot = Rect.fromLTWH(0, 0, cell, cell);
  static const crystal = Rect.fromLTWH(cell, 0, cell, cell);
  static const glow = Rect.fromLTWH(cell * 2, 0, cell, cell);
  static const bulb = Rect.fromLTWH(cell * 3, 0, cell, cell);
  static const shine = Rect.fromLTWH(cell * 4, 0, cell, cell);
  static const cap = Rect.fromLTWH(cell * 5, 0, cell, cell);

  static ui.Image? _atlas;

  static ui.Image get atlas => _atlas ??= _draw();

  static ui.Image _draw() {
    final recorder = ui.PictureRecorder();
    final canvas = Canvas(recorder);
    const m = cell / 2;
    canvas.drawCircle(
      const Offset(m, m),
      m,
      Paint()
        ..shader = ui.Gradient.radial(
          const Offset(m, m),
          m,
          const [Color(0xFFFFFFFF), Color(0xB3FFFFFF), Color(0x00FFFFFF)],
          const [0, 0.45, 1],
        ),
    );
    canvas
      ..save()
      ..translate(cell + m, m);
    void arms(double width, Color color, {double blur = 0}) {
      final paint = Paint()
        ..color = color
        ..strokeWidth = width
        ..strokeCap = StrokeCap.round
        ..style = PaintingStyle.stroke;
      if (blur > 0) paint.maskFilter = MaskFilter.blur(BlurStyle.normal, blur);
      for (var k = 0; k < 6; k++) {
        canvas
          ..save()
          ..rotate(k * math.pi / 3);
        final path = Path()
          ..moveTo(0, 0)
          ..lineTo(0, -m * 0.86);
        for (final (f, l) in const [(0.34, 0.2), (0.56, 0.24), (0.76, 0.15)]) {
          path
            ..moveTo(0, -m * f)
            ..lineTo(-m * l, -m * (f + l * 0.9))
            ..moveTo(0, -m * f)
            ..lineTo(m * l, -m * (f + l * 0.9));
        }
        canvas
          ..drawPath(path, paint)
          ..restore();
      }
    }

    arms(cell * 0.09, const Color(0x99BEE1FF), blur: 2.2);
    arms(cell * 0.04, const Color(0xFFFFFFFF));
    canvas
      ..drawCircle(
        Offset.zero,
        m * 0.1,
        Paint()..color = const Color(0xFFFFFFFF),
      )
      ..restore();

    canvas.drawCircle(
      const Offset(cell * 2 + m, m),
      m,
      Paint()
        ..shader = ui.Gradient.radial(const Offset(cell * 2 + m, m), m, const [
          Color(0xFFFFFFFF),
          Color(0x00FFFFFF),
        ]),
    );

    void inBulb(double left, void Function() draw) {
      canvas
        ..save()
        ..translate(left + bulbAnchor.dx, bulbAnchor.dy)
        ..scale(bulbScale);
      draw();
      canvas.restore();
    }

    inBulb(cell * 3, () {
      final glass = Path()
        ..moveTo(-2.3, 3.4)
        ..cubicTo(-4.8, 6, -4.4, 12.6, 0, 13.6)
        ..cubicTo(4.4, 12.6, 4.8, 6, 2.3, 3.4)
        ..close();
      canvas.drawPath(
        glass,
        Paint()
          ..shader = ui.Gradient.radial(
            const Offset(-1.2, 6.5),
            7.5,
            const [Color(0xFFFFFFFF), Color(0xFFF2F2F2), Color(0xFFB8B8B8)],
            const [0, 0.35, 1],
          ),
      );
    });
    inBulb(cell * 4, () {
      canvas.drawOval(
        const Rect.fromLTWH(-2.2, 5, 1.6, 3.6),
        Paint()..color = const Color(0xC0FFFFFF),
      );
    });
    inBulb(cell * 5, () {
      canvas.drawRRect(
        RRect.fromRectAndRadius(
          const Rect.fromLTWH(-2.4, 0, 4.8, 3.6),
          const Radius.circular(0.8),
        ),
        Paint()
          ..shader = ui.Gradient.linear(
            const Offset(-2.4, 0),
            const Offset(2.4, 0),
            const [Color(0xFF6B5A2A), Color(0xFFE4CD85), Color(0xFF5A4A20)],
            const [0, 0.5, 1],
          ),
      );
    });
    return recorder.endRecording().toImageSync(cell.toInt() * 6, cell.toInt());
  }
}
