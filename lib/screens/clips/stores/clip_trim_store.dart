import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/widgets.dart' show StringCharacters;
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
    List<ClipSegment> segments,
    double speed,
  )
  publishCut;

  static const _minLength = TwitchAccountGqlService.minClipSeconds;
  static const _maxLength = TwitchAccountGqlService.maxClipSeconds;
  static const _margin = 1.0;
  static const speeds = [1.0, 0.75, 0.5, 0.25];

  final _subscriptions = <StreamSubscription<Object>>[];
  var _disposed = false;
  var _looping = false;
  var _skipping = false;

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

  @readonly
  String? _refusalReason;

  @readonly
  double _speed = 1;

  @readonly
  double? _cutStart;

  @readonly
  double? _cutEnd;

  @observable
  String title = '';

  @computed
  double get length => _end - _start;

  @computed
  bool get hasCut => _cutStart != null && _cutEnd != null;

  @computed
  double get kept => hasCut ? length - (_cutEnd! - _cutStart!) : length;

  @computed
  double get publishedLength => kept / _speed;

  @computed
  bool get canCut => hasCut || length >= _minLength + _margin;

  @computed
  List<ClipSegment> get segments => hasCut
      ? [
          (offset: _ms(_start), duration: _ms(_cutStart! - _start)),
          (offset: _ms(_cutEnd!), duration: _ms(_end - _cutEnd!)),
        ]
      : [(offset: _ms(_start), duration: _ms(length))];

  @computed
  bool get canPublish {
    final text = title.trim();
    return _status == ClipTrimStatus.ready &&
        text.isNotEmpty &&
        text.length <= TwitchAccountGqlService.maxClipTitleLength;
  }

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
      title = _fit(source.title.trim());
      _start = source.start;
      _end = source.start + _clamp(source.length, _minLength, _maxLength);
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
    if (hasCut && _position >= _cutStart! && _position < _cutEnd!) {
      if (_playing && !_skipping) {
        _skipping = true;
        unawaited(backend.seek(_seconds(_cutEnd!)));
      }
      return;
    }
    _skipping = false;
    if (_position < _end) {
      _looping = false;
    } else if (_playing && !_looping) {
      _looping = true;
      unawaited(backend.seek(_seconds(_start)));
    }
  }

  @action
  void setStart(double seconds) {
    _start = _clamp(seconds, math.max(0, _end - _maxLength), _end - _minLength);
    _keepCut();
    _showFrame(_start);
  }

  @action
  void setEnd(double seconds) {
    _end = _clamp(
      seconds,
      _start + _minLength,
      math.min(_recordingLength, _start + _maxLength),
    );
    _keepCut();
    _showFrame(_end);
  }

  @action
  void shift(double seconds) {
    final length = this.length;
    final from = _start;
    _start = _clamp(_start + seconds, 0, _recordingLength - length);
    _end = _start + length;
    if (hasCut) {
      _cutStart = _cutStart! + _start - from;
      _cutEnd = _cutEnd! + _start - from;
    }
    unawaited(backend.seek(_seconds(_start)));
  }

  @action
  void setSpeed(double speed) {
    _speed = speed;
    unawaited(backend.setRate(speed));
  }

  @action
  void toggleCut() {
    if (hasCut) {
      _cutStart = _cutEnd = null;
      return;
    }
    final cut = math.min(length * 0.2, length - _minLength);
    if (cut < _margin) return;
    _cutStart = _start + (length - cut) / 2;
    _cutEnd = _cutStart! + cut;
  }

  @action
  void setCutStart(double seconds) {
    if (!hasCut) return;
    _cutStart = _clamp(
      seconds,
      math.max(_start + _margin, _cutEnd! - (length - _minLength)),
      _cutEnd! - _margin,
    );
    _showFrame(_cutStart!);
  }

  @action
  void setCutEnd(double seconds) {
    if (!hasCut) return;
    _cutEnd = _clamp(
      seconds,
      _cutStart! + _margin,
      math.min(_end - _margin, _cutStart! + (length - _minLength)),
    );
    _showFrame(_cutEnd!);
  }

  void _keepCut() {
    if (!hasCut) return;
    if (_cutStart! < _start + _margin ||
        _cutEnd! > _end - _margin ||
        kept < _minLength) {
      _cutStart = _cutEnd = null;
    }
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
    _refusalReason = null;
    AccountEditResult<String> result;
    try {
      result = await publishCut(title.trim(), segments, _speed);
    } catch (_) {
      result = const AccountEditResult.failed();
    }
    runInAction(() {
      if (result.succeeded) {
        _status = ClipTrimStatus.published;
      } else {
        _refusal = result.outcome;
        _refusalReason = result.code;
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

  static String _fit(String text) {
    var kept = text.characters;
    while (kept.string.length > TwitchAccountGqlService.maxClipTitleLength) {
      kept = kept.skipLast(1);
    }
    return kept.string.trimRight();
  }

  static double _clamp(num value, num lower, num upper) =>
      lower > upper ? upper.toDouble() : value.clamp(lower, upper).toDouble();

  static double _ms(double seconds) => (seconds * 1000).round() / 1000;

  static Duration _seconds(double seconds) =>
      Duration(milliseconds: (seconds * 1000).round());
}
