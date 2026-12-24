import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:onset/l10n/l10n.dart';
import 'package:onset/theme.dart';
import 'package:onset/utils/context_extensions.dart';
import 'package:onset/widgets/festive/festive_sprites.dart';
import 'package:onset/widgets/launch/onset_mark.dart';
import 'package:onset/widgets/motion/motion.dart';

abstract final class FestiveIntro {
  static const duration = Duration(milliseconds: 2800);
  static const reveal = 0.78;

  static const _ice = Color(0xFF7FD4FF);
  static const _ground = Color(0xFF06070A);

  static double span(double t, double a, double b, [Curve c = Curves.linear]) =>
      c.transform(((t - a) / (b - a)).clamp(0.0, 1.0));

  static List<Offset> _flake(double r) {
    const w = 3.2 / 56;
    final pts = <Offset>[];
    for (var k = 0; k < 6; k++) {
      final a = -math.pi / 2 + k * math.pi / 3;
      final cs = math.cos(a), sn = math.sin(a);
      Offset p(double d, double o) =>
          Offset(r * (d * cs - o * sn), r * (d * sn + o * cs));
      for (final (d, o) in const [
        (w * 1.6, -w),
        (0.5, -w),
        (0.7, -w - 0.2),
        (0.74, -w - 0.16),
        (0.58, -w),
        (0.76, -w),
        (0.89, -w - 0.13),
        (0.93, -w - 0.09),
        (0.84, -w),
        (1.0, -w * 0.6),
        (1.0, w * 0.6),
        (0.84, w),
        (0.93, w + 0.09),
        (0.89, w + 0.13),
        (0.76, w),
        (0.58, w),
        (0.74, w + 0.16),
        (0.7, w + 0.2),
        (0.5, w),
        (w * 1.6, w),
      ]) {
        pts.add(p(d, o));
      }
    }
    return pts;
  }

  static Path _closed(List<Offset> pts) => Path()..addPolygon(pts, true);

  static List<Offset> sample(Path path, int n) {
    final metric = path.computeMetrics().first;
    return [
      for (var i = 0; i < n; i++)
        metric.getTangentForOffset(metric.length * i / n)!.position,
    ];
  }

  static Path roundedSquare(double side, double radius) {
    final h = side / 2, r = radius;
    return Path()
      ..moveTo(0, -h)
      ..lineTo(h - r, -h)
      ..arcToPoint(Offset(h, -h + r), radius: Radius.circular(r))
      ..lineTo(h, h - r)
      ..arcToPoint(Offset(h - r, h), radius: Radius.circular(r))
      ..lineTo(-h + r, h)
      ..arcToPoint(Offset(-h, h - r), radius: Radius.circular(r))
      ..lineTo(-h, -h + r)
      ..arcToPoint(Offset(-h + r, -h), radius: Radius.circular(r))
      ..close();
  }

  static final _cache = <double, (List<Offset>, List<Offset>, Path)>{};

  static (List<Offset>, List<Offset>, Path) shapes(double side) =>
      _cache.putIfAbsent(side, () {
        final flake = _closed(_flake(side / 2 * 0.98));
        return (
          sample(flake, 360),
          sample(roundedSquare(side, side * 31 / 120), 360),
          flake,
        );
      });
}

class FestiveIntroFrame extends StatelessWidget {
  const FestiveIntroFrame({
    super.key,
    required this.t,
    required this.slot,
    required this.slotIsReal,
    required this.slotRadius,
    this.splash,
    this.fromTile = false,
    this.tileKey,
  });

  final double t;
  final Rect slot;
  final bool slotIsReal;
  final double? slotRadius;
  final Rect? splash;
  final bool fromTile;
  final Key? tileKey;

