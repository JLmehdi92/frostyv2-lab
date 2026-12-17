import 'dart:async';

import 'package:clock/clock.dart';
import 'package:flutter/foundation.dart';
import 'package:mobx/mobx.dart';
import 'package:onset/apis/twitch_vod_service.dart';
import 'package:onset/screens/vod/stores/vod_chat_replay_store.dart';
import 'package:onset/screens/vod/vod_player_controller.dart';

part 'live_rewind_store.g.dart';

enum RewindMode { live, entering, rewound, returning }

abstract interface class RewindableLive {
  String get userLogin;
  String? get streamId;
  bool get paused;
  int? get latencyMs;
  String get streamQuality;
  bool get muted;
  double get volume;
  void setFocusSuppressed(bool suppressed);
  void handlePausePlay();
  void resumeAtLive();
  void setSilenced(bool silenced);
  void reassertAutoPip();
  void toggleMute();
}

typedef RewindVodFactory =
    VodPlayerController Function(String vodId, Duration startAt);

typedef RewindReplayFactory = VodChatReplayStore Function(String vodId);

class LiveRewindStore = LiveRewindStoreBase with _$LiveRewindStore;

abstract class LiveRewindStoreBase with Store {
  LiveRewindStoreBase({
    required this.live,
    required this.vodService,
    required this.createVod,
    this.createReplay,
    DateTime Function()? now,
  }) : _now = now ?? clock.now {
    _disposeBroadcast = reaction(
      (_) => (id: live.streamId, framed: live.latencyMs != null),
      (state) => _onBroadcast(state.id, framed: state.framed),
      fireImmediately: true,
    );
  }

  static const rewindStep = Duration(seconds: 10);
  static const recordingLag = Duration(seconds: 8);
  static const endGuard = Duration(seconds: 12);
  static const prewarmGap = Duration(seconds: 6);
  static const reanchorTolerance = Duration(seconds: 10);
  static const lengthRefresh = Duration(seconds: 60);
  static const enterTimeout = Duration(seconds: 12);
  static const returnTimeout = Duration(seconds: 8);

  final RewindableLive live;
  final TwitchVodService vodService;
  final RewindVodFactory createVod;
  final RewindReplayFactory? createReplay;
  final DateTime Function() _now;

  VoidCallback? onUnavailable;

  @readonly
  var _mode = RewindMode.live;

  @readonly
  var _eligible = false;

  @readonly
  VodPlayerController? _vod;

  @readonly
  VodChatReplayStore? _replay;

  bool get vodVisible =>
      _mode == RewindMode.rewound || _mode == RewindMode.returning;

  String? _checkedStreamId;
  String? _rewoundStreamId;
  var _checkEpoch = 0;
  var _modeEpoch = 0;
  var _disposed = false;
  ({String vodId, String mediaUrl})? _source;

  Duration _anchorLength = Duration.zero;
  DateTime _anchorAt = DateTime.fromMillisecondsSinceEpoch(0);
  DateTime? _endedAt;
  Duration _latencyAtEntry = Duration.zero;

  Timer? _modeTimeout;
  Timer? _refreshTimer;
  ReactionDisposer? _disposeBroadcast;
  ReactionDisposer? _disposeVodStatus;
  ReactionDisposer? _disposeVodPosition;
  ReactionDisposer? _disposeLivePlaying;
  ReactionDisposer? _disposeReplayPosition;

  Duration get _elapsed => (_endedAt ?? _now()).difference(_anchorAt);

  Duration get _projectedEnd => _anchorLength + _elapsed;

  Duration get liveEdge => _projectedEnd + recordingLag - _latencyAtEntry;

  Duration get _vodEnd {
    final native = _vod?.duration ?? Duration.zero;
    final projected = _projectedEnd;
    return native > Duration.zero && native < projected ? native : projected;
  }

  Duration get _playableEnd => _vodEnd - endGuard;

