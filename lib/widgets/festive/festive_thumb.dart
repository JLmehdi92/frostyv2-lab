import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/scheduler.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_mobx/flutter_mobx.dart';
import 'package:onset/screens/settings/stores/settings_store.dart';
import 'package:onset/widgets/festive/festive.dart';
import 'package:onset/widgets/festive/festive_sprites.dart';
import 'package:onset/widgets/motion/reduce_motion.dart';
import 'package:provider/provider.dart';

class FestiveThumbDecor extends StatelessWidget {
  const FestiveThumbDecor({super.key, required this.id, this.live = false});

  static const minWidth = 160.0;

  final String id;
  final bool live;

  @override
  Widget build(BuildContext context) {
    final settings = context.read<SettingsStore?>();
    if (settings == null || reduceMotionOf(context)) {
      return const SizedBox.shrink();
    }
    return Observer(
      builder: (context) {
        if (!settings.festiveEffects || !Festive.inSeason(Festive.clock())) {
          return const SizedBox.shrink();
        }
        return ValueListenableBuilder<int>(
          valueListenable: Festive.hiddenBy,
          builder: (context, hidden, _) => hidden > 0
              ? const SizedBox.shrink()
              : LayoutBuilder(
                  builder: (context, constraints) =>
                      constraints.maxWidth < minWidth
                      ? const SizedBox.shrink()
                      : ExcludeSemantics(
                          child: _Decor(id: id, live: live),
                        ),
                ),
        );
      },
    );
  }
}

class _Clock extends ChangeNotifier {
  _Clock._();

  static final shared = _Clock._();

  Ticker? _ticker;
  int _users = 0;
  double time = 0;
  double _lastTick = 0;

  void attach() {
    if (_users++ > 0) return;
    _lastTick = 0;
    _ticker = Ticker(_tick)..start();
  }

  void detach() {
    if (--_users > 0) return;
    _ticker?.dispose();
    _ticker = null;
  }

  void _tick(Duration elapsed) {
    final t = elapsed.inMicroseconds / 1e6;
    if (t - _lastTick < 1 / 32) return;
    time += math.min(0.1, t - _lastTick);
    _lastTick = t;
    notifyListeners();
  }
}

class _Decor extends StatefulWidget {
  const _Decor({required this.id, required this.live});

  final String id;
  final bool live;

  @override
  State<_Decor> createState() => _DecorState();
}

class _DecorState extends State<_Decor> {
  static final _kept = <String, Float32List>{};
  static const _step = 3.0;
  static const _max = 11.0;

  Float32List _cap = Float32List(0);
  final _powder = <_Grain>[];
  final _random = math.Random();
  final _capChanged = _Ping();
  final _powderMoved = _Ping();
  double _lastGrow = 0;
  double _lastTime = 0;
  double _width = 0;
  bool _ticking = false;

  @override
  void initState() {
    super.initState();
    _cap = _kept.remove(widget.id) ?? Float32List(0);
  }

  @override
  void didUpdateWidget(_Decor old) {
    super.didUpdateWidget(old);
    if (old.id == widget.id) return;
    _kept[old.id] = _cap;
    _cap = _kept.remove(widget.id) ?? Float32List(0);
    _width = 0;
    _powder.clear();
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final on = TickerMode.of(context);
    if (on == _ticking) return;
    _ticking = on;
    if (on) {
      _lastTime = _Clock.shared.time;
      _Clock.shared
        ..attach()
        ..addListener(_onTick);
    } else {
      _Clock.shared
        ..removeListener(_onTick)
        ..detach();
    }
  }

  @override
  void dispose() {
    if (_ticking) {
      _Clock.shared
        ..removeListener(_onTick)
        ..detach();
    }
    _capChanged.dispose();
    _powderMoved.dispose();
    _kept[widget.id] = _cap;
    while (_kept.length > 80) {
      _kept.remove(_kept.keys.first);
    }
    super.dispose();
  }

