import 'package:flutter/material.dart';
import 'package:flutter/semantics.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:onset/apis/base_api_client.dart';
import 'package:onset/models/clip.dart';
import 'package:onset/models/profile_edit.dart';
import 'package:onset/screens/clips/clip_trim_screen.dart';
import 'package:onset/screens/clips/stores/clip_trim_store.dart';

import '../../helpers/fake_clip_backend.dart';
import '../../helpers/l10n.dart';

const _source = ClipSource(
  title: 'What a play',
  url: 'https://d1ndex63qxojbr.cloudfront.net/r/1080.mp4',
  start: 40,
  length: 20,
);

void main() {
  late FakeClipBackend backend;
  late List<double> published;
  late AccountEditResult<String> answer;

  setUp(() {
    backend = FakeClipBackend();
    published = [];
    answer = const AccountEditResult(AccountEditOutcome.done, value: 'slug');
  });

  Future<ClipTrimStore> pump(
    WidgetTester tester, {
    Future<ClipSource> Function()? load,
    Locale locale = const Locale('en'),
  }) async {
    final store = ClipTrimStore(
      backend: backend,
      loadSource: load ?? () async => _source,
      publishCut: (title, segments, speed) async {
        for (final part in segments) {
          published
            ..add(part.offset)
            ..add(part.duration);
        }
        published.add(speed);
        return answer;
      },
    );
    await pumpLocalized(
      tester,
      Builder(
        builder: (context) => Scaffold(
          body: Center(
            child: TextButton(
              onPressed: () => Navigator.of(context).push(
                MaterialPageRoute<bool>(
                  builder: (_) => ClipTrimScreen(store: store),
                ),
              ),
              child: const Text('open'),
            ),
          ),
        ),
      ),
      locale: locale,
    );
    await tester.tap(find.text('open'));
    await tester.pumpAndSettle();
    backend.durationController.add(const Duration(seconds: 90));
    await tester.pump();
    return store;
  }

  testWidgets('shows the recording, the selection and its length', (
    tester,
  ) async {
    await pump(tester);

    expect(find.text('Trim clip'), findsOneWidget);
    expect(find.byKey(const ValueKey('fake-video-false')), findsOneWidget);
    expect(find.text('20.0 s'), findsOneWidget);
    expect(find.text('0:40'), findsOneWidget);
    expect(find.text('1:00'), findsOneWidget);
    expect(find.byKey(ClipTrimScreen.startHandleKey), findsOneWidget);
    expect(find.byKey(ClipTrimScreen.endHandleKey), findsOneWidget);
  });

  testWidgets('dragging the end handle shortens the clip', (tester) async {
    final store = await pump(tester);
    final track = tester.getSize(find.byKey(ClipTrimScreen.trackKey)).width;

    await tester.drag(
      find.byKey(ClipTrimScreen.endHandleKey),
      Offset(-track * 10 / 90, 0),
    );
    await tester.pump();

    expect(store.end, closeTo(50, 0.5));
    expect(find.text('${store.length.toStringAsFixed(1)} s'), findsOneWidget);
  });

  testWidgets('dragging the selection moves it whole', (tester) async {
    final store = await pump(tester);
    final track = tester.getSize(find.byKey(ClipTrimScreen.trackKey)).width;

    await tester.drag(
      find.byKey(ClipTrimScreen.selectionKey),
      Offset(track * 9 / 90, 0),
    );
    await tester.pump();

    expect(store.start, closeTo(49, 0.5));
    expect(store.length, closeTo(20, 0.01));
  });

  testWidgets('a screen reader trims second by second', (tester) async {
    final store = await pump(tester);
    SemanticsProperties of(Key key) => tester
        .widget<Semantics>(
          find
              .ancestor(of: find.byKey(key), matching: find.byType(Semantics))
              .first,
        )
        .properties;

    final start = of(ClipTrimScreen.startHandleKey);
    expect(start.value, '0:40');
    start.onIncrease!();
    expect(store.start, 41);

    of(ClipTrimScreen.endHandleKey).onDecrease!();
    expect(store.end, 59);

    of(ClipTrimScreen.selectionKey).onIncrease!();
    expect((store.start, store.end), (42.0, 60.0));
  });

  testWidgets('the handles are easy to grab', (tester) async {
    await pump(tester);

    for (final key in [
      ClipTrimScreen.startHandleKey,
      ClipTrimScreen.endHandleKey,
    ]) {
      expect(tester.getSize(find.byKey(key)).width, greaterThanOrEqualTo(44));
    }
  });

  testWidgets('publishing saves the cut and closes the editor', (tester) async {
    await pump(tester);

    await tester.tap(find.byKey(ClipTrimScreen.publishKey));
    await tester.pumpAndSettle();

    expect(published, [40, 20, 1]);
    expect(find.byType(ClipTrimScreen), findsNothing);
    expect(find.text('Your clip was trimmed.'), findsOneWidget);
  });

  testWidgets('a refusal stays in the editor and says so', (tester) async {
    answer = const AccountEditResult(AccountEditOutcome.refused);
    await pump(tester);

    await tester.tap(find.byKey(ClipTrimScreen.publishKey));
    await tester.pumpAndSettle();

    expect(find.byType(ClipTrimScreen), findsOneWidget);
    expect(
      find.text('Twitch couldn’t save the trim. Try again.'),
      findsOneWidget,
    );
  });

  testWidgets('no recording, a clear message and no player', (tester) async {
    await pump(tester, load: () async => throw const ApiException('none'));

    expect(
      find.text('Twitch hasn’t made this clip’s recording available yet.'),
      findsOneWidget,
    );
    expect(find.byKey(ClipTrimScreen.trackKey), findsNothing);
  });

  testWidgets('in French', (tester) async {
    await pump(tester, locale: const Locale('fr'));

    expect(find.text('Découper le clip'), findsOneWidget);
    expect(find.text('20,0\u00a0s'), findsOneWidget);
    expect(find.text('Publier'), findsOneWidget);
  });

  testWidgets('leaving releases the player', (tester) async {
    await pump(tester);

    await tester.pageBack();
    await tester.pumpAndSettle();

    expect(find.byType(ClipTrimScreen), findsNothing);
    expect(backend.disposed, isTrue);
  });

  testWidgets('slow motion is one tap away and slows the preview', (
    tester,
  ) async {
    final store = await pump(tester);

    await tester.ensureVisible(find.byKey(ClipTrimScreen.speedKey(0.5)));
    await tester.tap(find.byKey(ClipTrimScreen.speedKey(0.5)));
    await tester.pump();

    expect(store.speed, 0.5);
    expect(backend.calls, contains('rate 0.5'));
    expect(find.text('0.5×'), findsOneWidget);
    expect(find.text('40.0 s'), findsOneWidget);
  });

  testWidgets('cutting a part shows its handles and the kept length', (
    tester,
  ) async {
    final store = await pump(tester);

    await tester.tap(find.byKey(ClipTrimScreen.cutKey));
    await tester.pump();

    expect(store.hasCut, isTrue);
    expect(find.byKey(ClipTrimScreen.cutStartKey), findsOneWidget);
    expect(find.byKey(ClipTrimScreen.cutEndKey), findsOneWidget);
    expect(find.text('16.0 s'), findsOneWidget);
    expect(find.text('Keep the whole moment'), findsOneWidget);

    await tester.tap(find.byKey(ClipTrimScreen.publishKey));
    await tester.pumpAndSettle();
    expect(published, [40, 8, 52, 8, 1]);
  });

  testWidgets('a refusal from Twitch shows Twitch’s reason', (tester) async {
    answer = const AccountEditResult(
      AccountEditOutcome.refused,
      code: 'speed not allowed',
    );
    await pump(tester);

    await tester.tap(find.byKey(ClipTrimScreen.publishKey));
    await tester.pumpAndSettle();

    expect(find.text('Twitch refused: speed not allowed'), findsOneWidget);
  });

  testWidgets('a clip too old to trim says so plainly', (tester) async {
    answer = const AccountEditResult(
      AccountEditOutcome.refused,
      code: 'EDITING_WINDOW_EXPIRED',
    );
    await pump(tester);

    await tester.tap(find.byKey(ClipTrimScreen.publishKey));
    await tester.pumpAndSettle();

    expect(
      find.text(
        'This clip is too old to trim: Twitch only allows it shortly after the clip is made.',
      ),
      findsOneWidget,
    );
  });

  for (final (name, size) in [
    ('tablet landscape', const Size(1280, 800)),
    ('phone', const Size(390, 844)),
    ('tablet portrait', const Size(800, 1280)),
    ('phone landscape', const Size(844, 390)),
  ]) {
    testWidgets('on a $name the video, the timeline and publishing all fit', (
      tester,
    ) async {
      tester.view.physicalSize = size;
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      await pump(tester);

      final screen = Offset.zero & size;
      for (final key in [
        ClipTrimScreen.trackKey,
        if (name != 'phone landscape') ClipTrimScreen.speedKey(0.5),
        if (!name.startsWith('phone')) ClipTrimScreen.publishKey,
      ]) {
        expect(
          screen.contains(tester.getCenter(find.byKey(key))),
          isTrue,
          reason: '$key',
        );
      }
      expect(
        tester.getSize(find.byKey(const ValueKey('fake-video-false'))).height,
        lessThan(size.height * 0.6),
      );
    });
  }

  testWidgets('the tablet layout stays put while the keyboard is open', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1280, 800);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await pump(tester);
    await tester.tap(find.byType(TextField));
    await tester.pump();
    tester.view.viewInsets = const FakeViewPadding(bottom: 360);
    addTearDown(tester.view.resetViewInsets);
    await tester.pumpAndSettle();

    expect(tester.takeException(), isNull);
    expect(
      tester.testTextInput.hasAnyClients,
      isTrue,
      reason: 'the title keeps focus',
    );
  });

  for (final (name, outcome, code, text) in const [
    (
      'a Twitch failure',
      AccountEditOutcome.failed,
      'service error',
      'Twitch refused: service error',
    ),
    (
      'an ended session',
      AccountEditOutcome.signedOut,
      null,
      'Log in again to publish your clip.',
    ),
    (
      'an integrity refusal',
      AccountEditOutcome.integrityRefused,
      null,
      'Twitch refused this change from the app. Make it on twitch.tv instead.',
    ),
  ]) {
    testWidgets('$name is told apart from the others', (tester) async {
      answer = AccountEditResult(outcome, code: code);
      await pump(tester);

      await tester.tap(find.byKey(ClipTrimScreen.publishKey));
      await tester.pumpAndSettle();

      expect(find.text(text), findsOneWidget);
    });
  }
}
