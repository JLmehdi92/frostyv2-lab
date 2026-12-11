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

  IRCMessage restricted({
    String? duration,
    String reason = '',
    String? deletedBy,
  }) {
    final line = _deleted(moderator: deletedBy)
      ..command = Command.clearChat
      ..restrictedBy = (moderator: _moderator, reason: reason);
    if (duration != null) line.tags['ban-duration'] = duration;
    return line;
  }

  for (final (locale, labels) in [
    (
      en,
      {
        '600': 'Timed out for 10 min by $_moderator',
        '7200': 'Timed out for 2 h by $_moderator',
        '604800': 'Timed out for 7 days by $_moderator',
        '1': 'Purged by $_moderator',
        '45': 'Timed out for 45 seconds by $_moderator',
        null: 'Banned by $_moderator',
      },
    ),
    (
      fr,
      {
        '600': 'TO 10\u00a0min par $_moderator',
        '7200': 'TO 2\u00a0h par $_moderator',
        '604800': 'TO 7\u00a0j par $_moderator',
        '1': 'Purgé par $_moderator',
        '45': 'TO 45\u00a0secondes par $_moderator',
        null: 'Ban par $_moderator',
      },
    ),
  ]) {
    for (final scale in [1.0, 1.3]) {
      testWidgets('the moderator of a timeout or ban fits a 240 dp side chat '
          '(${locale.languageCode}, ×$scale)', (tester) async {
        await pumpLocalized(
          tester,
          Scaffold(
            body: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                SizedBox(
                  width: 240,
                  child: SingleChildScrollView(
                    child: Column(
                      children: [
                        for (final duration in labels.keys)
                          ChatMessage(
                            ircMessage: restricted(
                              duration: duration,
                              reason: 'spam',
                            ),
                            chatStore: fakeChatStore(),
                          ),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ),
          locale: locale,
          size: const Size(844, 390),
          textScale: scale,
        );
        expect(tester.takeException(), isNull);
        for (final label in labels.values) {
          final text = find.text(label);
          expect(text, findsOneWidget, reason: label);
          expect(tester.getRect(text).right, lessThanOrEqualTo(240));
        }
        expect(
          find.text(
            locale == fr ? 'Motif\u00a0: «\u00a0spam\u00a0»' : 'Reason: “spam”',
          ),
          findsNWidgets(labels.length),
        );
        expect(find.textContaining('Exclusion temporaire'), findsNothing);
        expect(find.textContaining('(purge)'), findsNothing);
        expect(find.text('Timed out for 10 minutes'), findsNothing);
      });
    }
  }

  testWidgets('a named timeout keeps the deleted-by label of its line', (
    tester,
  ) async {
    await pumpChatMessage(
      tester,
      restricted(duration: '600', deletedBy: 'Kai'),
      fakeChatStore(),
    );
    expect(find.text('Timed out for 10 min by $_moderator'), findsOneWidget);
    expect(find.text('Deleted by Kai'), findsOneWidget);
    expect(find.textContaining('Reason'), findsNothing);
  });

  testWidgets('the reason sits right above the message, after the '
      'deleted-by label', (tester) async {
    await pumpChatMessage(
      tester,
      restricted(duration: '600', reason: 'spam', deletedBy: 'Kai'),
      fakeChatStore(),
    );
    double top(String text) =>
        tester.getTopLeft(find.textContaining(text).first).dy;
    expect(top('Timed out for 10 min'), lessThan(top('Deleted by Kai')));
    expect(top('Deleted by Kai'), lessThan(top('Reason: “spam”')));
    expect(top('Reason: “spam”'), lessThan(top('a message to delete')));
  });

  testWidgets('a line with no reason of its own shows none', (tester) async {
    await pumpChatMessage(tester, restricted(), fakeChatStore());
    expect(find.text('Banned by $_moderator'), findsOneWidget);
    expect(find.textContaining('Reason'), findsNothing);
  });

  testWidgets('a named ban of a line deleted afterwards stays a ban', (
    tester,
  ) async {
    await pumpChatMessage(
      tester,
      restricted(deletedBy: 'Kai')..command = Command.clearMessage,
      fakeChatStore(),
    );
    expect(find.text('Banned by $_moderator'), findsOneWidget);
    expect(find.text('Deleted by Kai'), findsOneWidget);
  });
}
