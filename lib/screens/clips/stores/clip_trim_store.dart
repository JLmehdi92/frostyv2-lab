import 'dart:async';
import 'dart:math' as math;

import 'package:mobx/mobx.dart';
import 'package:onset/apis/twitch_account_gql_service.dart';
import 'package:onset/models/clip.dart';
import 'package:onset/models/profile_edit.dart';
import 'package:onset/screens/clips/clip_media_backend.dart';

part 'clip_trim_store.g.dart';

enum ClipTrimStatus { loading, unavailable, ready, publishing, published }

class ClipTrimStore = ClipTrimStoreBase with _$ClipTrimStore;

abstract class ClipTrimStoreBase with Store {
  ClipTrimStoreBase({
    required this.backend,
    required this.loadSource,
    required this.publishCut,
  });

  final ClipMediaBackend backend;
  final Future<ClipSource> Function() loadSource;
  final Future<AccountEditResult<String>> Function(
    String title,
    double offset,
    double duration,
  )
  publishCut;

  static const _minLength = TwitchAccountGqlService.minClipSeconds;
  static const _maxLength = TwitchAccountGqlService.maxClipSeconds;

  final _subscriptions = <StreamSubscription<Object>>[];
  var _disposed = false;
  var _looping = false;

  @readonly
  ClipTrimStatus _status = ClipTrimStatus.loading;

  @readonly
  double _start = 0;

  @readonly
  double _end = 0;

  @readonly
  double _recordingLength = 0;

  @readonly
  double _position = 0;

  @readonly
  bool _playing = false;

  @readonly
  AccountEditOutcome? _refusal;

  @observable
  String title = '';

  @computed
  double get length => _end - _start;

  @computed
  bool get canPublish =>
      _status == ClipTrimStatus.ready && title.trim().isNotEmpty;

  @action
  Future<void> load() async {
    final ClipSource source;
    try {
      source = await loadSource();
    } catch (_) {
      if (!_disposed) {
        runInAction(() => _status = ClipTrimStatus.unavailable);
      }
      return;
    }
    if (_disposed) return;
    runInAction(() {
      title = source.title;
      _start = source.start;
      _end = source.start + source.length.clamp(_minLength, _maxLength);
      _recordingLength = _end;
      _position = _start;
      _status = ClipTrimStatus.ready;
    });
    _subscriptions
      ..add(backend.duration.listen(_onDuration))
      ..add(backend.position.listen(_onPosition))
      ..add(backend.playing.listen((on) => runInAction(() => _playing = on)));
    await backend.open(source.url, start: _seconds(_start));
  }

  @action
  void _onDuration(Duration duration) {
    final seconds = duration.inMilliseconds / 1000;
    if (seconds > 0) _recordingLength = math.max(seconds, _end);
  }

  @action
  void _onPosition(Duration position) {
    _position = position.inMilliseconds / 1000;
    if (_position < _end) {
      _looping = false;
    } else if (_playing && !_looping) {
      _looping = true;
      unawaited(backend.seek(_seconds(_start)));
    }
  }

  @action
  void setStart(double seconds) {
    _start = seconds.clamp(math.max(0, _end - _maxLength), _end - _minLength);
    _showFrame(_start);
  }

  @action
  void setEnd(double seconds) {
    _end = seconds.clamp(
      _start + _minLength,
      math.min(_recordingLength, _start + _maxLength),
    );
    _showFrame(_end);
  }

  @action
  void shift(double seconds) {
    final length = this.length;
    _start = (_start + seconds).clamp(0, _recordingLength - length);
    _end = _start + length;
    unawaited(backend.seek(_seconds(_start)));
  }

  void _showFrame(double seconds) {
    if (_playing) unawaited(backend.pause());
    unawaited(backend.seek(_seconds(seconds)));
  }

  Future<void> togglePlay() => _playing ? backend.pause() : backend.play();

  @action
  Future<void> publish() async {
    if (!canPublish) return;
    _status = ClipTrimStatus.publishing;
    _refusal = null;
    AccountEditResult<String> result;
    try {
      result = await publishCut(title.trim(), _start, length);
    } catch (_) {
      result = const AccountEditResult.failed();
    }
    runInAction(() {
      if (result.succeeded) {
        _status = ClipTrimStatus.published;
      } else {
        _refusal = result.outcome;
        _status = ClipTrimStatus.ready;
      }
    });
  }

  Future<void> dispose() async {
    _disposed = true;
    for (final subscription in _subscriptions) {
      unawaited(subscription.cancel());
    }
    await backend.dispose();
  }

  static Duration _seconds(double seconds) =>
      Duration(milliseconds: (seconds * 1000).round());
}