  void _fit(double width) {
    _width = width;
    final n = (width / _step).ceil() + 1;
    if (_cap.length == n) return;
    final seed = widget.id.hashCode;
    _cap = Float32List(n);
    for (var i = 0; i < n; i++) {
      _cap[i] =
          4.6 +
          1.4 * math.sin(i * 0.29 + seed) +
          0.8 * math.sin(i * 0.71 + seed * 2);
    }
  }

  void _onTick() {
    final t = _Clock.shared.time;
    final dt = math.min(0.1, t - _lastTime);
    _lastTime = t;
    if (t - _lastGrow > 0.8 && _cap.isNotEmpty) {
      _lastGrow = t;
      final i0 = _random.nextInt(_cap.length);
      for (var i = i0 - 3; i <= i0 + 3; i++) {
        if (i >= 0 && i < _cap.length) {
          _cap[i] = math.min(_max, _cap[i] + 0.35 * (1 - (i - i0).abs() / 4));
        }
      }
      _capChanged.ping();
    }
    if (_powder.isEmpty) return;
    for (final g in _powder) {
      g.vy += 330 * dt;
      g.vx *= 0.97;
      g.x += g.vx * dt;
      g.y += g.vy * dt;
      g.life -= dt;
    }
    _powder.removeWhere((g) => g.life <= 0);
    _powderMoved.ping();
  }

  void _brush(PointerMoveEvent event) {
    final p = event.localPosition, d = event.delta;
    if (p.dy > _max + 30 || _cap.isEmpty || d.dx.abs() <= d.dy.abs()) return;
    final i0 = (p.dx / _step).round();
    for (var i = i0 - 6; i <= i0 + 6; i++) {
      if (i < 0 || i >= _cap.length || _cap[i] < 0.3) continue;
      final take = _cap[i] * 0.7 * (1 - (i - i0).abs() / 7);
      _cap[i] -= take;
      for (var q = 0; q < take * 1.2; q++) {
        _powder.add(
          _Grain(
            x: i * _step + (_random.nextDouble() - 0.5) * 3,
            y: _cap[i] * 0.6 + _random.nextDouble() * 3,
            vx: d.dx * 14 + (_random.nextDouble() - 0.5) * 90,
            vy: -30 - _random.nextDouble() * 50,
            life: 0.6 + _random.nextDouble() * 0.6,
            r: 0.7 + _random.nextDouble() * 1.4,
          ),
        );
      }
    }
    if (_powder.length > 220) _powder.removeRange(0, _powder.length - 220);
    _capChanged.ping();
    _powderMoved.ping();
  }

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        if (constraints.maxWidth != _width) _fit(constraints.maxWidth);
        final seed = widget.id.hashCode;
        return Listener(
          behavior: HitTestBehavior.translucent,
          onPointerMove: _brush,
          child: Stack(
            fit: StackFit.expand,
            children: [
              if (widget.live)
                RepaintBoundary(
                  child: CustomPaint(
                    painter: _GarlandPainter(clock: _Clock.shared, seed: seed),
                  ),
                ),
              RepaintBoundary(
                child: CustomPaint(
                  painter: _CapPainter(
                    repaint: _capChanged,
                    cap: _cap,
                    step: _step,
                    seed: seed,
                    clock: _Clock.shared,
                  ),
                ),
              ),
              CustomPaint(
                painter: _PowderPainter(repaint: _powderMoved, powder: _powder),
              ),
            ],
          ),
        );
      },
    );
  }
}

class _Ping extends ChangeNotifier {
  void ping() => notifyListeners();
}

class _Grain {
  _Grain({
    required this.x,
    required this.y,
    required this.vx,
    required this.vy,
    required this.life,
    required this.r,
  });

  double x, y, vx, vy, life;
  final double r;
}

class _GarlandPainter extends CustomPainter {
  _GarlandPainter({required this.clock, required this.seed})
    : super(repaint: clock);

  final _Clock clock;
  final int seed;

  static const _colors = [
    Color(0xFFFF4D3D),
    Color(0xFFFFB23F),
    Color(0xFF5BD16A),
    Color(0xFF59B8FF),
  ];

