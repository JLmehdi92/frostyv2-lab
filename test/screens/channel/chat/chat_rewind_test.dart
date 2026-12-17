import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';
import 'package:onset/models/vod.dart';
import 'package:onset/models/vod_comment.dart';
import 'package:onset/screens/channel/chat/chat.dart';
import 'package:onset/screens/channel/chat/widgets/chat_bottom_bar.dart';
import 'package:onset/screens/channel/stores/channel_events_store.dart';
import 'package:onset/screens/channel/video/stores/live_rewind_store.dart';
import 'package:onset/screens/settings/stores/settings_store.dart';
import 'package:onset/screens/vod/stores/vod_chat_replay_store.dart';
import 'package:onset/screens/vod/vod_player_controller.dart';
import 'package:onset/screens/vod/widgets/vod_chat_replay.dart';
import 'package:onset/theme.dart';
import 'package:provider/provider.dart';

import '../../../helpers/chat_widget_harness.dart';
import '../../../helpers/fake_rewind.dart';

void main() {
  late MockRewindVodService service;
  late FakeRewindLive live;
  late SettingsStore settings;
  late List<FakeRewindVod> vods;

  setUp(() {
    service = MockRewindVodService();
    stubEligibleRewind(service);
    when(
      () => service.getComments(
        vodId: any(named: 'vodId'),
        offsetSeconds: any(named: 'offsetSeconds'),
      ),
    ).thenAnswer((_) => Completer<VodCommentPage>().future);
    live = FakeRewindLive();
    settings = SettingsStore.fromJson({});
    vods = [];
  });

  Future<(LiveRewindStore, Chat)> pump(
    WidgetTester tester, {
    String channel = 'streamer',
  }) async {
    final chatStore = chatWidgetStore(settings: settings);
    when(() => chatStore.channelName).thenReturn(channel);
    final rewind = LiveRewindStore(
      live: live,
      vodService: service,
      createVod: (_, startAt) {
        final vod = FakeRewindVod(startAt);
        vods.add(vod);
        return vod;
      },
      createReplay: (vodId) => VodChatReplayStore(
        vod: Vod(
          id: vodId,
          title: '',
          lengthSeconds: 0,
          createdAt: DateTime.utc(2026, 12, 17),
          viewCount: 0,
          ownerId: '12345',
          ownerLogin: 'streamer',
          ownerDisplayName: 'Streamer',
          type: VodType.archive,
          isRecording: true,
        ),
        vodService: service,
        assetsStore: chatStore.assetsStore,
        settings: settings,
        headers: const {},
        ownsAssets: false,
      ),
    );
    final chat = Chat(chatStore: chatStore, onAddChat: () {});
    await tester.pumpWidget(
      Provider<ChannelEventsStore?>.value(
        value: null,
        child: Provider<LiveRewindStore?>.value(
          value: rewind,
          child: MaterialApp(
            theme: const OnsetThemes(colorSchemeSeed: OnsetTokens.accent).dark,
            home: Scaffold(body: chat),
          ),
        ),
      ),
    );
    await tester.pump();
    return (rewind, chat);
  }

  Future<void> rewindNow(WidgetTester tester, LiveRewindStore rewind) async {
    unawaited(rewind.rewind());
    await tester.pump();
    vods.single.status = VodPlaybackStatus.playing;
    await tester.pump();
  }

  testWidgets('rewound, the channel\'s chat replays that moment', (
    tester,
  ) async {
    final (rewind, _) = await pump(tester);
    expect(find.byType(VodChatReplay), findsNothing);
    expect(find.text('Watching on delay'), findsNothing);

    await rewindNow(tester, rewind);

    expect(find.byType(VodChatReplay), findsOneWidget);
    expect(find.text('Watching on delay'), findsOneWidget);
    expect(find.byType(ChatBottomBar), findsOneWidget);

    await tester.tap(find.text('Back to live'));
    await tester.pump();
    expect(rewind.mode, RewindMode.returning);

    live.paused = false;
    await tester.pump();
    expect(find.byType(VodChatReplay), findsNothing);
    expect(find.text('Watching on delay'), findsNothing);
    rewind.dispose();
  });

  testWidgets('another channel\'s chat stays live', (tester) async {
    final (rewind, _) = await pump(tester, channel: 'other');

    await rewindNow(tester, rewind);

    expect(find.byType(VodChatReplay), findsNothing);
    expect(find.text('Watching on delay'), findsNothing);
    rewind.dispose();
  });
}