  Duration get behindLive {
    final behind = liveEdge - (_vod?.position ?? Duration.zero);
    return behind.isNegative ? Duration.zero : behind;
  }

  void _onBroadcast(String? id, {required bool framed}) {
    if (_disposed) return;
    if (id == null) {
      _endedAt ??= _now();
      _checkedStreamId = null;
      _checkEpoch++;
      if (_eligible) runInAction(() => _eligible = false);
      return;
    }
    if (_mode != RewindMode.live && id != _rewoundStreamId) returnToLive();
    if (!framed || id == _checkedStreamId) return;
    unawaited(_check(id));
  }

  Future<void> _check(String streamId) async {
    final epoch = ++_checkEpoch;
    _checkedStreamId = streamId;
    _source = null;
    runInAction(() => _eligible = false);
    try {
      final archive = await vodService.getLiveArchive(live.userLogin);
      final vodId = archive?.vodId;
      if (vodId == null || archive?.streamId != streamId) return;
      final url = await vodService.getVodUsherUrl(vodId: vodId);
      final playlist = await vodService.openRecordingPlaylist(url);
      if (playlist == null || _disposed || epoch != _checkEpoch) return;
      _source = (vodId: vodId, mediaUrl: playlist.mediaUrl);
      runInAction(() => _eligible = true);
    } catch (e) {
      debugPrint('LiveRewindStore eligibility: ${e.runtimeType}');
    }
  }

  @action
  Future<void> rewind() async {
    final source = _source;
    if (!_eligible || source == null || _mode != RewindMode.live) return;
    _mode = RewindMode.entering;
    _endedAt = null;
    _rewoundStreamId = live.streamId;
    final epoch = ++_modeEpoch;
    final length = await vodService.recordingLength(source.mediaUrl);
    if (_disposed || epoch != _modeEpoch) return;
    if (length == null) {
      _abort();
      return;
    }
    _anchor(length);
    _latencyAtEntry = Duration(milliseconds: live.latencyMs ?? 0);
    final wanted = liveEdge - rewindStep;
    final start = wanted > _playableEnd ? _playableEnd : wanted;
    final vod = createVod(
      source.vodId,
      start.isNegative ? Duration.zero : start,
    );
    vod.setQuality(live.streamQuality);
    if (live.volume != 1) vod.setVolume(live.volume);
    if (live.muted) vod.toggleMute();
    runInAction(() => _vod = vod);
    _disposeVodStatus = reaction(
      (_) => vod.status,
      _onVodStatus,
      fireImmediately: true,
    );
    _disposeVodPosition = reaction((_) => vod.position, (_) => _watchEnd());
    _modeTimeout = Timer(enterTimeout, () {
      if (_mode == RewindMode.entering) _abort();
    });
  }

  void _anchor(Duration length) {
    _anchorLength = length;
    _anchorAt = _now();
  }

  void _onVodStatus(VodPlaybackStatus status) {
    switch ((_mode, status)) {
      case (RewindMode.entering, VodPlaybackStatus.playing):
        _showVod();
      case (
        RewindMode.entering,
        VodPlaybackStatus.failed || VodPlaybackStatus.problem,
      ):
        if (status == VodPlaybackStatus.problem) {
          runInAction(() => _eligible = false);
        }
        _abort();
      case (
        RewindMode.rewound,
        VodPlaybackStatus.failed ||
            VodPlaybackStatus.problem ||
            VodPlaybackStatus.ended,
      ):
        returnToLive();
      default:
    }
  }

  void _showVod() {
    _modeTimeout?.cancel();
    runInAction(() => _mode = RewindMode.rewound);
    live.setFocusSuppressed(true);
    if (!live.paused) live.handlePausePlay();
    _startReplay();
    _refreshTimer = Timer.periodic(lengthRefresh, (_) => _refreshLength());
  }

  void _startReplay() {
    final source = _source;
    final vod = _vod;
    final create = createReplay;
    if (source == null || vod == null || create == null) return;
    final replay = create(source.vodId);
    runInAction(() => _replay = replay);
    _disposeReplayPosition = reaction(
      (_) => vod.positionSeconds,
      replay.onPositionSecond,
      fireImmediately: true,
    );
  }

