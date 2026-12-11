import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mobx/mobx.dart' show ReactionDisposer, reaction;
import 'package:mocktail/mocktail.dart';
import 'package:onset/models/irc.dart';
import 'package:onset/screens/channel/chat/chat_commands.dart';
import 'package:onset/screens/channel/chat/stores/chat_store.dart';
import 'package:onset/screens/channel/chat/widgets/chat_message.dart';
import 'package:onset/screens/channel/chat/widgets/moderation_swipe.dart';
import 'package:onset/screens/settings/stores/settings_store.dart';

import '../../../../helpers/chat_message_harness.dart';
import '../../../../helpers/chat_store_harness.dart' hide MockChatAssetsStore;
import '../../../../helpers/l10n.dart';

const _target =
    '@badge-info=;badges=;color=#00FF00;display-name=Ana;emotes=;'
    'id=msg-1;mod=0;room-id=12345;user-id=55555 '
    ':ana!ana@ana.tmi.twitch.tv PRIVMSG #channel :buy cheap viewers';

const _waiting =
    '@badge-info=;badges=;color=#00FF00;display-name=Bob;emotes=;'
    'id=msg-2;mod=0;room-id=12345;user-id=66666 '
    ':bob!bob@bob.tmi.twitch.tv PRIVMSG #channel :waiting line';

void main() {
  setUpAll(() => registerFallbackValue(const DeleteMessageCommand('x')));

  Future<void> dragAndDrop(
    WidgetTester tester,
    void Function(SettingsStore settings, ValueNotifier<bool> present) drop,
  ) async {
    final chat = createTestChatStore(
      settings: SettingsStore.fromJson({})
        ..showRecentMessages = false
        ..autoSyncChatDelay = false
        ..chatDelay = 0,
      sockets: [],
    );
    final settings = SettingsStore.fromJson({});
    final rows = fakeChatStore(settings: settings);
    when(() => rows.canModerate).thenReturn(true);
    when(
      () => rows.moderate(
        any(),
        userId: any(named: 'userId'),
        messageId: any(named: 'messageId'),
        sayInChat: any(named: 'sayInChat'),
      ),
    ).thenAnswer((_) async => (ok: true, message: 'Message deleted.'));
    final present = ValueNotifier(true);
    final target = IRCMessage.fromString(_target);
    await pumpLocalized(
      tester,
      Scaffold(
        body: Column(
          children: [
            ValueListenableBuilder<bool>(
              valueListenable: present,
              builder: (context, shown, _) => shown
                  ? ChatMessage(
                      ircMessage: target,
                      chatStore: rows,
                      onScrollHold: chat.holdScroll,
                    )
                  : const SizedBox.shrink(),
            ),
            Expanded(
              child: _SyncList(chat: chat, rows: rows),
            ),
          ],
        ),
      ),
      locale: en,
    );
    await tester.pump();
    expect(find.byType(ModerationSwipe), findsOneWidget);

    final gesture = await tester.startGesture(
      tester.getCenter(find.byType(ModerationSwipe)),
    );
    for (var i = 0; i < 3; i++) {
      await gesture.moveBy(const Offset(-20, 0));
      await tester.pump();
    }
    chat.messageBuffer.add(IRCMessage.fromString(_waiting));
    chat.addMessages();
    await tester.pump();
    expect(
      find.textContaining('waiting line', findRichText: true),
      findsNothing,
    );

    drop(settings, present);
    await tester.pump();
    expect(tester.takeException(), isNull);
    await tester.pump();
    expect(
      find.textContaining('waiting line', findRichText: true),
      findsOneWidget,
    );
    expect(chat.messageBuffer, isEmpty);

    await gesture.up();
    await tester.pumpAndSettle();
    chat.dispose();
    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(seconds: 30));
  }

  testWidgets(
    'a swiped row removed mid-drag lets the waiting lines in, with no '
    'framework error',
    (tester) => dragAndDrop(tester, (_, present) => present.value = false),
  );

  testWidgets(
    'swipes turned off mid-drag let the waiting lines in, with no framework '
    'error',
    (tester) =>
        dragAndDrop(tester, (settings, _) => settings.swipeToModerate = false),
  );
}

class _SyncList extends StatefulWidget {
  const _SyncList({required this.chat, required this.rows});

  final ChatStore chat;
  final ChatStore rows;

  @override
  State<_SyncList> createState() => _SyncListState();
}

class _SyncListState extends State<_SyncList> {
  late final ReactionDisposer _watch;

  @override
  void initState() {
    super.initState();
    _watch = reaction(
      (_) => widget.chat.messages.length,
      (_) => setState(() {}),
      onError: (error, _) =>
          FlutterError.reportError(FlutterErrorDetails(exception: error)),
    );
  }

  @override
  void dispose() {
    _watch();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => ListView(
    children: [
      for (final message in widget.chat.messages)
        ChatMessage(
          key: ObjectKey(message),
          ircMessage: message,
          chatStore: widget.rows,
        ),
    ],
  );
}
