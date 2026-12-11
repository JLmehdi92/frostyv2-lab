import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mobx/mobx.dart' show ObservableList;
import 'package:mocktail/mocktail.dart';
import 'package:onset/models/irc.dart';
import 'package:onset/screens/channel/chat/widgets/chat_message.dart';
import 'package:onset/screens/channel/chat/widgets/moderation_swipe.dart';
import 'package:onset/screens/channel/chat/widgets/reply_thread.dart';

import '../../../../helpers/chat_message_harness.dart';
import '../../../../helpers/l10n.dart';

String _line({
  required String id,
  required String login,
  required String userId,
  required String text,
  required String replyTo,
}) =>
    '@badge-info=;badges=;color=#00FF00;display-name=$login;emotes=;'
    'id=$id;mod=0;room-id=12345;user-id=$userId;$replyTo '
    ':$login!$login@$login.tmi.twitch.tv PRIVMSG #channel :$text';

String _replyTo(String id, String login, String body) =>
    'reply-parent-msg-id=$id;reply-parent-display-name=$login;'
    'reply-parent-user-login=$login;reply-parent-msg-body=$body';

void main() {
  final parent = IRCMessage.fromString(
    _line(
      id: 'p',
      login: 'ana',
      userId: '55555',
      text: 'parent line',
      replyTo: _replyTo('x', 'zed', 'first'),
    ),
  );
  final reply = IRCMessage.fromString(
    _line(
      id: 'r',
      login: 'bob',
      userId: '66666',
      text: 'reply line',
      replyTo: _replyTo('p', 'ana', 'parent'),
    ),
  );

  Future<void> open(WidgetTester tester) async {
    final store = fakeChatStore();
    when(() => store.canModerate).thenReturn(true);
    when(() => store.messages).thenReturn(ObservableList.of([parent, reply]));
    await pumpLocalized(
      tester,
      Scaffold(
        body: ReplyThread(selectedMessage: reply, chatStore: store),
      ),
      locale: en,
    );
    await tester.pump();
  }

  Finder row(IRCMessage message) => find.byWidgetPredicate(
    (widget) => widget is ChatMessage && identical(widget.ircMessage, message),
  );

  testWidgets('the parent row has no swipe, and keeps its place', (
    tester,
  ) async {
    await open(tester);
    expect(row(parent), findsOneWidget);
    expect(row(reply), findsOneWidget);
    expect(find.byType(ModerationSwipe), findsNothing);
    expect(
      find.descendant(
        of: row(parent),
        matching: find.byIcon(Icons.subdirectory_arrow_right_rounded),
      ),
      findsNothing,
    );
    expect(
      find.descendant(
        of: row(reply),
        matching: find.byIcon(Icons.subdirectory_arrow_right_rounded),
      ),
      findsOneWidget,
    );
  });

  testWidgets('a long press in the thread offers Delete, never Ban nor the '
      'timeouts', (tester) async {
    await open(tester);
    await tester.longPress(row(parent));
    await tester.pumpAndSettle();
    expect(find.text('Delete message'), findsOneWidget);
    expect(find.byKey(const ValueKey('ban-user')), findsNothing);
    expect(find.text('TIMEOUT'), findsNothing);
  });
}
