import 'package:fake_async/fake_async.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mobx/mobx.dart' show Observable, runInAction;
import 'package:mocktail/mocktail.dart';
import 'package:onset/apis/twitch_vod_service.dart';
import 'package:onset/screens/channel/video/stores/live_rewind_store.dart';
import 'package:onset/screens/vod/vod_player_controller.dart';

class _MockVodService extends Mock implements TwitchVodService {}

class _FakeLive implements RewindableLive {
  final _streamId = Observable<String?>('319796132854');
  final _paused = Observable(false);
  final _latencyMs = Observable<int?>(3000);
  final calls = <String>[];

  @override
  String get userLogin => 'streamer';

  @override
  String? get streamId => _streamId.value;
  set streamId(String? value) => runInAction(() => _streamId.value = value);

  @override
  bool get paused => _paused.value;
  set paused(bool value) => runInAction(() => _paused.value = value);

  @override
  int? get latencyMs => _latencyMs.value;
  set latencyMs(int? value) => runInAction(() => _latencyMs.value = value);

  @override
  String streamQuality = '720p60';

  @override
  bool muted = false;

  @override
  double volume = 1;

  @override
  void setFocusSuppressed(bool suppressed) => calls.add('suppress:$suppressed');

  @override
  void handlePausePlay() {
    calls.add('pausePlay');
    paused = !paused;
  }

  @override
  void resumeAtLive() => calls.add('resumeAtLive');

  @override
  void setSilenced(bool silenced) => calls.add('silenced:$silenced');

  @override
  void reassertAutoPip() => calls.add('reassertAutoPip');
}

class _FakeVod extends Mock implements VodPlayerController {
  _FakeVod(this.startAt) : _position = Observable(startAt);

  final Duration startAt;
  final _status = Observable(VodPlaybackStatus.loading);
  final Observable<Duration> _position;
  final seeks = <Duration>[];
  final picked = <String>[];
  var disposed = false;
  var muteToggles = 0;
  Duration nativeDuration = Duration.zero;

  @override
  VodPlaybackStatus get status => _status.value;
  set status(VodPlaybackStatus value) =>
      runInAction(() => _status.value = value);

  @override
  Duration get position => _position.value;
  set position(Duration value) => runInAction(() => _position.value = value);

  @override
  int get positionSeconds => _position.value.inSeconds;

  @override
  Duration get duration => nativeDuration;

  @override
  bool get paused =>
      status != VodPlaybackStatus.playing &&
      status != VodPlaybackStatus.buffering;

  @override
  void seekTo(Duration target) {
    seeks.add(target);
    position = target;
  }

  @override
  void seekBy(Duration delta) => seekTo(position + delta);

  @override
  void setQuality(String quality) => picked.add(quality);

  @override
  void toggleMute() => muteToggles++;

  @override
  void dispose() => disposed = true;
}

const _length = Duration(seconds: 1000);
const _mediaUrl = 'https://cdn.example/audio_only/index-dvr.m3u8';
const _usherUrl = 'https://usher.ttvnw.net/vod/2961346106.m3u8?sig=s';

