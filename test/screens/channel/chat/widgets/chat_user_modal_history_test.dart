import 'dart:async';

import 'package:dio/dio.dart' show CancelToken;
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:intl/intl.dart';
import 'package:mobx/mobx.dart' show Observable, ObservableList, runInAction;
import 'package:mocktail/mocktail.dart';
import 'package:onset/apis/twitch_api.dart';
import 'package:onset/apis/twitch_mod_logs_service.dart';
import 'package:onset/apis/twitch_tv_session_interceptor.dart';
import 'package:onset/l10n/l10n.dart';
import 'package:onset/models/irc.dart';
import 'package:onset/models/twitch_tv_session.dart';
import 'package:onset/models/user.dart';
import 'package:onset/screens/channel/chat/widgets/chat_message.dart';
import 'package:onset/screens/channel/chat/widgets/chat_user_modal.dart';
import 'package:onset/screens/settings/stores/auth_store.dart';
import 'package:onset/screens/settings/stores/settings_store.dart';
import 'package:onset/screens/settings/stores/twitch_tv_session_store.dart';
import 'package:onset/screens/settings/stores/user_store.dart';
import 'package:onset/theme.dart';
import 'package:onset/widgets/sheet/onset_panel.dart';
import 'package:provider/provider.dart';

import '../../../../fixtures/mod_logs_payloads.dart';
import '../../../../helpers/chat_message_harness.dart';

class _MockAuthStore extends Mock implements AuthStore {}

class _MockUserStore extends Mock implements UserStore {}

class _MockTwitchApi extends Mock implements TwitchApi {}

class _MockModLogs extends Mock implements TwitchModLogsService {}

class _MockTvSession extends Mock implements TwitchTvSessionStore {}

const _credentials = TwitchTvCredentials(
  session: TwitchTvSession(
    accessToken: 'tv-token',
    userId: '1',
    deviceId: 'device-1',
  ),
  clientSessionId: 'session-1',
);

ModMessageHistoryPage _page(
  int count, {
  required int from,
  String? cursor,
  bool hasMore = true,
}) => TwitchModLogsService.parsePage(
  modLogsPage(
    [
      for (var i = 0; i < count; i++)
        modLogsChatNode(
          id: 'h-${from + i}',
          sentAt: DateTime.utc(
            2026,
            11,
            3,
            12,
          ).subtract(Duration(minutes: from + i)).toIso8601String(),
          text: 'old message ${from + i}',
          fragments: [
            {'text': 'old message ${from + i}', 'content': null},
          ],
        ),
    ],
    cursor: cursor,
    hasNextPage: hasMore,
  ),
)!;

