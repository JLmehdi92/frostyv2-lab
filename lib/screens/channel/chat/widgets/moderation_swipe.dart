import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter/physics.dart';
import 'package:onset/widgets/motion/haptics.dart';
import 'package:onset/widgets/motion/motion.dart';
import 'package:onset/widgets/sheet/sheet_glyph.dart';

const kSwipeDeleteColor = Color(0xFFC62828);
const kSwipeTimeoutColor = Color(0xFFB45309);

const _kSwipePadding = 12.0;
const _kSwipeGlyph = 18.0;
const _kSwipeGap = 6.0;

class ModerationSwipe extends StatefulWidget {
  const ModerationSwipe({
    super.key,
    required this.deleteLabel,
    required this.timeoutLabel,
    required this.onDelete,
    required this.onTimeout,
    required this.onHold,
    required this.child,
  });

  final String deleteLabel;
  final String timeoutLabel;
  final VoidCallback onDelete;
  final VoidCallback onTimeout;
  final ValueChanged<bool> onHold;
  final Widget child;

  static double thresholdOf(double width) =>
      (width * 0.3).clamp(88.0, 120.0).toDouble();

  @override
  State<ModerationSwipe> createState() => _ModerationSwipeState();
}

class _ModerationSwipeState extends State<ModerationSwipe>
    with SingleTickerProviderStateMixin {
  AnimationController? _back;
  HorizontalIntentDragRecognizer? _recognizer;
  var _dx = 0.0;
  var _left = false;
  var _width = 0.0;
  var _held = false;

  bool get _armed =>
      _width > 0 && _dx.abs() >= ModerationSwipe.thresholdOf(_width);

  void _hold(bool hold) {
    if (_held == hold) return;
    _held = hold;
    widget.onHold(hold);
  }

  void _down(DragDownDetails details) => _hold(true);

  void _start(DragStartDetails details) {
    _back?.stop();
    _width = context.size?.width ?? 0;
    _hold(true);
  }

  void _update(DragUpdateDetails details) {
    final wasArmed = _armed;
    setState(() {
      _dx = (_dx + (details.primaryDelta ?? 0)).clamp(-_width, _width);
      if (_dx != 0) _left = _dx < 0;
    });
    if (_armed && !wasArmed) Haptics.light();
  }

  void _end(DragEndDetails details) {
    final armed = _armed && !(_recognizer?.canceled ?? false);
    if (armed) {
      if (_left) {
        widget.onDelete();
      } else {
        widget.onTimeout();
      }
    }
    _hold(false);
    _springBack(details.primaryVelocity ?? 0);
  }

  void _cancel() {
    _hold(false);
    _springBack(0);
  }

  void _springBack(double velocity) {
    if (_dx == 0) return;
    final back = _back ??= AnimationController.unbounded(vsync: this)
      ..addListener(_animateBack)
      ..addStatusListener(_settleBack);
    back.animateWith(
      SpringSimulation(OnsetMotion.springMomentum, _dx, 0, velocity),
    );
  }

  void _animateBack() => setState(() => _dx = _back!.value);

  void _settleBack(AnimationStatus status) {
    if (status.isCompleted) setState(() => _dx = 0);
  }

  @override
  void dispose() {
    if (_held) {
      final release = widget.onHold;
      scheduleMicrotask(() => release(false));
    }
    _back?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final dx = _dx;
    final left = _left;
    final revealed = math.max(0.0, left ? -dx : dx);
    return RawGestureDetector(
      gestures: {
        HorizontalIntentDragRecognizer:
            GestureRecognizerFactoryWithHandlers<
              HorizontalIntentDragRecognizer
            >(
              () => HorizontalIntentDragRecognizer(debugOwner: this),
              (recognizer) => _recognizer = recognizer
                ..onDown = _down
                ..onStart = _start
                ..onUpdate = _update
                ..onEnd = _end
                ..onCancel = _cancel,
            ),
      },
      child: ClipRect(
        child: Stack(
          fit: StackFit.passthrough,
          children: [
            Positioned(
              top: 0,
              bottom: 0,
              left: left ? null : 0,
              right: left ? 0 : null,
              width: revealed,
              child: revealed == 0
                  ? const SizedBox.shrink()
                  : _SwipeBackdrop(
                      key: ValueKey(left),
                      color: left ? kSwipeDeleteColor : kSwipeTimeoutColor,
                      glyph: left ? SheetGlyphKind.trash : SheetGlyphKind.timer,
                      label: left ? widget.deleteLabel : widget.timeoutLabel,
                      atRight: left,
                      armed: _armed,
                    ),
            ),
            Transform.translate(offset: Offset(dx, 0), child: widget.child),
          ],
        ),
      ),
    );
  }
}

class _SwipeBackdrop extends StatelessWidget {
  const _SwipeBackdrop({
    super.key,
    required this.color,
    required this.glyph,
    required this.label,
    required this.atRight,
    required this.armed,
  });

  final Color color;
  final SheetGlyphKind glyph;
  final String label;
  final bool atRight;
  final bool armed;

  @override
  Widget build(BuildContext context) {
    final icon = AnimatedScale(
      scale: armed ? 1.15 : 1,
      duration: OnsetMotion.pressDuration,
      curve: OnsetMotion.standard,
      child: SheetGlyph(glyph, color: Colors.white, size: _kSwipeGlyph),
    );
    final text = Flexible(
      child: Text(
        label,
        maxLines: 1,
        softWrap: false,
        overflow: TextOverflow.ellipsis,
        style: const TextStyle(
          color: Colors.white,
          fontSize: 13,
          fontWeight: FontWeight.w700,
          height: 1.2,
        ),
      ),
    );
    return AnimatedContainer(
      duration: OnsetMotion.pressDuration,
      curve: OnsetMotion.standard,
      color: armed ? color : Color.lerp(color, Colors.black, 0.35),
      child: LayoutBuilder(
        builder: (context, constraints) => ClipRect(
          child: OverflowBox(
            alignment: atRight ? Alignment.centerRight : Alignment.centerLeft,
            minWidth: 0,
            maxWidth: math.max(
              constraints.maxWidth,
              _kSwipePadding * 2 + _kSwipeGlyph + _kSwipeGap,
            ),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: _kSwipePadding),
              child: Row(
                mainAxisAlignment: atRight
                    ? MainAxisAlignment.end
                    : MainAxisAlignment.start,
                spacing: _kSwipeGap,
                children: atRight ? [text, icon] : [icon, text],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class HorizontalIntentDragRecognizer extends HorizontalDragGestureRecognizer {
  HorizontalIntentDragRecognizer({super.debugOwner});

  var _travel = Offset.zero;
  var canceled = false;

  @override
  void addAllowedPointer(PointerDownEvent event) {
    _travel = Offset.zero;
    canceled = false;
    super.addAllowedPointer(event);
  }

  @override
  void handleEvent(PointerEvent event) {
    if (event is PointerMoveEvent) _travel += event.localDelta;
    if (event is PointerCancelEvent) canceled = true;
    super.handleEvent(event);
  }

  @override
  bool hasSufficientGlobalDistanceToAccept(
    PointerDeviceKind pointerDeviceKind,
    double? deviceTouchSlop,
  ) =>
      _travel.dx.abs() > _travel.dy.abs() * 2 &&
      super.hasSufficientGlobalDistanceToAccept(
        pointerDeviceKind,
        deviceTouchSlop,
      );
}