  Size _size = Size.zero;
  Path _wire = Path();
  Float32List _bulbs = Float32List(0);

  void _layout(Size size) {
    if (size == _size) return;
    _size = size;
    final width = size.width;
    final n = math.max(3, (width / 64).round());
    final sag = (width / 90).clamp(3.0, 7.0);
    const top = 3.0;
    _wire = Path();
    final bulbs = <double>[];
    for (var i = 0; i < n; i++) {
      final a = 6 + (width - 12) * i / n, b = 6 + (width - 12) * (i + 1) / n;
      _wire
        ..moveTo(a, top)
        ..quadraticBezierTo((a + b) / 2, top + sag * 2, b, top);
      for (var q = 1; q <= 3; q++) {
        final u = q / 4;
        bulbs
          ..add(a + (b - a) * u)
          ..add(top + 2 * u * (1 - u) * sag * 2)
          ..add((u - 0.5) * 0.5);
      }
    }
    _bulbs = Float32List.fromList(bulbs);
  }

  @override
  bool hitTest(Offset position) => false;

  @override
  void paint(Canvas canvas, Size size) {
    _layout(size);
    final t = clock.time;
    final n = _bulbs.length ~/ 3;
    final glowT = Float32List(n * 4), bulbT = Float32List(n * 4);
    final glowR = Float32List(n * 4), bulbR = Float32List(n * 4);
    final shineR = Float32List(n * 4), capR = Float32List(n * 4);
    final glowC = Int32List(n), bulbC = Int32List(n), whiteC = Int32List(n);
    const k = 0.85 / FestiveSprites.bulbScale;
    final ax = FestiveSprites.bulbAnchor.dx, ay = FestiveSprites.bulbAnchor.dy;
    void rect(Float32List out, int i, Rect r) => out
      ..[i * 4] = r.left
      ..[i * 4 + 1] = r.top
      ..[i * 4 + 2] = r.right
      ..[i * 4 + 3] = r.bottom;
    for (var i = 0; i < n; i++) {
      final x = _bulbs[i * 3], y = _bulbs[i * 3 + 1];
      final tilt = _bulbs[i * 3 + 2] + math.sin(t * 1.3 + i) * 0.05;
      final chase = 0.5 + 0.5 * math.sin(t * 2.2 - i * 0.9);
      final flicker = 0.88 + 0.12 * math.sin(t * 13 + i * 2.7 + seed);
      final on = (chase * flicker * 1.15).clamp(0.4, 1.0);
      final c = _colors[(i + seed) % 4];
      const g = 52 / FestiveSprites.cell;
      glowT
        ..[i * 4] = g
        ..[i * 4 + 1] = 0
        ..[i * 4 + 2] = x - FestiveSprites.cell / 2 * g
        ..[i * 4 + 3] = y + 8 - FestiveSprites.cell / 2 * g;
      final cs = math.cos(tilt) * k, sn = math.sin(tilt) * k;
      bulbT
        ..[i * 4] = cs
        ..[i * 4 + 1] = sn
        ..[i * 4 + 2] = x - cs * ax + sn * ay
        ..[i * 4 + 3] = y - sn * ax - cs * ay;
      rect(glowR, i, FestiveSprites.glow);
      rect(bulbR, i, FestiveSprites.bulb);
      rect(shineR, i, FestiveSprites.shine);
      rect(capR, i, FestiveSprites.cap);
      glowC[i] = c.withValues(alpha: 0.5 * on).toARGB32();
      final lit = 0.62 + 0.38 * on;
      bulbC[i] = Color.lerp(const Color(0xFF000000), c, lit)!.toARGB32();
      whiteC[i] = Color.fromRGBO(255, 255, 255, 0.5 + 0.5 * on).toARGB32();
    }
    final atlas = FestiveSprites.atlas;
    canvas
      ..drawRawAtlas(
        atlas,
        glowT,
        glowR,
        glowC,
        BlendMode.modulate,
        null,
        Paint()..blendMode = BlendMode.plus,
      )
      ..drawPath(
        _wire,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.2
          ..color = const Color(0xFF1F2B20),
      )
      ..drawRawAtlas(atlas, bulbT, capR, null, null, null, Paint())
      ..drawRawAtlas(
        atlas,
        bulbT,
        bulbR,
        bulbC,
        BlendMode.modulate,
        null,
        Paint(),
      )
      ..drawRawAtlas(
        atlas,
        bulbT,
        shineR,
        whiteC,
        BlendMode.modulate,
        null,
        Paint(),
      );
  }