  @override
  Widget build(BuildContext context) {
    const span = FestiveIntro.span;
    final size = MediaQuery.sizeOf(context);
    final tablet = isLargeScreenSize(size);
    final side = tablet ? 150.0 : 120.0;
    final center = size.center(const Offset(0, -12));
    final ground = 1 - span(t, 0.74, 0.86, Curves.ease);
    final flight = span(t, 0.66, 0.86, OnsetMotion.standard);
    final tileIn = span(t, 0.6, 0.66);
    final tileCenter = Offset.lerp(center, slot.center, flight)!;
    final rest = side / OnsetMark.designSize;
    final tileScale =
        rest + (slot.width / OnsetMark.designSize - rest) * flight;
    final radius = slotRadius == null || slot.width <= 0
        ? 31 / 120 * OnsetMark.designSize
        : 31 / 120 * OnsetMark.designSize +
              (slotRadius! * OnsetMark.designSize / slot.width -
                      31 / 120 * OnsetMark.designSize) *
                  flight;
    final tileOpacity = tileIn * (slotIsReal ? 1.0 : 1 - span(t, 0.84, 0.94));
    final greet = span(t, 0.6, 0.66) * (1 - span(t, 0.7, 0.76));
    final splashOut = 1 - span(t, 0, 0.06);
    final splash = fromTile
        ? this.splash ??
              Rect.fromCenter(
                center: size.center(Offset.zero),
                width: OnsetMark.designSize,
                height: OnsetMark.designSize,
              )
        : null;

    final frame = Stack(
      fit: StackFit.expand,
      children: [
        if (ground > 0)
          CustomPaint(
            painter: _Backdrop(t: t, alpha: ground, tablet: tablet),
          ),
        if (splash != null && splashOut > 0)
          Positioned.fromRect(
            rect: splash,
            child: Opacity(
              opacity: splashOut,
              child: OnsetMarkTile(size: splash.width, drawnSize: splash.width),
            ),
          ),
        if (t < 0.72)
          Positioned(
            left: center.dx - side,
            top: center.dy - side,
            width: side * 2,
            height: side * 2,
            child: CustomPaint(
              painter: _Flake(t: t, side: side),
            ),
          ),
        if (t >= 0.6)
          Positioned(
            left: tileCenter.dx - OnsetMark.designSize / 2,
            top: tileCenter.dy - OnsetMark.designSize / 2,
            width: OnsetMark.designSize,
            height: OnsetMark.designSize,
            child: Transform.scale(
              scale: tileScale,
              child: Opacity(
                key: tileKey,
                opacity: tileOpacity.clamp(0.0, 1.0),
                child: OnsetMarkTile(
                  radius: radius,
                  drawnSize: OnsetMark.designSize * tileScale,
                  glow: [
                    BoxShadow(
                      color: OnsetTokens.accent.withValues(
                        alpha: 0.3 * (1 - flight),
                      ),
                      blurRadius: tablet ? 48 : 40,
                    ),
                  ],
                ),
              ),
            ),
          ),
        if (t > 0.58 && t < 0.86)
          Positioned.fill(
            child: CustomPaint(
              painter: _Sparks(t: t, center: center, reach: side * 1.15),
            ),
          ),
        if (greet > 0)
          Positioned(
            left: 0,
            right: 0,
            top: center.dy + side / 2 + (tablet ? 34 : 28),
            child: Opacity(
              opacity: greet,
              child: Text(
                context.l10n.festiveGreeting.toUpperCase(),
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontFamily: OnsetTokens.bodyFamily,
                  fontSize: tablet ? 15 : 13,
                  fontWeight: FontWeight.w500,
                  letterSpacing: tablet ? 8 : 6,
                  color: const Color(0xC7FFFFFF),
                  decoration: TextDecoration.none,
                ),
              ),
            ),
          ),
        if (ground > 0 && t < 0.74)
          Positioned(
            left: 0,
            right: 0,
            top: MediaQuery.paddingOf(context).top,
            height: 70,
            child: CustomPaint(painter: _Garland(t: t)),
          ),
      ],
    );
    return ground > 0.5
        ? AnnotatedRegion<SystemUiOverlayStyle>(
            value: SystemUiOverlayStyle.light,
            child: frame,
          )
        : frame;
  }
}

class _Backdrop extends CustomPainter {
  _Backdrop({required this.t, required this.alpha, required this.tablet});

  final double t;
  final double alpha;
  final bool tablet;

  static const _bokeh = [
    Color(0xFFFF5A4E),
    Color(0xFFFFC94A),
    Color(0xFF9BE27A),
    Color(0xFFFF8A3D),
  ];

  double _r(int i, int k) {
    final v = math.sin(i * 12.9898 + k * 78.233) * 43758.5453;
    return v - v.floorToDouble();
  }

