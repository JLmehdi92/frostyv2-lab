import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mobx/mobx.dart' show ObservableList;
import 'package:mocktail/mocktail.dart';
import 'package:onset/apis/twitch_community_service.dart';
import 'package:onset/apis/twitch_points_service.dart';
import 'package:onset/apis/twitch_viewer_actions_service.dart';
import 'package:onset/apis/twitch_watch_streak_service.dart';
import 'package:onset/models/community_points.dart';
import 'package:onset/models/emotes.dart';
import 'package:onset/models/resub_notification.dart';
import 'package:onset/screens/channel/channel_top_overlays.dart';
import 'package:onset/screens/channel/chat/emote_menu/emote_menu_section.dart';
import 'package:onset/screens/channel/chat/stores/chat_assets_store.dart';
import 'package:onset/screens/channel/chat/stores/chat_store.dart';
import 'package:onset/screens/channel/chat/stores/chat_tabs_store.dart';
import 'package:onset/screens/channel/chat/widgets/resub_share_card.dart';
import 'package:onset/screens/channel/stores/channel_events_store.dart';
import 'package:onset/screens/settings/stores/settings_store.dart';
import 'package:onset/services/hermes_client.dart';
import 'package:provider/provider.dart';

import '../../../../helpers/chat_store_harness.dart';
import '../../../../helpers/l10n.dart';

class MockPointsService extends Mock implements TwitchPointsService {}

class MockHermesClient extends Mock implements HermesClient {}

class MockWatchStreakService extends Mock implements TwitchWatchStreakService {}

class MockViewerActions extends Mock implements TwitchViewerActionsService {}

class MockCommunity extends Mock implements TwitchCommunityService {}

class MockChatTabsStore extends Mock implements ChatTabsStore {}

const _kappa = Emote(
  name: 'Kappa',
  zeroWidth: false,
  url: 'https://static-cdn.jtvnw.net/emoticons/v2/25/3.0',
  type: EmoteType.twitchGlobal,
);