void main() {
  late MockChatStore store;
  late Observable<ObservableList<IRCMessage>> live;
  late _MockTwitchApi api;
  late _MockModLogs logs;
  late _MockTvSession session;

  setUpAll(() => registerFallbackValue(_credentials));

  setUp(() {
    api = _MockTwitchApi();
    when(() => api.getUser(id: any(named: 'id'))).thenAnswer(
      (_) async => UserTwitch(
        '33',
        'troll',
        'Troll',
        '',
        createdAt: DateTime(2019, 3, 4, 12),
      ),
    );
    when(
      () => api.getFollowedAt(
        broadcasterId: any(named: 'broadcasterId'),
        userId: any(named: 'userId'),
      ),
    ).thenAnswer((_) async => DateTime(2023, 1, 12, 12));

    final auth = _MockAuthStore();
    final user = _MockUserStore();
    when(() => auth.isLoggedIn).thenReturn(true);
    when(() => auth.user).thenReturn(user);
    when(
      () => user.details,
    ).thenReturn(const UserTwitch('1', 'mod', 'Mod', ''));

    store = fakeChatStore(
      settings: SettingsStore.fromJson({
        'mutedWords': ['muted words'],
      }),
    );
    when(() => store.auth).thenReturn(auth);
    when(() => store.twitchApi).thenReturn(api);
    when(() => store.whispers).thenReturn(null);
    when(() => store.canModerate).thenReturn(true);
    when(() => store.textController).thenReturn(TextEditingController());
    live = Observable(
      ObservableList.of([
        IRCMessage.fromString(
          '@display-name=Troll;user-id=33;id=a :troll!troll@troll.tmi.twitch.tv '
          'PRIVMSG #channel :clip that',
        ),
      ]),
    );
    when(() => store.messages).thenAnswer((_) => live.value);

    logs = _MockModLogs();
    session = _MockTvSession();
    when(() => session.credentials).thenReturn(_credentials);
  });

  void answer(Future<ModMessageHistoryPage?> Function(String? cursor) page) =>
      when(
        () => logs.messagesBySender(
          channelId: any(named: 'channelId'),
          senderId: any(named: 'senderId'),
          credentials: any(named: 'credentials'),
          cursor: any(named: 'cursor'),
          cancelToken: any(named: 'cancelToken'),
          onRejected: any(named: 'onRejected'),
        ),
      ).thenAnswer(
        (invocation) => page(invocation.namedArguments[#cursor] as String?),
      );

  List<String?> askedCursors() => verify(
    () => logs.messagesBySender(
      channelId: '12345',
      senderId: '33',
      credentials: _credentials,
      cursor: captureAny(named: 'cursor'),
      cancelToken: any(named: 'cancelToken'),
      onRejected: any(named: 'onRejected'),
    ),
  ).captured.cast<String?>();

  Future<void> open(
    WidgetTester tester,
    Size size, {
    Rect? anchor,
    Locale? locale,
  }) async {
    tester.view.physicalSize = size;
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    late BuildContext inside;
    const themes = OnsetThemes(colorSchemeSeed: OnsetTokens.accent);
    await tester.pumpWidget(
      MultiProvider(
        providers: [
          Provider<TwitchApi>.value(value: api),
          Provider<TwitchModLogsService>.value(value: logs),
          Provider<TwitchTvSessionStore>.value(value: session),
        ],
        child: MaterialApp(
          locale: locale,
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          theme: themes.dark,
          home: Scaffold(
            body: Row(
              children: [
                const Expanded(child: SizedBox.expand()),
                SizedBox(
                  width: size.width > size.height ? 400 : size.width,
                  child: PanelRegion(
                    child: Builder(
                      builder: (context) {
                        inside = context;
                        return const SizedBox.expand();
                      },
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
    showChatUserCard(
      inside,
      chatStore: store,
      username: 'troll',
      userId: '33',
      displayName: 'Troll',
      anchor: anchor,
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
  }

  testWidgets('a moderator sees the history, lazily, newest at the bottom', (
    tester,
  ) async {
    answer((cursor) async => _page(50, from: 0, cursor: 'c1'));
    await open(tester, const Size(390, 844));

    expect(tester.takeException(), isNull);
    expect(find.text('MESSAGE HISTORY'), findsOneWidget);
    expect(find.text('RECENT MESSAGES'), findsNothing);
    expect(find.textContaining('old message 0'), findsOneWidget);
    expect(find.textContaining('clip that'), findsOneWidget);
    expect(
      tester.getCenter(find.textContaining('clip that')).dy,
      greaterThan(tester.getCenter(find.textContaining('old message 0')).dy),
    );
    final built = find.byType(ChatMessage).evaluate().length;
    expect(built, greaterThan(0));
    expect(built, lessThan(50));
    expect(
      tester.getCenter(find.textContaining('old message 0')).dy,
      greaterThan(tester.getCenter(find.textContaining('old message 1')).dy),
    );
    expect(askedCursors(), [null]);
  });

  testWidgets('scrolling to the oldest loads the next page, once, then the '
      'quiet end', (tester) async {
    final second = Completer<ModMessageHistoryPage?>();
    answer(
      (cursor) => cursor == null
          ? Future.value(_page(50, from: 0, cursor: 'c1'))
          : second.future,
    );
    await open(tester, const Size(390, 844));

    for (var i = 0; i < 30; i++) {
      await tester.drag(find.byType(ListView), const Offset(0, 300));
      await tester.pump(const Duration(milliseconds: 500));
    }
    expect(find.bySemanticsLabel('Loading older messages'), findsOneWidget);
    expect(find.byType(CircularProgressIndicator), findsOneWidget);
    await tester.pump();
    expect(askedCursors(), [null, 'c1']);

    second.complete(_page(3, from: 50, cursor: 'c2', hasMore: false));
    await tester.pump();
    for (var i = 0; i < 5; i++) {
      await tester.drag(find.byType(ListView), const Offset(0, 300));
      await tester.pump(const Duration(milliseconds: 500));
    }
    expect(tester.takeException(), isNull);
    expect(find.textContaining('old message 52'), findsOneWidget);
    expect(find.text('No older messages'), findsOneWidget);
    expect(find.byType(CircularProgressIndicator), findsNothing);
    verifyNever(
      () => logs.messagesBySender(
        channelId: any(named: 'channelId'),
        senderId: any(named: 'senderId'),
        credentials: any(named: 'credentials'),
        cursor: 'c2',
        cancelToken: any(named: 'cancelToken'),
        onRejected: any(named: 'onRejected'),
      ),
    );
  });

  testWidgets('the recent messages show at once, the loader above them, '
      'then the history', (tester) async {
    final first = Completer<ModMessageHistoryPage?>();
    answer((cursor) => first.future);
    await open(tester, const Size(390, 844));

    expect(find.text('MESSAGE HISTORY'), findsOneWidget);
    expect(find.byType(CircularProgressIndicator), findsOneWidget);
    expect(find.textContaining('clip that'), findsOneWidget);
    expect(
      tester.getCenter(find.byType(CircularProgressIndicator)).dy,
      lessThan(tester.getCenter(find.textContaining('clip that')).dy),
    );

    first.complete(_page(2, from: 0, hasMore: false));
    await tester.pump();
    await tester.pump();
    expect(find.byType(CircularProgressIndicator), findsNothing);
    expect(find.textContaining('old message 1'), findsOneWidget);
    expect(find.textContaining('clip that'), findsOneWidget);
    expect(find.text('MESSAGE HISTORY'), findsOneWidget);
    expect(find.text('No older messages'), findsOneWidget);
  });

  testWidgets('a refused history falls back to the recent messages', (
    tester,
  ) async {
    answer((cursor) async => null);
    await open(tester, const Size(390, 844));

    expect(tester.takeException(), isNull);
    expect(find.text('RECENT MESSAGES'), findsOneWidget);
    expect(find.text('MESSAGE HISTORY'), findsNothing);
    expect(find.textContaining('clip that'), findsOneWidget);
  });

  testWidgets('the date shows where the day changes, the time on each row', (
    tester,
  ) async {
    live.value = ObservableList();
    final days = [DateTime.utc(2026, 11, 3, 12), DateTime.utc(2026, 11, 2, 12)];
    answer(
      (cursor) async => TwitchModLogsService.parsePage(
        modLogsPage([
          for (final (index, day) in [...days, days.last].indexed)
            modLogsChatNode(
              id: 'd-$index',
              sentAt: day.subtract(Duration(minutes: index)).toIso8601String(),
            ),
        ], hasNextPage: false),
      ),
    );
    await open(tester, const Size(390, 844));

    final dates = DateFormat.yMMMd('en_US');
    final times = DateFormat.jm('en_US');
    for (final day in days) {
      expect(find.text(dates.format(day.toLocal())), findsOneWidget);
    }
    expect(find.textContaining('2026'), findsNWidgets(2));
    expect(find.text(times.format(days.first.toLocal())), findsOneWidget);
    expect(
      find.text(
        times.format(days.last.subtract(const Duration(minutes: 2)).toLocal()),
      ),
      findsOneWidget,
    );
    expect(
      tester.getCenter(find.text(dates.format(days.first.toLocal()))).dy,
      greaterThan(
        tester.getCenter(find.text(dates.format(days.last.toLocal()))).dy,
      ),
    );
  });

  testWidgets('with the chat’s own timestamps on, the day but no second time', (
    tester,
  ) async {
    store.settings.timestampType = TimestampType.twentyFour;
    live.value = ObservableList();
    final sent = DateTime.utc(2026, 11, 3, 12);
    answer(
      (cursor) async => TwitchModLogsService.parsePage(
        modLogsPage([
          modLogsChatNode(sentAt: sent.toIso8601String()),
        ], hasNextPage: false),
      ),
    );
    await open(tester, const Size(390, 844));

    expect(
      find.text(DateFormat.yMMMd('en_US').format(sent.toLocal())),
      findsOneWidget,
    );
    expect(
      find.text(DateFormat.jm('en_US').format(sent.toLocal())),
      findsNothing,
    );
    expect(
      find.textContaining(
        DateFormat.Hm().format(sent.toLocal()),
        findRichText: true,
      ),
      findsOneWidget,
    );
  });

  testWidgets('with times on the card off, no time and no date, and turning '
      'them back on shows both', (tester) async {
    store.settings.showUserCardTimes = false;
    live.value = ObservableList();
    final days = [DateTime.utc(2026, 11, 3, 12), DateTime.utc(2026, 11, 2, 12)];
    answer(
      (cursor) async => TwitchModLogsService.parsePage(
        modLogsPage([
          for (final (index, day) in days.indexed)
            modLogsChatNode(id: 'o-$index', sentAt: day.toIso8601String()),
        ], hasNextPage: false),
      ),
    );
    await open(tester, const Size(390, 844));

    final dates = DateFormat.yMMMd('en_US');
    final times = DateFormat.jm('en_US');
    expect(tester.takeException(), isNull);
    expect(find.text('MESSAGE HISTORY'), findsOneWidget);
    expect(find.textContaining('hello', findRichText: true), findsNWidgets(2));
    expect(find.textContaining('2026'), findsNothing);
    for (final day in days) {
      expect(find.text(dates.format(day.toLocal())), findsNothing);
      expect(find.text(times.format(day.toLocal())), findsNothing);
    }

    store.settings.showUserCardTimes = true;
    await tester.pump();
    for (final day in days) {
      expect(find.text(dates.format(day.toLocal())), findsOneWidget);
    }
    expect(find.text(times.format(days.first.toLocal())), findsNWidgets(2));
  });

  testWidgets('a paused chat’s newer history lines sort among the shown ones, '
      'newest at the bottom, one date per day', (tester) async {
    final today = DateTime.utc(2026, 11, 3, 12);
    final yesterday = DateTime.utc(2026, 11, 2, 12);
    live.value = ObservableList.of([
      IRCMessage.fromString(
        '@display-name=Troll;user-id=33;id=a;'
        'tmi-sent-ts=${yesterday.millisecondsSinceEpoch} '
        ':troll!troll@troll.tmi.twitch.tv PRIVMSG #channel :clip that',
      ),
    ]);
    answer(
      (cursor) async => TwitchModLogsService.parsePage(
        modLogsPage([
          modLogsChatNode(
            id: 'new',
            sentAt: today.toIso8601String(),
            text: 'newest line',
            fragments: [
              {'text': 'newest line', 'content': null},
            ],
          ),
          modLogsChatNode(
            id: 'old',
            sentAt: yesterday
                .subtract(const Duration(hours: 1))
                .toIso8601String(),
            text: 'oldest line',
            fragments: [
              {'text': 'oldest line', 'content': null},
            ],
          ),
        ], hasNextPage: false),
      ),
    );
    await open(tester, const Size(390, 844));

    double y(String text) => tester.getCenter(find.textContaining(text)).dy;
    expect(y('newest line'), greaterThan(y('clip that')));
    expect(y('clip that'), greaterThan(y('oldest line')));
    final dates = DateFormat.yMMMd('en_US');
    expect(find.text(dates.format(today.toLocal())), findsOneWidget);
    expect(find.text(dates.format(yesterday.toLocal())), findsOneWidget);
  });

  testWidgets('in French, the day and a 24-hour time', (tester) async {
    await initializeDateFormatting('fr');
    live.value = ObservableList();
    answer(
      (cursor) async => TwitchModLogsService.parsePage(
        modLogsPage([
          modLogsChatNode(
            sentAt: DateTime.utc(2026, 11, 3, 12).toIso8601String(),
          ),
        ], hasNextPage: false),
      ),
    );
    await open(tester, const Size(390, 844), locale: const Locale('fr'));

    expect(find.text('3 nov. 2026'), findsOneWidget);
    expect(find.textContaining(RegExp(r'^[0-9]{2}:[0-9]{2}$')), findsOneWidget);
  });

  testWidgets('an empty history and no recent message says so', (tester) async {
    live.value = ObservableList();
    answer((cursor) async => _page(0, from: 0, hasMore: false));
    await open(tester, const Size(390, 844));
    expect(find.text('No messages in this channel'), findsOneWidget);
  });

  testWidgets('an empty history still shows the recent messages', (
    tester,
  ) async {
    answer((cursor) async => _page(0, from: 0, hasMore: false));
    await open(tester, const Size(390, 844));
    expect(find.text('No messages in this channel'), findsNothing);
    expect(find.textContaining('clip that'), findsOneWidget);
  });

  testWidgets('a timeout after opening greys the shown lines, and a new '
      'message appears', (tester) async {
    answer((cursor) async => _page(3, from: 0, hasMore: false));
    await open(tester, const Size(390, 844));
    expect(find.textContaining('Timed out'), findsNothing);

    IRCMessage.clearChat(
      messages: live.value,
      bufferedMessages: [],
      ircMessage: IRCMessage.fromString(
        '@ban-duration=600;target-user-id=33 :tmi.twitch.tv CLEARCHAT '
        '#channel :troll',
      ),
    );
    runInAction(() => live.value = ObservableList.of(live.value));
    await tester.pump();
    expect(find.text('Timed out for 10 minutes'), findsOneWidget);

    runInAction(
      () => live.value.add(
        IRCMessage.fromString(
          '@display-name=Troll;user-id=33;id=b :troll!troll@troll.tmi.twitch.tv '
          'PRIVMSG #channel :brand new',
        ),
      ),
    );
    await tester.pump();
    expect(find.textContaining('brand new'), findsOneWidget);
    expect(
      tester.getCenter(find.textContaining('brand new')).dy,
      greaterThan(tester.getCenter(find.textContaining('old message 0')).dy),
    );
  });

  testWidgets('a history line also in the live chat is shown once', (
    tester,
  ) async {
    live.value = ObservableList.of([
      IRCMessage.fromString(
        '@display-name=Troll;user-id=33;id=h-0 :troll!troll@troll.tmi.twitch.tv '
        'PRIVMSG #channel :old message 0',
      ),
    ]);
    answer((cursor) async => _page(2, from: 0, hasMore: false));
    await open(tester, const Size(390, 844));
    expect(find.textContaining('old message 0'), findsOneWidget);
    expect(find.textContaining('old message 1'), findsOneWidget);
  });

  testWidgets('muted words stay hidden in the history', (tester) async {
    answer(
      (cursor) async => TwitchModLogsService.parsePage(
        modLogsPage([
          modLogsChatNode(
            id: 'm-9',
            text: 'some muted words here',
            fragments: [
              {'text': 'some muted words here', 'content': null},
            ],
          ),
          modLogsChatNode(id: 'm-8'),
        ], hasNextPage: false),
      ),
    );
    await open(tester, const Size(390, 844));
    expect(find.textContaining('muted words'), findsNothing);
    expect(find.textContaining('hello'), findsOneWidget);
  });

  testWidgets('a rejected TV token is reported to the session', (tester) async {
    when(
      () => logs.messagesBySender(
        channelId: any(named: 'channelId'),
        senderId: any(named: 'senderId'),
        credentials: any(named: 'credentials'),
        cursor: any(named: 'cursor'),
        cancelToken: any(named: 'cancelToken'),
        onRejected: any(named: 'onRejected'),
      ),
    ).thenAnswer((invocation) async {
      (invocation.namedArguments[#onRejected] as void Function(String))(
        'tv-token',
      );
      return null;
    });
    await open(tester, const Size(390, 844));
    verify(() => session.markRejected('tv-token')).called(1);
  });

  testWidgets('closing the card cancels the request on its way', (
    tester,
  ) async {
    CancelToken? token;
    when(
      () => logs.messagesBySender(
        channelId: any(named: 'channelId'),
        senderId: any(named: 'senderId'),
        credentials: any(named: 'credentials'),
        cursor: any(named: 'cursor'),
        cancelToken: any(named: 'cancelToken'),
        onRejected: any(named: 'onRejected'),
      ),
    ).thenAnswer((invocation) {
      token = invocation.namedArguments[#cancelToken] as CancelToken?;
      return Completer<ModMessageHistoryPage?>().future;
    });
    await open(tester, const Size(390, 844));
    expect(token?.isCancelled, isFalse);
    Navigator.of(tester.element(find.byType(ChatUserModal))).pop();
    await tester.pumpAndSettle();
    expect(find.byType(ChatUserModal), findsNothing);
    expect(token?.isCancelled, isTrue);
  });

  testWidgets('not a moderator: the recent messages, nothing asked', (
    tester,
  ) async {
    when(() => store.canModerate).thenReturn(false);
    answer((cursor) async => _page(5, from: 0));
    await open(tester, const Size(390, 844));

    expect(find.text('RECENT MESSAGES'), findsOneWidget);
    expect(find.textContaining('clip that'), findsOneWidget);
    verifyNever(
      () => logs.messagesBySender(
        channelId: any(named: 'channelId'),
        senderId: any(named: 'senderId'),
        credentials: any(named: 'credentials'),
        cursor: any(named: 'cursor'),
        cancelToken: any(named: 'cancelToken'),
        onRejected: any(named: 'onRejected'),
      ),
    );
  });

  testWidgets('no Twitch TV session: the recent messages, nothing asked', (
    tester,
  ) async {
    when(() => session.credentials).thenReturn(null);
    answer((cursor) async => _page(5, from: 0));
    await open(tester, const Size(390, 844));

    expect(find.text('RECENT MESSAGES'), findsOneWidget);
    expect(find.textContaining('clip that'), findsOneWidget);
    verifyNever(
      () => logs.messagesBySender(
        channelId: any(named: 'channelId'),
        senderId: any(named: 'senderId'),
        credentials: any(named: 'credentials'),
        cursor: any(named: 'cursor'),
        cancelToken: any(named: 'cancelToken'),
        onRejected: any(named: 'onRejected'),
      ),
    );
  });

  for (final (name, size, anchor) in [
    ('narrow landscape phone', const Size(640, 320), null),
    ('landscape phone', const Size(844, 390), null),
    (
      'tablet panel',
      const Size(1280, 854),
      const Rect.fromLTWH(880, 600, 400, 26),
    ),
  ]) {
    testWidgets('$name: the history fits without overflow', (tester) async {
      answer((cursor) async => _page(50, from: 0, cursor: 'c1'));
      await open(tester, size, anchor: anchor);

      expect(tester.takeException(), isNull);
      expect(find.byType(ChatUserModal), findsOneWidget);
      expect(find.textContaining('old message'), findsWidgets);
      final built = find.byType(ChatMessage).evaluate().length;
      expect(built, lessThan(50));
      final outer = find.byType(SingleChildScrollView);
      if (outer.evaluate().isNotEmpty) {
        await tester.drag(outer.first, const Offset(0, -400));
        await tester.pump();
      }
      await tester.drag(find.byType(ListView).last, const Offset(0, 120));
      await tester.pump();
      expect(tester.takeException(), isNull);
    });
  }
}