  @override
  void paint(Canvas canvas, Size size) {
    final seconds = t * FestiveIntro.duration.inMilliseconds / 1000;
    final rect = Offset.zero & size;
    canvas.drawRect(
      rect,
      Paint()
        ..shader = ui.Gradient.radial(
          size.center(Offset.zero),
          size.longestSide * 0.7,
          [
            Color.lerp(
              const Color(0x000B1420),
              const Color(0xFF0B1420),
              alpha,
            )!,
            FestiveIntro._ground.withValues(alpha: alpha),
          ],
        ),
    );
    final scale = tablet ? 1.4 : 1.0;
    final bokehCount = tablet ? 22 : 12;
    for (var i = 0; i < bokehCount; i++) {
      final c = _bokeh[i % 4];
      final a =
          (0.07 + _r(i, 4) * 0.09) *
          (0.7 + 0.3 * math.sin(seconds * 1.1 + i)) *
          alpha;
      final p = Offset(
        _r(i, 1) * size.width,
        110 + _r(i, 2) * (size.height - 140),
      );
      final rr = (18 + _r(i, 3) * 38) * scale;
      canvas.drawCircle(
        p,
        rr,
        Paint()
          ..shader = ui.Gradient.radial(
            p,
            rr,
            [
              c.withValues(alpha: a),
              c.withValues(alpha: a * 0.55),
              c.withValues(alpha: 0),
            ],
            const [0, 0.75, 1],
          ),
      );
    }
    final count = tablet ? 170 : 80;
    final transforms = Float32List(count * 4);
    final rects = Float32List(count * 4);
    final colors = Int32List(count);
    const half = FestiveSprites.cell / 2;
    for (var i = 0; i < count; i++) {
      final s = (0.5 + _r(i, 8) * 1.9) * 3.4 / FestiveSprites.cell;
      final x = _r(i, 6) * size.width + math.sin(seconds * 0.7 + i) * 8;
      final y =
          (_r(i, 7) * size.height + (12 + _r(i, 9) * 36) * seconds) %
              (size.height + 12) -
          6;
      transforms
        ..[i * 4] = s
        ..[i * 4 + 1] = 0
        ..[i * 4 + 2] = x - s * half
        ..[i * 4 + 3] = y - s * half;
      rects
        ..[i * 4] = FestiveSprites.dot.left
        ..[i * 4 + 1] = FestiveSprites.dot.top
        ..[i * 4 + 2] = FestiveSprites.dot.right
        ..[i * 4 + 3] = FestiveSprites.dot.bottom;
      colors[i] = Color.fromRGBO(
        255,
        255,
        255,
        (0.2 + _r(i, 10) * 0.55) * alpha,
      ).toARGB32();
    }
    canvas.drawRawAtlas(
      FestiveSprites.atlas,
      transforms,
      rects,
      colors,
      BlendMode.modulate,
      null,
      Paint(),
    );
  }

  @override
  bool shouldRepaint(_Backdrop old) => old.t != t || old.alpha != alpha;
}

class _Flake extends CustomPainter {
  _Flake({required this.t, required this.side});

  final double t;
  final double side;

  @override
  void paint(Canvas canvas, Size size) {
    const span = FestiveIntro.span;
    final (flakePts, squarePts, flakePath) = FestiveIntro.shapes(side);
    final draw = span(t, 0.03, 0.4, Curves.easeInOut);
    final turn = -math.pi / 3 * (1 - span(t, 0.03, 0.5, Curves.easeInOutCubic));
    final morph = span(t, 0.42, 0.6, Curves.easeInOutExpo);
    final color = Color.lerp(
      FestiveIntro._ice,
      OnsetTokens.accent,
      span(t, 0.46, 0.62),
    )!;
    final fill = span(t, 0.56, 0.66);
    final fade = 1 - span(t, 0.64, 0.7);
    if (fade <= 0) return;
    canvas
      ..save()
      ..translate(size.width / 2, size.height / 2)
      ..rotate(turn * (1 - morph));
    Path shape;
    if (morph == 0) {
      final metric = flakePath.computeMetrics().first;
      shape = draw >= 1
          ? flakePath
          : metric.extractPath(0, metric.length * draw);
    } else {
      shape = Path()
        ..addPolygon([
          for (var i = 0; i < flakePts.length; i++)
            Offset.lerp(flakePts[i], squarePts[i], morph)!,
        ], true);
    }
    final halo = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 10
      ..strokeJoin = StrokeJoin.round
      ..color = color.withValues(alpha: 0.12 * fade);
    final glow = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 5
      ..strokeJoin = StrokeJoin.round
      ..color = color.withValues(alpha: 0.28 * fade);
    final core = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.8
      ..strokeJoin = StrokeJoin.round
      ..color = Color.lerp(
        color,
        const Color(0xFFFFFFFF),
        0.35,
      )!.withValues(alpha: fade);
    if (fill > 0) {
      canvas.drawPath(
        shape,
        Paint()..color = OnsetTokens.accent.withValues(alpha: fill * fade),
      );
    }
    canvas
      ..drawPath(shape, halo)
      ..drawPath(shape, glow)
      ..drawPath(shape, core)
      ..restore();
  }