void main() {
  late MockPointsService points;
  late MockWatchStreakService streaks;
  late MockViewerActions actions;
  late MockCommunity community;
  late MockChatTabsStore tabs;
  late SettingsStore settings;

  setUp(() {
    points = MockPointsService();
    streaks = MockWatchStreakService();
    actions = MockViewerActions();
    community = MockCommunity();
    tabs = MockChatTabsStore();
    settings = SettingsStore.fromJson({});
    when(() => tabs.showTabBar).thenReturn(false);
    when(
      () => points.fetchContext(
        userLogin: any(named: 'userLogin'),
        authToken: any(named: 'authToken'),
      ),
    ).thenAnswer((_) async => const CommunityPointsContext(balance: 1200));
    when(
      () => streaks.getWatchStreak(
        channelId: any(named: 'channelId'),
        authToken: any(named: 'authToken'),
      ),
    ).thenAnswer((_) async => null);
    when(
      () => actions.shareResub(
        channelLogin: any(named: 'channelLogin'),
        tokenId: any(named: 'tokenId'),
        message: any(named: 'message'),
        authToken: any(named: 'authToken'),
      ),
    ).thenAnswer((_) async => ViewerActionOutcome.done);
  });

  Future<ChannelEventsStore> events(
    WidgetTester tester,
    ResubNotification? resub,
  ) async {
    when(
      () => community.getResubNotification(
        channelId: any(named: 'channelId'),
        authToken: any(named: 'authToken'),
      ),
    ).thenAnswer((_) async => resub);
    final store = ChannelEventsStore(
      channelId: '42',
      channelLogin: 'streamer',
      channelName: 'Streamer',
      client: MockHermesClient(),
      pointsService: points,
      watchStreakService: streaks,
      viewerActionsService: actions,
      communityService: community,
      tokenProvider: () async => 'tok',
    );
    await store.refreshWatchStreak();
    await tester.runAsync(pumpEventQueue);
    return store;
  }

  Widget chat(
    ChannelEventsStore store, {
    ChatStore? chatStore,
    double? width,
    FocusNode? focus,
  }) => Align(
    alignment: Alignment.topRight,
    child: SizedBox(
      width: width,
      height: 420,
      child: Stack(
        children: [
          const SizedBox.expand(),
          ChannelChatTopOverlay(
            settingsStore: settings,
            chatTabsStore: tabs,
            bottomBarHeight: 56,
            chatInputFocus: focus,
            resubShare: ResubShareBanner(events: store, chatStore: chatStore),
          ),
          if (focus != null)
            Align(
              alignment: Alignment.bottomCenter,
              child: TextField(focusNode: focus),
            ),
        ],
      ),
    ),
  );

  Future<void> pumpAt(
    WidgetTester tester,
    Widget child, {
    Size size = const Size(360, 740),
    double textScale = 1,
  }) async {
    tester.view
      ..physicalSize = size
      ..devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      Provider<SettingsStore>.value(
        value: settings,
        child: MaterialApp(
          builder: (context, child) => MediaQuery(
            data: MediaQuery.of(
              context,
            ).copyWith(textScaler: TextScaler.linear(textScale)),
            child: child!,
          ),
          home: Scaffold(body: child),
        ),
      ),
    );
    await tester.pumpAndSettle();
  }

  testWidgets('a shareable resub shows above chat', (tester) async {
    final store = await events(
      tester,
      const ResubNotification(months: 14, tokenId: 't-1'),
    );
    await pumpAt(tester, chat(store));

    expect(find.text('Share your 14-month sub'), findsOneWidget);
    expect(find.byKey(ResubShareBanner.shareKey), findsOneWidget);
    expect(
      tester.getSize(find.byKey(ResubShareBanner.shareKey)).height,
      greaterThanOrEqualTo(44),
    );
    expect(find.byTooltip('Hide'), findsOneWidget);
  });

  testWidgets('nothing without a shareable resub', (tester) async {
    final store = await events(tester, null);
    await pumpAt(tester, chat(store));

    expect(find.byKey(ResubShareBanner.shareKey), findsNothing);
  });

  testWidgets('nothing while community highlights are off', (tester) async {
    settings.showCommunityHighlights = false;
    final store = await events(
      tester,
      const ResubNotification(months: 14, tokenId: 't-1'),
    );
    await pumpAt(tester, chat(store));

    expect(find.byKey(ResubShareBanner.shareKey), findsNothing);
  });

  testWidgets('hidden while typing, back once the input closes', (
    tester,
  ) async {
    final focus = FocusNode();
    addTearDown(focus.dispose);
    final store = await events(
      tester,
      const ResubNotification(months: 14, tokenId: 't-1'),
    );
    await pumpAt(tester, chat(store, focus: focus));
    expect(find.byKey(ResubShareBanner.shareKey), findsOneWidget);

    focus.requestFocus();
    await tester.pumpAndSettle();
    expect(find.byKey(ResubShareBanner.shareKey), findsNothing);

    focus.unfocus();
    await tester.pumpAndSettle();
    expect(find.byKey(ResubShareBanner.shareKey), findsOneWidget);
  });

  testWidgets('closing hides it for the session, the resub stays '
      'shareable', (tester) async {
    final store = await events(
      tester,
      const ResubNotification(months: 14, tokenId: 't-1'),
    );
    await pumpAt(tester, chat(store));

    await tester.tap(find.byKey(ResubShareBanner.dismissKey));
    await tester.pumpAndSettle();

    expect(find.byKey(ResubShareBanner.shareKey), findsNothing);
    expect(store.canShareResub, isTrue);
    await pumpAt(tester, const SizedBox());
    await pumpAt(tester, chat(store));
    expect(find.byKey(ResubShareBanner.shareKey), findsNothing);
  });

  testWidgets('share opens the dialog, and a share takes the banner away', (
    tester,
  ) async {
    final store = await events(
      tester,
      const ResubNotification(months: 14, tokenId: 't-1'),
    );
    await pumpAt(tester, chat(store));

    await tester.tap(find.byKey(ResubShareBanner.shareKey));
    await tester.pumpAndSettle();
    expect(find.byType(ResubShareDialog), findsOneWidget);
    when(
      () => community.getResubNotification(
        channelId: any(named: 'channelId'),
        authToken: any(named: 'authToken'),
      ),
    ).thenAnswer((_) async => null);

    await tester.enterText(find.byKey(ResubShareDialog.messageKey), 'Hi');
    await tester.tap(find.byKey(ResubShareDialog.sendKey));
    await tester.pumpAndSettle();

    verify(
      () => actions.shareResub(
        channelLogin: 'streamer',
        tokenId: 't-1',
        message: 'Hi',
        authToken: 'tok',
      ),
    ).called(1);
    expect(find.text('Your sub was shared in chat.'), findsOneWidget);
    expect(find.byKey(ResubShareBanner.shareKey), findsNothing);
  });

  testWidgets('the emote button puts an emote in the message', (tester) async {
    final chatStore = createTestChatStore(
      settings: settings
        ..showRecentMessages = false
        ..autoSyncChatDelay = false
        ..chatDelay = 0,
      sockets: [],
    );
    final assets = chatStore.assetsStore;
    when(() => assets.recentEmotes).thenReturn(ObservableList<Emote>());
    when(() => assets.userEmoteToObject).thenReturn({'Kappa': _kappa});
    when(() => assets.userEmoteSectionToEmotes).thenReturn({
      UserEmoteSection.global: [_kappa],
    });
    final store = await events(
      tester,
      const ResubNotification(months: 14, tokenId: 't-1'),
    );
    await pumpAt(tester, chat(store, chatStore: chatStore));

    await tester.tap(find.byKey(ResubShareBanner.shareKey));
    await tester.pumpAndSettle();
    await tester.enterText(find.byKey(ResubShareDialog.messageKey), 'GG');
    expect(find.byType(EmoteCell), findsNothing);
    await tester.tap(find.byKey(ResubShareDialog.emotesKey));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    await tester.tap(find.byType(EmoteCell));
    await tester.pump();

    expect(find.text('GG Kappa '), findsOneWidget);
    await tester.tap(find.byKey(ResubShareDialog.sendKey));
    await tester.pumpAndSettle();
    verify(
      () => actions.shareResub(
        channelLogin: 'streamer',
        tokenId: 't-1',
        message: 'GG Kappa ',
        authToken: 'tok',
      ),
    ).called(1);

    chatStore.dispose();
    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(seconds: 30));
  });

  for (final (name, size, width) in [
    ('a 360 px phone', const Size(360, 740), 360.0),
    ('a tablet in landscape', const Size(1280, 854), 320.0),
  ]) {
    testWidgets('fits $name at twice the text', (tester) async {
      final store = await events(
        tester,
        const ResubNotification(months: 14, tokenId: 't-1'),
      );
      await pumpAt(tester, chat(store, width: width), size: size, textScale: 2);

      expect(tester.takeException(), isNull);
      expect(find.byKey(ResubShareBanner.shareKey), findsOneWidget);
    });
  }

  for (final locale in sweepLocales) {
    for (final (name, size) in frenchScreenSizes) {
      for (final scale in frenchTextScales) {
        testWidgets('the banner and its dialog at $name ×$scale'
            '${sweepName(locale)}', (tester) async {
          final store = await events(
            tester,
            const ResubNotification(months: 12, tokenId: 't-1'),
          );
          final width = size.width > size.height ? 256.0 : size.width;
          await pumpLocalized(
            tester,
            Scaffold(body: chat(store, width: width)),
            locale: locale,
            size: size,
            textScale: scale,
            wrap: (app) =>
                Provider<SettingsStore>.value(value: settings, child: app),
          );
          await tester.pumpAndSettle();
          expect(find.byKey(ResubShareBanner.shareKey), findsOneWidget);
          await expectFrenchThroughout(tester, '$name ×$scale, banner');

          await tester.tap(find.byKey(ResubShareBanner.shareKey));
          await tester.pumpAndSettle();
          await expectFrenchThroughout(tester, '$name ×$scale, dialog');
        });
      }
    }
  }
}
