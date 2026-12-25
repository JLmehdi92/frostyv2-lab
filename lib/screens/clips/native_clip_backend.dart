import 'dart:async';
import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:onset/screens/clips/clip_media_backend.dart';
import 'package:onset/widgets/ui_kit_video.dart';

ClipMediaBackend createClipBackend() =>
    Platform.isIOS ? NativeClipBackend() : MediaKitClipBackend();

class NativeClipBackend implements PipClipBackend {
  NativeClipBackend() {
    _ready = _create();
  }

  static const _manager = MethodChannel('onset/clip-player-manager');

  final _id = ValueNotifier<int?>(null);
  late final Future<MethodChannel?> _ready;
  var _disposed = false;
  var _fill = false;

  final _playing = StreamController<bool>.broadcast();
  final _position = StreamController<Duration>.broadcast();
  final _duration = StreamController<Duration>.broadcast();
  final _buffer = StreamController<Duration>.broadcast();
  final _buffering = StreamController<bool>.broadcast();
  final _completed = StreamController<bool>.broadcast();
  final _error = StreamController<String>.broadcast();
  final _pip = StreamController<bool>.broadcast();

  Future<MethodChannel?> _create() async {
    try {
      final id = await _manager.invokeMethod<int>('create');
      if (id == null) throw StateError('no clip player');
      if (_disposed) {
        await _manager.invokeMethod<void>('dispose', {'id': id});
        return null;
      }
      final channel = MethodChannel('onset/clip-player/$id')
        ..setMethodCallHandler(_onCall);
      _id.value = id;
      return channel;
    } catch (e) {
      if (!_disposed) _error.add('create ${e.runtimeType}');
      return null;
    }
  }

  Future<void> _onCall(MethodCall call) async {
    if (_disposed) return;
    switch (call.arguments) {
      case {'type': 'playing', 'value': final bool value}:
        _playing.add(value);
      case {'type': 'buffering', 'value': final bool value}:
        _buffering.add(value);
      case {'type': 'completed', 'value': final bool value}:
        _completed.add(value);
      case {'type': 'pip', 'value': final bool value}:
        _pip.add(value);
      case {'type': 'position', 'value': final int value}:
        _position.add(Duration(milliseconds: value));
      case {'type': 'duration', 'value': final int value}:
        _duration.add(Duration(milliseconds: value));
      case {'type': 'buffer', 'value': final int value}:
        _buffer.add(Duration(milliseconds: value));
      case {'type': 'error', 'value': final String value}:
        _error.add(value);
    }
  }

  Future<void> _ask(String method, [Map<String, Object?>? arguments]) async {
    final channel = await _ready;
    if (channel == null || _disposed) return;
    try {
      await channel.invokeMethod<void>(method, arguments);
    } catch (e) {
      debugPrint('Clip player $method: ${e.runtimeType}');
      if (method == 'open' && !_disposed) _error.add('open ${e.runtimeType}');
    }
  }

  @override
  Stream<bool> get playing => _playing.stream;

  @override
  Stream<Duration> get position => _position.stream;

  @override
  Stream<Duration> get duration => _duration.stream;

  @override
  Stream<Duration> get buffer => _buffer.stream;

  @override
  Stream<bool> get buffering => _buffering.stream;

  @override
  Stream<bool> get completed => _completed.stream;

  @override
  Stream<String> get error => _error.stream;

  @override
  Stream<bool> get pictureInPicture => _pip.stream;

  @override
  Future<void> open(
    String url, {
    Duration start = Duration.zero,
    bool play = true,
  }) =>
      _ask('open', {'url': url, 'startMs': start.inMilliseconds, 'play': play});

  @override
  Future<void> play() => _ask('play');

  @override
  Future<void> pause() => _ask('pause');

  @override
  Future<void> seek(Duration position) =>
      _ask('seek', {'ms': position.inMilliseconds});

  @override
  Future<void> setRate(double rate) => _ask('setRate', {'rate': rate});

  @override
  Future<void> setVolume(double volume) =>
      _ask('setVolume', {'volume': volume});

  @override
  Future<void> setLooping(bool looping) =>
      _ask('setLooping', {'looping': looping});

  @override
  Widget buildVideo({required bool fill}) {
    if (fill != _fill) {
      _fill = fill;
      unawaited(_ask('setFill', {'fill': fill}));
    }
    return ValueListenableBuilder(
      valueListenable: _id,
      builder: (_, id, _) => id == null
          ? const SizedBox.expand()
          : UiKitVideo(viewType: 'onset/clip-view', id: id),
    );
  }

  @override
  Future<void> dispose() async {
    if (_disposed) return;
    _disposed = true;
    final id = _id.value;
    if (id == null) return;
    MethodChannel('onset/clip-player/$id').setMethodCallHandler(null);
    try {
      await _manager.invokeMethod<void>('dispose', {'id': id});
    } catch (e) {
      debugPrint('Clip player dispose: ${e.runtimeType}');
    }
  }
}
