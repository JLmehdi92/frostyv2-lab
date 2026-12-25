import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:media_kit/media_kit.dart';
import 'package:media_kit_video/media_kit_video.dart';
import 'package:onset/l10n/l10n.dart';
import 'package:onset/theme.dart';
import 'package:onset/widgets/launch/onset_mark.dart';
import 'package:onset/widgets/motion/motion.dart';

class FestiveFilm {
  FestiveFilm(this.asset) {
    _video = VideoController(_player);
    unawaited(_player.open(Media('asset:///$asset'), play: false));
  }

  static FestiveFilm Function(String asset) create = FestiveFilm.new;

  final String asset;
  final _player = Player(
    configuration: const PlayerConfiguration(bufferSize: 8 * 1024 * 1024),
  );
  late final VideoController _video;

  Future<Duration> start() async {
    await _video.waitUntilFirstFrameRendered;
    final moving = _player.stream.position.firstWhere(
      (position) => position > Duration.zero,
      orElse: () => Duration.zero,
    );
    await _player.play();
    return moving;
  }

  Widget get view => Video(
    controller: _video,
    controls: NoVideoControls,
    fit: BoxFit.cover,
    wakelock: false,
  );

  void dispose() => unawaited(_player.dispose());
}

abstract final class FestiveIntro {
  static const patience = Duration(milliseconds: 1200);
  static const reveal = Duration(milliseconds: 2260);
  static const duration = Duration(milliseconds: 2550);

  static FestiveFilm? _prepared;

  static void prepare(Size size) {
    final asset =
        'assets/festive/globe_${size.aspectRatio >= 1 ? 'tablet' : 'phone'}.mp4';
    if (_prepared?.asset == asset) return;
    discard();
    _prepared = FestiveFilm.create(asset);
  }

  static FestiveFilm take(Size size) {
    prepare(size);
    final film = _prepared!;
    _prepared = null;
    return film;
  }

  static void discard() {
    _prepared?.dispose();
    _prepared = null;
  }
}

class FestiveIntroFrame extends StatelessWidget {
  const FestiveIntroFrame({
    super.key,
    required this.t,
    required this.film,
    required this.splash,
    required this.slot,
    required this.slotIsReal,
    required this.slotRadius,
    required this.tileKey,
  });

  final double t;
  final FestiveFilm film;
  final Rect? splash;
  final Rect slot;
  final bool slotIsReal;
  final double? slotRadius;
  final Key tileKey;

  double get _at => t * FestiveIntro.duration.inMilliseconds / 1000;

  double _span(double from, double to, [Curve curve = Curves.linear]) =>
      curve.transform(((_at - from) / (to - from)).clamp(0.0, 1.0).toDouble());

  @override
  Widget build(BuildContext context) {
    final size = MediaQuery.sizeOf(context);
    final wide = size.aspectRatio >= 1;
    final drawn = wide ? const Size(1280, 800) : const Size(412, 915);
    final scale = math.max(
      size.width / drawn.width,
      size.height / drawn.height,
    );
    final centre = size.center(Offset.zero);
    Rect filmTile(double side) =>
        Rect.fromCenter(center: centre, width: side, height: side);

    final flight = _span(2.08, 2.42, OnsetMotion.standard);
    final leaving = _at > 1.9;
    final tile = leaving
        ? Rect.lerp(filmTile(97.2 * scale), slot, flight)!
        : Rect.lerp(
            splash ?? filmTile(OnsetMark.designSize),
            filmTile(OnsetMark.designSize * scale),
            _span(0, 0.08),
          )!;
    final tileOpacity = leaving
        ? _span(1.96, 2) * (slotIsReal ? 1 : 1 - _span(2.42, 2.54))
        : 1 - _span(0.1, 0.16);
    final landedRadius = slotRadius == null
        ? OnsetMark.designRadius
        : slotRadius! * OnsetMark.designSize / slot.width;
    final ground = 1 - _span(2.26, 2.46, Curves.ease);
    final greeting = _span(1, 1.1) * (1 - _span(1.74, 1.88));

    final frame = Stack(
      fit: StackFit.expand,
      children: [
        if (ground > 0)
          Opacity(
            opacity: ground,
            child: ColoredBox(
              color: OnsetTokens.backgroundDark,
              child: t > 0 ? film.view : null,
            ),
          ),
        if (greeting > 0)
          Positioned(
            left: 0,
            right: 0,
            top: centre.dy + (wide ? 0.365 : 0.235) * drawn.height * scale,
            child: Opacity(
              opacity: greeting,
              child: Text(
                context.l10n.festiveGreeting,
                textAlign: TextAlign.center,
                textScaler: TextScaler.noScaling,
                style: TextStyle(
                  fontFamily: OnsetTokens.bodyFamily,
                  fontSize: (wide ? 30 : 25) * scale,
                  fontWeight: FontWeight.w600,
                  letterSpacing: 0.4,
                  color: Colors.white,
                  decoration: TextDecoration.none,
                ),
              ),
            ),
          ),
        if (tileOpacity > 0)
          Positioned.fromRect(
            rect: tile,
            child: FittedBox(
              key: tileKey,
              child: Opacity(
                opacity: tileOpacity,
                child: OnsetMarkTile(
                  radius:
                      OnsetMark.designRadius +
                      (landedRadius - OnsetMark.designRadius) * flight,
                  drawnSize: tile.width,
                ),
              ),
            ),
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