  @override
  bool shouldRepaint(_GarlandPainter old) => old.seed != seed;
}

class _CapPainter extends CustomPainter {
  _CapPainter({
    required Listenable repaint,
    required this.cap,
    required this.step,
    required this.seed,
    required this.clock,
  }) : super(repaint: repaint);

  final Float32List cap;
  final double step;
  final int seed;
  final _Clock clock;

  @override
  bool hitTest(Offset position) => false;

  @override
  void paint(Canvas canvas, Size size) {
    if (cap.isEmpty) return;
    final n = cap.length;
    double h(int i) {
      final edge = math.min(1.0, math.min(i / 3, (n - 1 - i) / 3));
      return cap[i] * math.max(0.15, math.sqrt(math.max(0, edge)));
    }

    final path = Path()..moveTo(0, 0);
    for (var i = 0; i < n - 1; i += 2) {
      final x = i * step, next = math.min(n - 1, i + 2);
      path.quadraticBezierTo(
        x,
        h(i),
        (x + next * step) / 2,
        (h(i) + h(next)) / 2,
      );
    }
    path
      ..lineTo(size.width, 0)
      ..close();
    canvas
      ..drawPath(
        path.shift(const Offset(0, 1.6)),
        Paint()..color = const Color(0x26000A1E),
      )
      ..drawPath(
        path.shift(const Offset(0, 0.8)),
        Paint()..color = const Color(0x33000A1E),
      )
      ..drawPath(
        path,
        Paint()
          ..shader = ui.Gradient.linear(
            Offset.zero,
            const Offset(0, 12),
            const [Color(0xFFFFFFFF), Color(0xFFF6F9FD), Color(0xFFDDE7F2)],
            const [0, 0.55, 1],
          ),
      );
    final t = clock.time;
    final glint = Paint();
    for (var k = 0; k < n ~/ 8; k++) {
      final i = ((k * 37 + seed) % n).abs();
      final hv = h(i);
      if (hv < 1.6) continue;
      final tw = math.sin(t * 0.9 + k * 1.7 + seed);
      if (tw < 0.6) continue;
      final s = 1.4 + 2 * (tw - 0.6) / 0.4;
      final c = Offset(i * step, hv * 0.55);
      glint.color = Color.fromRGBO(255, 255, 255, tw);
      canvas.drawPath(
        Path()
          ..moveTo(c.dx, c.dy - s)
          ..lineTo(c.dx + s * 0.22, c.dy)
          ..lineTo(c.dx, c.dy + s)
          ..lineTo(c.dx - s * 0.22, c.dy)
          ..close()
          ..moveTo(c.dx - s, c.dy)
          ..lineTo(c.dx, c.dy + s * 0.22)
          ..lineTo(c.dx + s, c.dy)
          ..lineTo(c.dx, c.dy - s * 0.22)
          ..close(),
        glint,
      );
    }
  }

  @override
  bool shouldRepaint(_CapPainter old) => old.cap != cap || old.seed != seed;
}

class _PowderPainter extends CustomPainter {
  _PowderPainter({required Listenable repaint, required this.powder})
    : super(repaint: repaint);

  final List<_Grain> powder;

  @override
  bool hitTest(Offset position) => false;

  @override
  void paint(Canvas canvas, Size size) {
    final grain = Paint();
    for (final g in powder) {
      grain.color = Color.fromRGBO(255, 255, 255, math.min(1, g.life * 1.5));
      canvas.drawCircle(Offset(g.x, g.y), g.r, grain);
    }
  }

  @override
  bool shouldRepaint(_PowderPainter old) => old.powder != powder;
}
