import 'dart:async';
import 'dart:math' as math;
import 'dart:typed_data';

import 'package:flutter/widgets.dart';
import 'package:flutter_mobx/flutter_mobx.dart';
import 'package:onset/screens/settings/stores/settings_store.dart';
import 'package:onset/widgets/festive/festive.dart';
import 'package:onset/widgets/festive/festive_sprites.dart';
import 'package:onset/widgets/motion/reduce_motion.dart';
import 'package:provider/provider.dart';

class FestiveSnow extends StatelessWidget {
  const FestiveSnow({super.key});

  @override
  Widget build(BuildContext context) {
    final settings = context.read<SettingsStore?>();
    final typing = MediaQuery.viewInsetsOf(context).bottom > 0;
    if (settings == null || typing || reduceMotionOf(context)) {
      return const SizedBox.shrink();
    }
    return Observer(
      builder: (context) {
        if (!settings.festiveEffects || !Festive.inSeason(Festive.clock())) {
          return const SizedBox.shrink();
        }
        return ValueListenableBuilder<int>(
          valueListenable: Festive.coveredBy,
          builder: (context, hidden, _) => hidden > 0
              ? const SizedBox.shrink()
              : const IgnorePointer(
                  child: ExcludeSemantics(
                    child: RepaintBoundary(child: SnowField()),
                  ),
                ),
        );
      },
    );
  }
}

class SnowField extends StatefulWidget {
  const SnowField({super.key});

  static const frame = Duration(microseconds: 1000000 ~/ 30);

  @override
  State<SnowField> createState() => _SnowFieldState();
}

class _SnowFieldState extends State<SnowField> {
  final _snow = _Snow();
  final _watch = Stopwatch();
  Timer? _timer;
  late final AppLifecycleListener _lifecycle;
  double _last = 0;

  @override
  void initState() {
    super.initState();
    _lifecycle = AppLifecycleListener(
      onResume: _start,
      onInactive: _stop,
      onHide: _stop,
    );
    _start();
  }

  void _start() {
    _timer?.cancel();
    _watch.start();
    _last = _watch.elapsedMicroseconds / 1e6;
    _timer = Timer.periodic(SnowField.frame, (_) {
      final t = _watch.elapsedMicroseconds / 1e6;
      _snow.step(t, math.min(0.1, t - _last));
      _last = t;
    });
  }

  void _stop() {
    _timer?.cancel();
    _timer = null;
    _watch.stop();
  }

  @override
  void dispose() {
    _stop();
    _lifecycle.dispose();
    _snow.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) =>
      CustomPaint(painter: _SnowPainter(_snow), size: Size.infinite);
}

class _Snow extends ChangeNotifier {
  static const _far = 34;
  static const _mid = 26;
  static const _near = 7;

  final _random = math.Random(7);
  Size _size = Size.zero;

  Float32List _x = Float32List(0);
  Float32List _y = Float32List(0);
  Float32List _speed = Float32List(0);
  Float32List _scale = Float32List(0);
  Float32List _phase = Float32List(0);
  Float32List _rotation = Float32List(0);
  Float32List _spin = Float32List(0);
  Int32List _colors = Int32List(0);
  Float32List _transforms = Float32List(0);
  Float32List _rects = Float32List(0);
  int _count = 0;

  void resize(Size size) {
    if (size == _size || size.isEmpty) return;
    _size = size;
    final area = (size.width * size.height / (390 * 758)).clamp(0.6, 2.4);
    final far = (_far * area).round(), mid = (_mid * area).round();
    final near = (_near * area).round();
    _count = far + mid + near;
    _x = Float32List(_count);
    _y = Float32List(_count);
    _speed = Float32List(_count);
    _scale = Float32List(_count);
    _phase = Float32List(_count);
    _rotation = Float32List(_count);
    _spin = Float32List(_count);
    _colors = Int32List(_count);
    _transforms = Float32List(_count * 4);
    _rects = Float32List(_count * 4);
    for (var i = 0; i < _count; i++) {
      final layer = i < far ? 0 : (i < far + mid ? 1 : 2);
      final r = _random.nextDouble();
      _x[i] = _random.nextDouble() * size.width;
      _y[i] = _random.nextDouble() * size.height;
      _phase[i] = _random.nextDouble() * math.pi * 2;
      _rotation[i] = _random.nextDouble() * math.pi * 2;
      _spin[i] = layer == 2 ? (_random.nextDouble() - 0.5) * 1.4 : 0;
      final (speed, radius, alpha) = switch (layer) {
        0 => (9 + 12 * r, 0.6 + 0.8 * r, 0.3 + 0.25 * r),
        1 => (20 + 22 * r, 1.3 + 1.4 * r, 0.55 + 0.3 * r),
        _ => (34 + 24 * r, 4 + 3.5 * r, 0.75 + 0.2 * r),
      };
      _speed[i] = speed;
      _scale[i] = layer == 2
          ? radius * 2 / FestiveSprites.cell
          : radius * 3.4 / FestiveSprites.cell;
      _colors[i] = Color.fromRGBO(255, 255, 255, alpha).toARGB32();
      final sprite = layer == 2 ? FestiveSprites.crystal : FestiveSprites.dot;
      _rects
        ..[i * 4] = sprite.left
        ..[i * 4 + 1] = sprite.top
        ..[i * 4 + 2] = sprite.right
        ..[i * 4 + 3] = sprite.bottom;
    }
  }

  double wind(double t) =>
      math.sin(t * 0.21) * 10 + math.max(0, math.sin(t * 0.55 - 1)) * 22;

  void step(double t, double dt) {
    final w = wind(t), width = _size.width, height = _size.height;
    for (var i = 0; i < _count; i++) {
      final depth = _speed[i] / 58;
      _y[i] += _speed[i] * dt;
      _x[i] += (w * depth + math.sin(t * 0.9 + _phase[i]) * 10 * depth) * dt;
      _rotation[i] += _spin[i] * dt;
      if (_y[i] > height + 12) {
        _y[i] = -12;
        _x[i] = _random.nextDouble() * width;
      }
      if (_x[i] > width + 12) _x[i] -= width + 24;
      if (_x[i] < -12) _x[i] += width + 24;
    }
    notifyListeners();
  }

  void paint(Canvas canvas, Size size) {
    resize(size);
    if (_count == 0) return;
    const half = FestiveSprites.cell / 2;
    for (var i = 0; i < _count; i++) {
      final s = _scale[i], a = _rotation[i];
      final scos = math.cos(a) * s, ssin = math.sin(a) * s;
      _transforms
        ..[i * 4] = scos
        ..[i * 4 + 1] = ssin
        ..[i * 4 + 2] = _x[i] - scos * half + ssin * half
        ..[i * 4 + 3] = _y[i] - ssin * half - scos * half;
    }
    canvas.drawRawAtlas(
      FestiveSprites.atlas,
      _transforms,
      _rects,
      _colors,
      BlendMode.modulate,
      null,
      Paint()..filterQuality = FilterQuality.low,
    );
  }
}

class _SnowPainter extends CustomPainter {
  _SnowPainter(this.snow) : super(repaint: snow);

  final _Snow snow;

  @override
  void paint(Canvas canvas, Size size) => snow.paint(canvas, size);

  @override
  bool shouldRepaint(_SnowPainter old) => old.snow != snow;
}