  Future<void> _refreshLength() async {
    final source = _source;
    if (source == null || _endedAt != null) return;
    final epoch = _modeEpoch;
    final length = await vodService.recordingLength(source.mediaUrl);
    if (_disposed || epoch != _modeEpoch || length == null) return;
    if ((length - _projectedEnd).abs() > reanchorTolerance) _anchor(length);
  }

  void _watchEnd() {
    if (_mode != RewindMode.rewound) return;
    final position = _vod?.position;
    if (position != null && _vodEnd - position < prewarmGap) returnToLive();
  }

  void skip(Duration delta) {
    final vod = _vod;
    if (vod != null) seekTo(vod.position + delta);
  }

  void seekTo(Duration target) {
    final vod = _vod;
    if (_mode != RewindMode.rewound || vod == null) return;
    if (target > _playableEnd) {
      returnToLive();
      return;
    }
    vod.seekTo(target.isNegative ? Duration.zero : target);
  }

  @action
  void returnToLive() {
    switch (_mode) {
      case RewindMode.entering:
        _modeEpoch++;
        _releaseVod();
        _mode = RewindMode.live;
      case RewindMode.rewound when _endedAt != null:
        live.setFocusSuppressed(false);
        _finishReturn();
      case RewindMode.rewound:
        _mode = RewindMode.returning;
        _modeEpoch++;
        _refreshTimer?.cancel();
        live
          ..setSilenced(true)
          ..setFocusSuppressed(false)
          ..resumeAtLive();
        _disposeLivePlaying = reaction((_) => live.paused, (bool paused) {
          if (!paused) _finishReturn();
        });
        _modeTimeout = Timer(returnTimeout, _finishReturn);
      case RewindMode.live || RewindMode.returning:
    }
  }

  void _finishReturn() {
    if (_mode == RewindMode.live) return;
    if (_mode == RewindMode.returning) live.setSilenced(false);
    _carrySound();
    _releaseVod();
    runInAction(() => _mode = RewindMode.live);
    live.reassertAutoPip();
  }

  @action
  void dropToLive({bool resume = true}) {
    final was = _mode;
    if (was == RewindMode.live) return;
    _modeEpoch++;
    if (was != RewindMode.entering) _carrySound();
    _releaseVod();
    _mode = RewindMode.live;
    switch (was) {
      case RewindMode.live || RewindMode.entering:
        return;
      case RewindMode.returning:
        live.setSilenced(false);
      case RewindMode.rewound:
        live.setFocusSuppressed(false);
        if (resume && _endedAt == null) live.resumeAtLive();
    }
    live.reassertAutoPip();
  }

  void _carrySound() {
    final vod = _vod;
    if (vod != null && vod.muted != live.muted) live.toggleMute();
  }

  void _releaseVod() {
    _modeTimeout?.cancel();
    _refreshTimer?.cancel();
    _disposeVodStatus?.call();
    _disposeVodPosition?.call();
    _disposeLivePlaying?.call();
    _disposeReplayPosition?.call();
    _disposeVodStatus = null;
    _disposeVodPosition = null;
    _disposeLivePlaying = null;
    _disposeReplayPosition = null;
    final vod = _vod;
    final replay = _replay;
    runInAction(() {
      _vod = null;
      _replay = null;
    });
    vod?.dispose();
    replay?.dispose();
  }

  void _abort() {
    _releaseVod();
    runInAction(() => _mode = RewindMode.live);
    onUnavailable?.call();
  }

  void dispose() {
    if (_disposed) return;
    _disposed = true;
    _disposeBroadcast?.call();
    final was = _mode;
    _releaseVod();
    if (was == RewindMode.rewound) live.setFocusSuppressed(false);
    if (was == RewindMode.returning) live.setSilenced(false);
  }
}
