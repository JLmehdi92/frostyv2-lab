import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:onset/screens/clips/native_clip_backend.dart';

void main() {
  const manager = MethodChannel('onset/clip-player-manager');
  const player = MethodChannel('onset/clip-player/3');
  final messenger =
      TestWidgetsFlutterBinding.ensureInitialized().defaultBinaryMessenger;
  late List<String> calls;
  Completer<void>? gate;

  setUp(() {
    calls = [];
    gate = null;
    messenger
      ..setMockMethodCallHandler(manager, (call) async {
        calls.add('${call.method} ${call.arguments ?? ''}'.trim());
        await gate?.future;
        return call.method == 'create' ? 3 : null;
      })
      ..setMockMethodCallHandler(player, (call) async {
        calls.add('${call.method} ${call.arguments ?? ''}'.trim());
        return null;
      });
  });

  tearDown(() {
    messenger
      ..setMockMethodCallHandler(manager, null)
      ..setMockMethodCallHandler(player, null);
  });

  Future<void> native(String type, Object? value) =>
      messenger.handlePlatformMessage(
        player.name,
        const StandardMethodCodec().encodeMethodCall(
          MethodCall('onEvent', {'type': type, 'value': value}),
        ),
        null,
      );

  test('waits for the player, then sends every command in order', () async {
    gate = Completer();
    final backend = NativeClipBackend();
    unawaited(backend.setLooping(true));
    unawaited(
      backend.open(
        'https://c.net/a.mp4',
        start: const Duration(seconds: 2),
        play: false,
      ),
    );
    await pumpEventQueue();
    expect(calls, ['create']);

    gate!.complete();
    await pumpEventQueue();
    await backend.seek(const Duration(milliseconds: 1500));
    await backend.setRate(0.5);
    await backend.setVolume(0);
    await backend.play();
    await backend.pause();

    expect(calls.skip(1), [
      'setLooping {looping: true}',
      'open {url: https://c.net/a.mp4, startMs: 2000, play: false}',
      'seek {ms: 1500}',
      'setRate {rate: 0.5}',
      'setVolume {volume: 0.0}',
      'play',
      'pause',
    ]);
  });

  test('reports what the player says', () async {
    final backend = NativeClipBackend();
    final heard = <Object>[];
    backend.playing.listen((v) => heard.add('playing $v'));
    backend.buffering.listen((v) => heard.add('buffering $v'));
    backend.position.listen((v) => heard.add('position ${v.inMilliseconds}'));
    backend.duration.listen((v) => heard.add('duration ${v.inMilliseconds}'));
    backend.buffer.listen((v) => heard.add('buffer ${v.inMilliseconds}'));
    backend.completed.listen((v) => heard.add('completed $v'));
    backend.error.listen((v) => heard.add('error $v'));
    backend.pictureInPicture.listen((v) => heard.add('pip $v'));
    await backend.play();

    await native('playing', true);
    await native('buffering', false);
    await native('position', 1200);
    await native('duration', 30000);
    await native('duration', null);
    await native('buffer', 5000);
    await native('completed', true);
    await native('error', 'NSURLErrorDomain -1');
    await native('pip', true);
    await pumpEventQueue();

    expect(heard, [
      'playing true',
      'buffering false',
      'position 1200',
      'duration 30000',
      'buffer 5000',
      'completed true',
      'error NSURLErrorDomain -1',
      'pip true',
    ]);
  });

  test('a player that comes after the clip closed is let go', () async {
    gate = Completer();
    final backend = NativeClipBackend();
    await backend.dispose();
    gate!.complete();
    await pumpEventQueue();

    expect(calls, ['create', 'dispose {id: 3}']);
  });

  test('no player is an error, not a clip that loads for ever', () async {
    messenger.setMockMethodCallHandler(manager, null);
    final backend = NativeClipBackend();

    expect(await backend.error.first, contains('MissingPluginException'));
  });

  testWidgets('shows the video and crops it only when asked', (tester) async {
    debugDefaultTargetPlatformOverride = TargetPlatform.iOS;
    final views = <Object?>[];
    messenger.setMockMethodCallHandler(SystemChannels.platform_views, (
      call,
    ) async {
      if (call.method == 'create') views.add(call.arguments);
      return null;
    });
    final backend = NativeClipBackend();
    Widget video({required bool fill}) => Directionality(
      textDirection: TextDirection.ltr,
      child: backend.buildVideo(fill: fill),
    );

    await tester.pumpWidget(video(fill: false));
    await tester.pump();
    expect(
      tester.widget<UiKitView>(find.byType(UiKitView)).viewType,
      'onset/clip-view',
    );
    expect(tester.widget<UiKitView>(find.byType(UiKitView)).creationParams, {
      'id': 3,
    });
    expect(calls, isNot(contains(startsWith('setFill'))));

    await tester.pumpWidget(video(fill: true));
    await tester.pumpWidget(video(fill: true));
    await tester.pump();
    expect(calls.where((c) => c.startsWith('setFill')), [
      'setFill {fill: true}',
    ]);
    messenger.setMockMethodCallHandler(SystemChannels.platform_views, null);
    debugDefaultTargetPlatformOverride = null;
  });
}