void main() {
  late _MockVodService service;
  late _FakeLive live;
  late DateTime now;
  late List<_FakeVod> vods;
  late List<String> unavailable;

  setUp(() {
    service = _MockVodService();
    live = _FakeLive();
    now = DateTime.utc(2026, 12, 17, 17);
    vods = [];
    unavailable = [];
    when(() => service.getLiveArchive('streamer')).thenAnswer(
      (_) async =>
          const LiveArchive(streamId: '319796132854', vodId: '2961346106'),
    );
    when(
      () => service.getVodUsherUrl(vodId: '2961346106'),
    ).thenAnswer((_) async => _usherUrl);
    when(() => service.openRecordingPlaylist(_usherUrl)).thenAnswer(
      (_) async =>
          const RecordingPlaylist(mediaUrl: _mediaUrl, length: _length),
    );
    when(
      () => service.recordingLength(_mediaUrl),
    ).thenAnswer((_) async => _length);
  });

  LiveRewindStore build() {
    final store = LiveRewindStore(
      live: live,
      vodService: service,
      createVod: (vodId, startAt) {
        expect(vodId, '2961346106');
        final vod = _FakeVod(startAt);
        vods.add(vod);
        return vod;
      },
      now: () => now,
    );
    store.onUnavailable = () => unavailable.add('unavailable');
    return store;
  }

  void advance(FakeAsync async, Duration by) {
    now = now.add(by);
    async.elapse(by);
  }

  LiveRewindStore eligibleStore(FakeAsync async) {
    final store = build();
    async.flushMicrotasks();
    expect(store.eligible, isTrue);
    return store;
  }

  LiveRewindStore rewoundStore(FakeAsync async) {
    final store = eligibleStore(async);
    store.rewind();
    async.flushMicrotasks();
    vods.single.status = VodPlaybackStatus.playing;
    expect(store.mode, RewindMode.rewound);
    live.calls.clear();
    return store;
  }

  group('eligibility', () {
    test('asked once per broadcast, after the first frame', () {
      fakeAsync((async) {
        live.latencyMs = null;
        final store = build();
        async.flushMicrotasks();
        verifyNever(() => service.getLiveArchive(any()));
        expect(store.eligible, isFalse);

        live.latencyMs = 2500;
        async.flushMicrotasks();
        live.latencyMs = 2400;
        async.flushMicrotasks();

        verify(() => service.getLiveArchive('streamer')).called(1);
        verify(() => service.openRecordingPlaylist(_usherUrl)).called(1);
        expect(store.eligible, isTrue);
        store.dispose();
      });
    });

    test('a refused, missing or unreadable video offers nothing', () {
      fakeAsync((async) {
        when(
          () => service.getVodUsherUrl(vodId: '2961346106'),
        ).thenThrow(const VodForbiddenException('vod_manifest_restricted'));
        final refused = build();
        async.flushMicrotasks();
        expect(refused.eligible, isFalse);
        refused.dispose();

        when(
          () => service.getVodUsherUrl(vodId: '2961346106'),
        ).thenAnswer((_) async => _usherUrl);
        when(
          () => service.openRecordingPlaylist(_usherUrl),
        ).thenAnswer((_) async => null);
        final closed = build();
        async.flushMicrotasks();
        expect(closed.eligible, isFalse);
        closed.dispose();

        when(
          () => service.getLiveArchive('streamer'),
        ).thenAnswer((_) async => const LiveArchive(streamId: '319796132854'));
        final noVods = build();
        async.flushMicrotasks();
        expect(noVods.eligible, isFalse);
        noVods.dispose();
      });
    });

    test('a new broadcast is asked again', () {
      fakeAsync((async) {
        final store = eligibleStore(async);
        when(() => service.getLiveArchive('streamer')).thenAnswer(
          (_) async => const LiveArchive(streamId: '400', vodId: '500'),
        );
        when(
          () => service.getVodUsherUrl(vodId: '500'),
        ).thenThrow(const VodForbiddenException(null));

        live.streamId = '400';
        async.flushMicrotasks();

        expect(store.eligible, isFalse);
        verify(() => service.getLiveArchive('streamer')).called(2);
        store.dispose();
      });
    });

    test('nothing is asked or created while the viewer stays live', () {
      fakeAsync((async) {
        final store = eligibleStore(async);
        advance(async, const Duration(minutes: 10));

        verify(() => service.getLiveArchive('streamer')).called(1);
        verifyNever(() => service.recordingLength(any()));
        expect(vods, isEmpty);
        expect(live.calls, isEmpty);
        store.dispose();
      });
    });
  });

  group('rewinding', () {
    test('starts 10 s behind what the live shows, kept off the end', () {
      fakeAsync((async) {
        live.latencyMs = 15000;
        final store = eligibleStore(async);

        store.rewind();
        expect(store.mode, RewindMode.entering);
        async.flushMicrotasks();

        final vod = vods.single;
        expect(
          vod.startAt,
          _length +
              LiveRewindStoreBase.recordingLag -
              const Duration(seconds: 15) -
              LiveRewindStoreBase.rewindStep,
        );
        expect(vod.picked, ['720p60']);
        expect(store.vodVisible, isFalse);
        expect(live.calls, isEmpty);
        store.dispose();
      });
    });

    test('never starts inside the end guard', () {
      fakeAsync((async) {
        live.latencyMs = 3000;
        final store = eligibleStore(async);
        store.rewind();
        async.flushMicrotasks();

        expect(vods.single.startAt, _length - LiveRewindStoreBase.endGuard);
        store.dispose();
      });
    });

    test('the live hands over on the recording\'s first frame', () {
      fakeAsync((async) {
        final store = eligibleStore(async);
        store.rewind();
        async.flushMicrotasks();
        vods.single.status = VodPlaybackStatus.buffering;
        expect(store.mode, RewindMode.entering);

        vods.single.status = VodPlaybackStatus.playing;

        expect(store.mode, RewindMode.rewound);
        expect(store.vodVisible, isTrue);
        expect(live.calls, ['suppress:true', 'pausePlay']);
        expect(live.paused, isTrue);
        store.dispose();
      });
    });

    test('a muted live opens a muted recording', () {
      fakeAsync((async) {
        live.muted = true;
        final store = eligibleStore(async);
        store.rewind();
        async.flushMicrotasks();

        expect(vods.single.muteToggles, 1);
        store.dispose();
      });
    });

    test('a refused recording leaves the live as it was', () {
      fakeAsync((async) {
        final store = eligibleStore(async);
        store.rewind();
        async.flushMicrotasks();

        vods.single.status = VodPlaybackStatus.problem;

        expect(store.mode, RewindMode.live);
        expect(store.eligible, isFalse);
        expect(vods.single.disposed, isTrue);
        expect(unavailable, hasLength(1));
        expect(live.calls, isEmpty);
        store.dispose();
      });
    });

    test('a recording that never plays gives up', () {
      fakeAsync((async) {
        final store = eligibleStore(async);
        store.rewind();
        async.flushMicrotasks();

        advance(async, LiveRewindStoreBase.enterTimeout);

        expect(store.mode, RewindMode.live);
        expect(vods.single.disposed, isTrue);
        expect(unavailable, hasLength(1));
        store.dispose();
      });
    });

    test('no length, no rewind', () {
      fakeAsync((async) {
        when(
          () => service.recordingLength(_mediaUrl),
        ).thenAnswer((_) async => null);
        final store = eligibleStore(async);
        store.rewind();
        async.flushMicrotasks();

        expect(store.mode, RewindMode.live);
        expect(vods, isEmpty);
        expect(unavailable, hasLength(1));
        store.dispose();
      });
    });
  });

  group('while rewound', () {
    test('the bar runs from the start to the live edge, in real time', () {
      fakeAsync((async) {
        final store = rewoundStore(async);
        final vod = vods.single;
        final live0 = store.liveEdge;
        expect(store.behindLive, live0 - vod.startAt);

        advance(async, const Duration(seconds: 30));
        vod.position = vod.startAt + const Duration(seconds: 30);

        expect(store.liveEdge, live0 + const Duration(seconds: 30));
        expect(store.behindLive, live0 - vod.startAt);
        store.dispose();
      });
    });

    test('skips back and forth, and back to live past the end', () {
      fakeAsync((async) {
        final store = rewoundStore(async);
        final vod = vods.single;
        final start = vod.startAt;

        store.skip(-LiveRewindStoreBase.rewindStep);
        expect(vod.seeks.last, start - LiveRewindStoreBase.rewindStep);
        store.skip(LiveRewindStoreBase.rewindStep);
        expect(vod.seeks.last, start);
        expect(store.mode, RewindMode.rewound);

        store.skip(LiveRewindStoreBase.rewindStep);

        expect(store.mode, RewindMode.returning);
        expect(live.calls, ['silenced:true', 'suppress:false', 'resumeAtLive']);
        store.dispose();
      });
    });

    test('seeking to the live edge goes back to live', () {
      fakeAsync((async) {
        final store = rewoundStore(async);

        store.seekTo(Duration.zero);
        expect(vods.single.seeks.last, Duration.zero);

        store.seekTo(store.liveEdge);
        expect(store.mode, RewindMode.returning);
        store.dispose();
      });
    });

    test('the length is read again now and then, never by the clock', () {
      fakeAsync((async) {
        final store = rewoundStore(async);
        final edge = store.liveEdge;
        when(
          () => service.recordingLength(_mediaUrl),
        ).thenAnswer((_) async => _length + const Duration(minutes: 1));

        advance(async, LiveRewindStoreBase.lengthRefresh);
        async.flushMicrotasks();
        expect(store.liveEdge, edge + LiveRewindStoreBase.lengthRefresh);

        when(
          () => service.recordingLength(_mediaUrl),
        ).thenAnswer((_) async => _length + const Duration(minutes: 3));
        advance(async, LiveRewindStoreBase.lengthRefresh);
        async.flushMicrotasks();

        expect(
          store.liveEdge,
          _length +
              const Duration(minutes: 3) +
              LiveRewindStoreBase.recordingLag -
              const Duration(seconds: 3),
        );
        store.dispose();
      });
    });

    test('a broadcast that ends keeps the recording on screen', () {
      fakeAsync((async) {
        final store = rewoundStore(async);
        final edge = store.liveEdge;

        live.streamId = null;
        advance(async, const Duration(minutes: 1));

        expect(store.mode, RewindMode.rewound);
        expect(store.liveEdge, edge);

        store.returnToLive();
        expect(store.mode, RewindMode.live);
        expect(live.calls, ['suppress:false', 'reassertAutoPip']);
        expect(vods.single.disposed, isTrue);
        store.dispose();
      });
    });

    test('a new broadcast sends the viewer back to live', () {
      fakeAsync((async) {
        final store = rewoundStore(async);

        live.streamId = '999';
        async.flushMicrotasks();

        expect(store.mode, RewindMode.returning);
        store.dispose();
      });
    });
  });

  group('back to live', () {
    test('the recording stays on top until the live plays', () {
      fakeAsync((async) {
        final store = rewoundStore(async);
        final vod = vods.single;

        store.returnToLive();
        expect(store.vodVisible, isTrue);
        expect(vod.disposed, isFalse);

        live.paused = false;

        expect(store.mode, RewindMode.live);
        expect(store.vodVisible, isFalse);
        expect(vod.disposed, isTrue);
        expect(live.calls, [
          'silenced:true',
          'suppress:false',
          'resumeAtLive',
          'silenced:false',
          'reassertAutoPip',
        ]);
        store.dispose();
      });
    });

    test('a live slow to come back is shown anyway', () {
      fakeAsync((async) {
        final store = rewoundStore(async);
        store.returnToLive();

        advance(async, LiveRewindStoreBase.returnTimeout);

        expect(store.mode, RewindMode.live);
        expect(vods.single.disposed, isTrue);
        expect(live.calls.last, 'reassertAutoPip');
        store.dispose();
      });
    });

    test('nearing the end of the recording starts the way back', () {
      fakeAsync((async) {
        final store = rewoundStore(async);
        final vod = vods.single;
        vod.nativeDuration = vod.startAt + const Duration(seconds: 10);

        vod.position = vod.startAt + const Duration(seconds: 3);
        expect(store.mode, RewindMode.rewound);

        vod.position = vod.startAt + const Duration(seconds: 5);
        expect(store.mode, RewindMode.returning);
        store.dispose();
      });
    });

    test('the end of the recording goes back to live', () {
      fakeAsync((async) {
        final store = rewoundStore(async);
        vods.single.status = VodPlaybackStatus.ended;

        expect(store.mode, RewindMode.returning);
        store.dispose();
      });
    });

    test('leaving the screen drops to live at once', () {
      fakeAsync((async) {
        final store = rewoundStore(async);

        store.dropToLive();

        expect(store.mode, RewindMode.live);
        expect(vods.single.disposed, isTrue);
        expect(live.calls, [
          'suppress:false',
          'resumeAtLive',
          'reassertAutoPip',
        ]);
        store.dispose();
      });
    });

    test('rewinding again after coming back', () {
      fakeAsync((async) {
        final store = rewoundStore(async);
        store.returnToLive();
        live.paused = false;

        store.rewind();
        async.flushMicrotasks();

        expect(vods, hasLength(2));
        expect(store.mode, RewindMode.entering);
        store.dispose();
      });
    });
  });

  test('dispose releases the recording and the live', () {
    fakeAsync((async) {
      final store = rewoundStore(async);

      store.dispose();

      expect(vods.single.disposed, isTrue);
      expect(live.calls, ['suppress:false']);
    });
  });
}
