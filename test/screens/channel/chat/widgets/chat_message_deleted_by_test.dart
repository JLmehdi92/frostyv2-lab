import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:onset/models/irc.dart';
import 'package:onset/screens/channel/chat/widgets/chat_message.dart';

import '../../../../helpers/chat_message_harness.dart';
import '../../../../helpers/l10n.dart';

const _moderator = 'AnExtremelyLongModerator_';

IRCMessage _deleted({String? moderator}) =>
    IRCMessage.fromString(
        '@display-name=Fan;id=x1;user-id=5;tmi-sent-ts=1700000000000 '
        ':fan!fan@fan.tmi.twitch.tv PRIVMSG #channel :a message to delete',
      )
      ..command = Command.clearMessage
      ..moderator = moderator;

void main() {
  for (final (locale, label) in [
    (en, 'Deleted by $_moderator'),
    (fr, 'Supprimé par $_moderator'),
  ]) {
    for (final width in [240.0, 390.0, 1024.0]) {
      testWidgets(
        'the deleted-by label wraps without overflow at ${width.toInt()} '
        'px (${locale.languageCode})',
        (tester) async {
          await pumpLocalized(
            tester,
            Scaffold(
              body: ListView(
                children: [
                  ChatMessage(
                    ircMessage: _deleted(moderator: _moderator),
                    chatStore: fakeChatStore(),
                  ),
                ],
              ),
            ),
            locale: locale,
            size: Size(width, 600),
          );
          expect(tester.takeException(), isNull);
          final text = find.text(label);
          expect(text, findsOneWidget);
          expect(tester.getRect(text).right, lessThanOrEqualTo(width));
        },
      );
    }
  }

  testWidgets('without a moderator the label stays "Message deleted"', (
    tester,
  ) async {
    await pumpChatMessage(tester, _deleted(), fakeChatStore());
    expect(find.text('Message deleted'), findsOneWidget);
    expect(find.textContaining('Deleted by'), findsNothing);
  });

  for (final (name, line) in [
    (
      'deleted, then its author timed out',
      _deleted(moderator: 'Mira')
        ..command = Command.clearChat
        ..tags['ban-duration'] = '600',
    ),
    (
      'its author timed out, then deleted',
      _deleted(moderator: 'Mira')..tags['ban-duration'] = '600',
    ),
  ]) {
    testWidgets('the deleted-by label stays on a line $name', (tester) async {
      await pumpChatMessage(tester, line, fakeChatStore());
      expect(find.text('Timed out for 10 minutes'), findsOneWidget);
      expect(find.text('Deleted by Mira'), findsOneWidget);
    });
  }

  testWidgets('the deleted-by label stays on a line whose author was banned', (
    tester,
  ) async {
    await pumpChatMessage(
      tester,
      _deleted(moderator: 'Mira')..command = Command.clearChat,
      fakeChatStore(),
    );
    expect(find.text('Permanently banned'), findsOneWidget);
    expect(find.text('Deleted by Mira'), findsOneWidget);
  });

  testWidgets('a timed-out line without a moderator names no one', (
    tester,
  ) async {
    await pumpChatMessage(
      tester,
      _deleted()
        ..command = Command.clearChat
        ..tags['ban-duration'] = '600',
      fakeChatStore(),
    );
    expect(find.textContaining('Deleted by'), findsNothing);
  });
}