  @override
  bool shouldRepaint(_Flake old) => old.t != t || old.side != side;
}

class _Sparks extends CustomPainter {
  _Sparks({required this.t, required this.center, required this.reach});

  final double t;
  final Offset center;
  final double reach;

  static const _colors = [
    Color(0xFFFFD76A),
    Color(0xFFFFFFFF),
    Color(0xFFFFC94A),
    Color(0xFFFFF3C4),
  ];

  @override
  void paint(Canvas canvas, Size size) {
    final p = FestiveIntro.span(t, 0.6, 0.8);
    final travel = Curves.easeOutExpo.transform(p);
    final alpha = 1 - FestiveIntro.span(t, 0.7, 0.84);
    if (alpha <= 0) return;
    for (var k = 0; k < 18; k++) {
      final v = math.sin(k * 12.9898) * 43758.5453;
      final r = v - v.floorToDouble();
      final a = k / 18 * math.pi * 2 + r * 0.3;
      final d = reach * (0.55 + r * 0.6) * travel;
      final c = center + Offset(math.cos(a), math.sin(a)) * d;
      final s = (3 + 4 * r) * (0.6 + 0.4 * travel);
      canvas
        ..save()
        ..translate(c.dx, c.dy)
        ..rotate(travel * math.pi / 2);
      canvas.drawPath(
        Path()
          ..moveTo(0, -s)
          ..lineTo(s * 0.23, -s * 0.23)
          ..lineTo(s, 0)
          ..lineTo(s * 0.23, s * 0.23)
          ..lineTo(0, s)
          ..lineTo(-s * 0.23, s * 0.23)
          ..lineTo(-s, 0)
          ..lineTo(-s * 0.23, -s * 0.23)
          ..close(),
        Paint()..color = _colors[k % 4].withValues(alpha: alpha),
      );
      canvas.restore();
    }
  }

  @override
  bool shouldRepaint(_Sparks old) => old.t != t;
}

class _Garland extends CustomPainter {
  _Garland({required this.t});

  final double t;

  static const _colors = [
    Color(0xFFFF5A4E),
    Color(0xFFFFC94A),
    Color(0xFF7FD4FF),
    Color(0xFF9BE27A),
    Color(0xFFFF8A3D),
  ];

  @override
  void paint(Canvas canvas, Size size) {
    final n = math.max(9, (size.width / 34).round());
    final out = 1 - FestiveIntro.span(t, 0.62, 0.72);
    final wire = Path()..moveTo(-20, 14);
    final bulbs = <Offset>[];
    for (var i = 0; i < n; i++) {
      final x = -6 + i * (size.width + 12) / (n - 1);
      final y = 22 + math.sin(i / (n - 1) * math.pi) * 30;
      wire.quadraticBezierTo(x - 16, y + 12, x, y);
      bulbs.add(Offset(x, y));
    }
    wire.lineTo(size.width + 20, 14);
    canvas.drawPath(
      wire,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.6
        ..color = const Color(0xFF24322A).withValues(alpha: out),
    );
    for (var i = 0; i < bulbs.length; i++) {
      final b = bulbs[i];
      final c = _colors[i % 5];
      final on =
          0.18 +
          0.82 * FestiveIntro.span(t, 0.05 + i * 0.022, 0.12 + i * 0.022);
      canvas.drawRRect(
        RRect.fromRectAndRadius(
          Rect.fromCenter(center: b.translate(0, 1), width: 5, height: 4),
          const Radius.circular(1),
        ),
        Paint()..color = const Color(0xFF3A4A3C).withValues(alpha: out),
      );
      canvas.drawCircle(
        b.translate(0, 9),
        16,
        Paint()
          ..shader = ui.Gradient.radial(b.translate(0, 9), 16, [
            c.withValues(alpha: 0.45 * on * out),
            c.withValues(alpha: 0),
          ]),
      );
      canvas.drawOval(
        Rect.fromCenter(center: b.translate(0, 9), width: 8.4, height: 12.4),
        Paint()..color = c.withValues(alpha: on * out),
      );
    }
  }

  @override
  bool shouldRepaint(_Garland old) => old.t != t;
}
