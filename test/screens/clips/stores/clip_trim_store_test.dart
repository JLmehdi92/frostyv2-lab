import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:onset/apis/base_api_client.dart';
import 'package:onset/models/clip.dart';
import 'package:onset/models/profile_edit.dart';
import 'package:onset/screens/clips/stores/clip_trim_store.dart';

import '../../../helpers/fake_clip_backend.dart';

const _source = ClipSource(
  title: 'What a play',
  url: 'https://d1ndex63qxojbr.cloudfront.net/r/1080.mp4',
  start: 40,
  length: 20,
);

void main() {
  late FakeClipBackend backend;
  late List<({String title, double offset, double duration})> published;
  late AccountEditResult<String> answer;

  setUp(() {
    backend = FakeClipBackend();
    published = [];
    answer = const AccountEditResult(AccountEditOutcome.done, value: 'slug');
  });

  ClipTrimStore store({Future<ClipSource> Function()? load}) => ClipTrimStore(
    backend: backend,
    loadSource: load ?? () async => _source,
    publishCut: (title, offset, duration) async {
      published.add((title: title, offset: offset, duration: duration));
      return answer;
    },
  );

  Future<ClipTrimStore> loaded() async {
    final trim = store();
    await trim.load();
    backend.durationController.add(const Duration(seconds: 90));
    return trim;
  }

  test('opens the whole recording at the clip, which is selected', () async {
    final trim = await loaded();

    expect(trim.status, ClipTrimStatus.ready);
    expect(trim.title, 'What a play');
    expect(trim.start, 40);
    expect(trim.end, 60);
    expect(trim.recordingLength, 90);
    expect(backend.opened.single.url, _source.url);
    expect(backend.opened.single.start, const Duration(seconds: 40));
  });

  test('a recording Twitch does not give is unavailable', () async {
    final trim = store(load: () async => throw const ApiException('none'));
    await trim.load();

    expect(trim.status, ClipTrimStatus.unavailable);
    expect(backend.opened, isEmpty);
  });

  test('the selection plays in a loop, one seek per lap', () async {
    final trim = await loaded();
    backend
      ..playingController.add(true)
      ..calls.clear();

    backend.positionController.add(const Duration(seconds: 50));
    expect(trim.position, 50);
    expect(backend.calls, isEmpty);

    backend.positionController
      ..add(const Duration(seconds: 60))
      ..add(const Duration(milliseconds: 60100));
    expect(backend.calls, ['seek 40000']);

    backend.positionController
      ..add(const Duration(seconds: 40))
      ..add(const Duration(seconds: 60));
    expect(backend.calls, ['seek 40000', 'seek 40000']);
  });

  test('paused on the end frame, it stays there', () async {
    final trim = await loaded();
    backend.calls.clear();

    trim.setEnd(55);
    backend.positionController.add(const Duration(seconds: 55));

    expect(backend.calls, ['seek 55000']);
  });

  test('a handle pauses the preview to show its frame', () async {
    final trim = await loaded();
    backend
      ..playingController.add(true)
      ..calls.clear();

    trim.setEnd(55);

    expect(backend.calls, ['pause', 'seek 55000']);
  });

  test('leaving before the recording arrives opens nothing', () async {
    final source = Completer<ClipSource>();
    final trim = store(load: () => source.future);
    final loading = trim.load();

    await trim.dispose();
    source.complete(_source);
    await loading;

    expect(backend.opened, isEmpty);
    expect(trim.status, ClipTrimStatus.loading);
  });

  test('a clip shorter than Twitch allows still trims', () async {
    final trim = store(
      load: () async => const ClipSource(
        title: 'Short',
        url: 'https://d1ndex63qxojbr.cloudfront.net/r/a.mp4',
        start: 2,
        length: 3,
      ),
    );
    await trim.load();

    expect(trim.length, 5);
    trim
      ..setEnd(20)
      ..setStart(0);
    expect((trim.start, trim.end), (0.0, 7.0));
  });

  test('a failed publish never leaves the editor stuck', () async {
    final trim = ClipTrimStore(
      backend: backend,
      loadSource: () async => _source,
      publishCut: (_, _, _) async => throw StateError('offline'),
    );
    await trim.load();

    await trim.publish();

    expect(trim.status, ClipTrimStatus.ready);
    expect(trim.refusal, AccountEditOutcome.failed);
  });

  test('moving a handle shows its frame and keeps 5 to 60 seconds', () async {
    final trim = await loaded();
    backend.calls.clear();

    trim.setStart(30);
    expect(trim.start, 30);
    expect(backend.calls.last, 'seek 30000');

    trim.setStart(58);
    expect(trim.start, 55);

    trim.setStart(-3);
    expect(trim.start, 0);

    trim.setEnd(80);
    expect(trim.end, 60);
    expect(backend.calls.last, 'seek 60000');

    trim.setStart(30);
    trim.setEnd(200);
    expect(trim.end, 90);

    trim.setEnd(31);
    expect(trim.end, 35);
    expect(trim.length, 5);
  });

  test('the whole selection slides without changing its length', () async {
    final trim = await loaded();
    backend.calls.clear();

    trim.shift(15);
    expect((trim.start, trim.end), (55.0, 75.0));
    expect(backend.calls.last, 'seek 55000');

    trim.shift(100);
    expect((trim.start, trim.end), (70.0, 90.0));

    trim.shift(-500);
    expect((trim.start, trim.end), (0.0, 20.0));
  });

  test('publishing sends the chosen moment and its title', () async {
    final trim = await loaded();
    trim
      ..setStart(42.5)
      ..setEnd(52.5)
      ..title = '  Clutch  ';

    await trim.publish();

    expect(published.single.title, 'Clutch');
    expect(published.single.offset, 42.5);
    expect(published.single.duration, 10);
    expect(trim.status, ClipTrimStatus.published);
  });

  test('a refusal keeps the editor open and says why', () async {
    answer = const AccountEditResult(AccountEditOutcome.refused);
    final trim = await loaded();

    await trim.publish();

    expect(trim.status, ClipTrimStatus.ready);
    expect(trim.refusal, AccountEditOutcome.refused);
  });

  test('no title, no publish', () async {
    final trim = await loaded();
    trim.title = '   ';

    expect(trim.canPublish, isFalse);
    await trim.publish();
    expect(published, isEmpty);
  });

  test('disposing releases the player', () async {
    final trim = await loaded();
    await trim.dispose();

    expect(backend.disposed, isTrue);
  });
}
