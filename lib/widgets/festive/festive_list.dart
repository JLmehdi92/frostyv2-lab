import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:onset/utils/context_extensions.dart';
import 'package:onset/widgets/announce.dart';
import 'package:onset/widgets/festive/festive.dart';
import 'package:onset/widgets/festive/festive_art.dart';
import 'package:onset/widgets/festive/festive_world.dart';

double _tailOf(BuildContext context) =>
    isLargeScreenSize(MediaQuery.sizeOf(context)) ? 250 : 292;

class FestiveTail extends StatelessWidget {
  const FestiveTail({super.key});

  @override
  Widget build(BuildContext context) => SliverToBoxAdapter(
    child: SizedBox(
      height:
          FestiveScope.of(context) &&
              Theme.of(context).brightness == Brightness.dark
          ? _tailOf(context)
          : 0,
    ),
  );
}

class FestiveScroll extends StatelessWidget {
  const FestiveScroll({super.key, required this.town, required this.child});

  final bool town;
  final Widget child;

  void _follow(BuildContext context, ScrollMetrics metrics, double by) {
    if (metrics.axis != Axis.vertical || !metrics.hasContentDimensions) return;
    final world = FestiveWorld.shared
      ..scrolled(math.max(0, metrics.pixels), by: by);
    if (!town) return;
    final tail = _tailOf(context) * 1.1;
    world.light(((tail - metrics.extentAfter) / tail).clamp(0.0, 1.0));
  }

  @override
  Widget build(BuildContext context) =>
      NotificationListener<ScrollMetricsNotification>(
        onNotification: (n) {
          _follow(context, n.metrics, 0);
          return false;
        },
        child: NotificationListener<ScrollUpdateNotification>(
          onNotification: (n) {
            _follow(context, n.metrics, n.scrollDelta ?? 0);
            return false;
          },
          child: child,
        ),
      );
}

class FestiveRefresh extends StatefulWidget {
  const FestiveRefresh({
    super.key,
    required this.edgeOffset,
    required this.onRefresh,
    required this.child,
  });

  final double edgeOffset;
  final RefreshCallback onRefresh;
  final Widget child;

  @override
  State<FestiveRefresh> createState() => _FestiveRefreshState();
}

class _FestiveRefreshState extends State<FestiveRefresh>
    with TickerProviderStateMixin {
  static const _open = 104.0;
  static const _shaken = Duration(milliseconds: 900);

  late final _pull = AnimationController.unbounded(vsync: this);
  late final _shake = AnimationController(vsync: this, duration: _shaken);
  bool _pulling = false;

  @override
  void dispose() {
    _pull.dispose();
    _shake.dispose();
    super.dispose();
  }

  void _settle(double to) => _pull.animateTo(
    to,
    duration: const Duration(milliseconds: 320),
    curve: Curves.easeOutCubic,
  );

  bool _onScroll(ScrollNotification n) {
    if (!_pulling || n.depth != 0 || n.metrics.axis != Axis.vertical) {
      return false;
    }
    final double by;
    switch (n) {
      case OverscrollNotification(:final overscroll, :final dragDetails?)
          when overscroll < 0:
        by = dragDetails.primaryDelta ?? -overscroll;
      case ScrollUpdateNotification(:final scrollDelta?, dragDetails: _?)
          when n.metrics.pixels < 0 || (_pull.value > 0 && scrollDelta > 0):
        by = -scrollDelta;
      default:
        return false;
    }
    _pull.value = (_pull.value + by * 0.5).clamp(0.0, 126.0);
    return false;
  }

  void _onStatus(RefreshIndicatorStatus? status) {
    switch (status) {
      case RefreshIndicatorStatus.drag:
        _pulling = true;
      case RefreshIndicatorStatus.snap:
        _pulling = false;
        _settle(_open);
      case RefreshIndicatorStatus.canceled:
        _pulling = false;
        _settle(0);
      default:
    }
  }

  Future<void> _refresh() async {
    announce(
      context,
      MaterialLocalizations.of(context).refreshIndicatorSemanticLabel,
    );
    _shake.repeat();
    try {
      await Future.wait([widget.onRefresh(), Future<void>.delayed(_shaken)]);
    } finally {
      if (mounted) {
        _shake.stop();
        _settle(0);
        FestiveWorld.shared.celebrate();
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Stack(
      children: [
        RefreshIndicator.noSpinner(
          onRefresh: _refresh,
          onStatusChange: _onStatus,
          child: NotificationListener<ScrollNotification>(
            onNotification: _onScroll,
            child: AnimatedBuilder(
              animation: _pull,
              builder: (context, child) => Transform.translate(
                offset: Offset(0, _pull.value),
                child: child,
              ),
              child: widget.child,
            ),
          ),
        ),
        Positioned(
          top: widget.edgeOffset,
          left: 0,
          right: 0,
          height: 126,
          child: IgnorePointer(
            child: RepaintBoundary(
              child: CustomPaint(
                painter: _GlobePainter(pull: _pull, shake: _shake),
              ),
            ),
          ),
        ),
      ],
    );
  }
}

class _GlobePainter extends CustomPainter {
  _GlobePainter({required this.pull, required this.shake})
    : super(repaint: Listenable.merge([pull, shake, FestiveArt.loaded]));

  final Animation<double> pull;
  final AnimationController shake;

  static final _bits = () {
    final random = math.Random(3);
    return [
      for (var i = 0; i < 70; i++)
        (
          random.nextDouble() * math.pi * 2,
          math.sqrt(random.nextDouble()) * 37,
          random.nextDouble(),
          0.5 + random.nextDouble(),
        ),
    ];
  }();

  @override
  void paint(Canvas canvas, Size size) {
    final art = FestiveArt.loaded.value;
    final p = pull.value;
    if (art == null || p < 1) return;
    final k = (p / 100).clamp(0.0, 1.0);
    final shaking = shake.isAnimating;
    final t = shaking
        ? (shake.lastElapsedDuration?.inMicroseconds ?? 0) / 1e6
        : p / 60;
    final scale = 0.35 + 0.51 * festiveEase(k);
    canvas
      ..save()
      ..translate(size.width / 2, p / 2)
      ..rotate(shaking ? math.sin(t * 34) * 0.16 * math.exp(-t * 1.1) : 0)
      ..scale(scale)
      ..translate(-60, -70);
    const box = Rect.fromLTWH(0, 0, 120, 139.2);
    final paint = Paint()
      ..color = Color.fromRGBO(0, 0, 0, festiveEase(k * 1.5))
      ..filterQuality = FilterQuality.medium;
    void layer(ui.Image image) => canvas.drawImageRect(
      image,
      Rect.fromLTWH(0, 0, image.width.toDouble(), image.height.toDouble()),
      box,
      paint,
    );
    layer(art.globeBack);
    final flake = Paint()..color = Color.fromRGBO(240, 246, 255, 0.85 * k);
    final storm = shaking ? 1.0 : 0.15 + k * 0.35;
    for (final (a, r, y0, s) in _bits) {
      final angle = a + t * (shaking ? 9 : 1.2) * s;
      final fall = (y0 + t * 0.12 * s * (1 + 2 * storm)) % 1;
      final x = 60 + math.cos(angle) * r;
      final y =
          26 + ((fall + 0.22 * math.sin(angle * 1.3) * storm + 1) % 1) * 54;
      if ((Offset(x, y) - const Offset(60, 60)).distance > 44) continue;
      canvas.drawCircle(Offset(x, y), 0.6 + s * 0.8, flake);
    }
    layer(art.globeFront);
    canvas.restore();
  }

  @override
  bool shouldRepaint(_GlobePainter old) => false;
}
