import 'package:flutter_test/flutter_test.dart';
import 'package:onset/apis/twitch_mod_api.dart';
import 'package:onset/models/irc.dart';
import 'package:onset/screens/channel/chat/chat_commands.dart';
import 'package:onset/screens/channel/chat/mod_tools/mod_attributions.dart';
import 'package:onset/screens/channel/chat/mod_tools/mod_events.dart';

void main() {
  final start = DateTime.utc(2026, 12, 10, 12);

  ModActionEntry action(
    String kind, {
    String? userId,
    String? userLogin,
    String? messageId,
    String moderator = 'Mira',
    Duration? length,
  }) => ModActionEntry(
    action: kind,
    moderatorName: moderator,
    at: start,
    userId: userId,
    userLogin: userLogin,
    userName: 'Ana',
    messageId: messageId,
    timeoutEndsAt: length == null ? null : start.add(length),
  );

  test('deletes are keyed by message, timeouts and bans by user', () {
    expect(
      ModAttributions.keyOf(action('delete', userId: '33', messageId: 'm1')),
      ModAttributions.keyFor('delete', 'm1'),
    );
    expect(
      ModAttributions.keyOf(action('timeout', userId: '33')),
      ModAttributions.keyFor('timeout', '33'),
    );
    expect(
      ModAttributions.keyOf(action('ban', userId: '33')),
      ModAttributions.keyFor('ban', '33'),
    );
    expect(ModAttributions.keyOf(action('delete', userId: '33')), isNull);
    expect(ModAttributions.keyOf(action('timeout')), isNull);
    expect(ModAttributions.keyOf(action('unban', userId: '33')), isNull);
    expect(ModAttributions.keyOf(action('slow')), isNull);
    expect(
      ModAttributions.keyOf(action('clear')),
      ModAttributions.keyFor('clear', ModAttributions.chatId),
    );
  });

  test('an action and its content meet once, whichever comes first', () {
    final unmatched = <ModActionEntry>[];
    final held = ModAttributions(onUnmatched: unmatched.add);
    final ban = action('ban', userId: '33');
    final notice = IRCMessage.createNotice(message: 'Ana has been banned.');

    held.holdAction('ban:33', ban, start);
    expect(held.takeAction('ban:33'), same(ban));
    expect(held.takeAction('ban:33'), isNull);

    held.holdContent('ban:33', [notice], start);
    expect(held.takeAction('ban:33'), isNull);
    final taken = held.takeContent('ban:33', ban);
    expect(taken?.content.single, same(notice));
    expect(taken?.action, same(ban));
    expect(held.takeContent('ban:33', ban), isNull);
    expect(held.length, 0);
    expect(unmatched, isEmpty);
  });

  test('content with nothing to name still meets its action', () {
    final held = ModAttributions(onUnmatched: (_) {});
    final delete = action('delete', messageId: 'm1');
    held.holdContent('delete:m1', const [], start);
    final taken = held.takeContent('delete:m1', delete);
    expect(taken, isNotNull);
    expect(taken?.content, isEmpty);
    expect(held.length, 0);
  });

  test('two timeouts of one user meet the notice of their own length', () {
    final unmatched = <ModActionEntry>[];
    final held = ModAttributions(onUnmatched: unmatched.add);
    final long = action(
      'timeout',
      userId: '33',
      length: const Duration(minutes: 10),
    );
    final short = action(
      'timeout',
      userId: '33',
      moderator: 'Kai',
      length: const Duration(seconds: 1),
    );
    held
      ..holdAction('timeout:33', long, start)
      ..holdAction('timeout:33', short, start);
    expect(held.takeAction('timeout:33', seconds: 1)?.moderatorName, 'Kai');
    expect(held.takeAction('timeout:33', seconds: 1), isNull);
    expect(held.takeAction('timeout:33', seconds: 600)?.moderatorName, 'Mira');

    final first = IRCMessage.createNotice(message: 'a');
    final second = IRCMessage.createNotice(message: 'b');
    held
      ..holdContent('timeout:33', [first], start, seconds: 600)
      ..holdContent('timeout:33', [second], start, seconds: 1);
    expect(held.takeContent('timeout:33', short)?.content.single, same(second));
    expect(held.takeContent('timeout:33', long)?.content.single, same(first));
    expect(held.length, 0);
    expect(unmatched, isEmpty);
  });

  test('a timeout takes Twitch\'s length, within a few seconds', () {
    final skewed = action(
      'timeout',
      userId: '33',
      length: const Duration(seconds: 34),
    );
    expect(ModAttributions.fits(skewed, 30), isTrue);
    expect(ModAttributions.fits(skewed, 1), isFalse);
    expect(
      ModAttributions.timed(skewed, 30).timeoutLength,
      const Duration(seconds: 30),
    );
    final late = action(
      'timeout',
      userId: '33',
      length: const Duration(seconds: -2),
    );
    expect(ModAttributions.fits(late, 1), isTrue);
    final rounded = action(
      'timeout',
      userId: '33',
      length: const Duration(minutes: 10, seconds: 20),
    );
    expect(ModAttributions.fits(rounded, 600), isTrue);
    expect(ModAttributions.fits(rounded, 60), isFalse);
    expect(ModAttributions.fits(action('ban', userId: '33'), null), isTrue);
    expect(
      ModAttributions.timed(action('ban', userId: '33'), 30).timeoutLength,
      isNull,
    );
  });

  test('flushing hands back the held actions of those keys, in order', () {
    final unmatched = <ModActionEntry>[];
    final held = ModAttributions(onUnmatched: unmatched.add);
    final timeout = action('timeout', userId: '33');
    final ban = action('ban', userId: '33');
    final other = action('ban', userId: '44');
    held
      ..holdAction('timeout:33', timeout, start)
      ..holdContent('ban:33', const [], start)
      ..holdAction('ban:44', other, start)
      ..holdAction('ban:33', ban, start)
      ..flush({'timeout:33', 'ban:33'});
    expect(unmatched, [timeout, ban]);
    expect(held.length, 2);
  });

  test('an action left alone past the cutoff is handed back', () {
    final unmatched = <ModActionEntry>[];
    final held = ModAttributions(onUnmatched: unmatched.add);
    final delete = action('delete', messageId: 'm1');
    held.holdAction('delete:m1', delete, start);
    held.holdContent('delete:m2', [
      IRCMessage.createNotice(message: 'x'),
    ], start.add(const Duration(seconds: 5)));

    held.expire(start.subtract(const Duration(seconds: 1)), Duration.zero);
    expect(unmatched, isEmpty);
    expect(held.length, 2);

    held.expire(start.add(const Duration(seconds: 1)), Duration.zero);
    expect(unmatched, [delete]);
    expect(held.length, 1);

    held.expire(start.add(const Duration(seconds: 6)), Duration.zero);
    expect(unmatched, [delete], reason: 'content waits silently');
    expect(held.length, 0);
  });

  test('the map stays bounded, the oldest action handed back', () {
    final unmatched = <ModActionEntry>[];
    final held = ModAttributions(onUnmatched: unmatched.add);
    final actions = [
      for (var i = 0; i < ModAttributions.maxEntries + 5; i++)
        action('timeout', userId: '$i'),
    ];
    for (final (i, entry) in actions.indexed) {
      held.holdAction('timeout:$i', entry, start);
    }
    expect(held.length, ModAttributions.maxEntries);
    expect(unmatched, actions.take(5));
    expect(held.takeAction('timeout:4'), isNull);
    expect(held.takeAction('timeout:5'), same(actions[5]));
  });

  test('a second action on the same key waits behind the first', () {
    final unmatched = <ModActionEntry>[];
    final held = ModAttributions(onUnmatched: unmatched.add);
    final first = action('timeout', userId: '33');
    final second = action('timeout', userId: '33');
    held.holdAction('timeout:33', first, start);
    held.holdAction('timeout:33', second, start);
    expect(unmatched, isEmpty);
    expect(held.takeAction('timeout:33'), same(first));
    expect(held.takeAction('timeout:33'), same(second));
  });

  test('clearing drops everything without a word', () {
    final unmatched = <ModActionEntry>[];
    final held = ModAttributions(onUnmatched: unmatched.add)
      ..holdAction('ban:33', action('ban', userId: '33'), start);
    held.clear();
    expect(held.length, 0);
    expect(unmatched, isEmpty);
  });

  test('a command and the feed line it brings share one key', () {
    final pairs = <ModerationCommand, ModActionEntry>{
      const BanCommand('Ana', ''): action('ban', userLogin: 'ana'),
      const TimeoutCommand('ana', Duration(minutes: 1), ''): action(
        'timeout',
        userLogin: 'ana',
      ),
      const UnbanCommand('ana', timeout: true): action(
        'untimeout',
        userLogin: 'ana',
      ),
      const UnbanCommand('ana'): action('unban', userLogin: 'ana'),
      const WarnCommand('ana', 'be nice'): action('warn', userLogin: 'ana'),
      const DeleteMessageCommand('m1'): action('delete', messageId: 'm1'),
      const RoleCommand('ana', ChannelRole.moderator, granted: false): action(
        'unmod',
        userLogin: 'ana',
      ),
      const RoleCommand('ana', ChannelRole.vip, granted: true): action(
        'vip',
        userLogin: 'ana',
      ),
      const RaidCommand('ana'): action('raid', userLogin: 'ana'),
      const UnraidCommand(): action('unraid', userLogin: 'ana'),
      const ChatModeCommand(ChatMode.emoteOnly, on: true): action('emoteonly'),
      const ChatModeCommand(ChatMode.uniqueChat, on: false): action(
        'uniquechatoff',
      ),
    };
    for (final MapEntry(key: command, value: entry) in pairs.entries) {
      expect(
        ModAttributions.confirmationKeyFor(command),
        ModAttributions.confirmationKeyOf(entry),
        reason: entry.action,
      );
    }
    expect(
      ModAttributions.confirmationKeyFor(const UnbanCommand('kim')),
      isNot(ModAttributions.confirmationKeyOf(pairs.values.elementAt(3))),
    );
    for (final command in [
      const ClearChatCommand(),
      const ShieldCommand(on: true),
      const RoleListCommand(ChannelRole.vip),
    ]) {
      expect(ModAttributions.confirmationKeyFor(command), isNull);
    }
  });

  test('an unconfirmed line is said once it expires, never once confirmed', () {
    final said = <String>[];
    final held = ModAttributions(onUnmatched: (_) {}, onUnconfirmed: said.add)
      ..holdConfirmation('said:unban:ana', 'You unbanned ana.', start)
      ..holdConfirmation('said:warn:ana', 'You warned ana.', start)
      ..confirm('said:warn:ana');
    expect(held.length, 1);
    expect(held.takeContent('said:unban:ana', action('unban')), isNull);
    held.expire(start.add(ModAttributions.confirmationWindow), Duration.zero);
    expect(said, ['You unbanned ana.']);
    expect(held.length, 0);
  });

  test('a held confirmation keeps its own window, content the chat\'s', () {
    final said = <String>[];
    final held = ModAttributions(onUnmatched: (_) {}, onUnconfirmed: said.add)
      ..holdContent('ban:33', const [], start)
      ..holdConfirmation('said:warn:ana', 'You warned ana.', start);
    const chatWindow = Duration(seconds: 40);
    held.expire(start.add(ModAttributions.confirmationWindow), chatWindow);
    expect(said, ['You warned ana.']);
    expect(held.length, 1);
    held.expire(start.add(chatWindow), chatWindow);
    expect(held.length, 0);
  });

  test('a call in flight is out of reach of the expiry and the cap', () {
    final said = <String>[];
    final held = ModAttributions(onUnmatched: (_) {}, onUnconfirmed: said.add);
    final call = held.startCall('said:warn:ana');
    expect(held.length, 0);
    for (var i = 0; i < ModAttributions.maxEntries + 5; i++) {
      held.holdContent('ban:$i', const [], start);
    }
    held.expire(start.add(const Duration(hours: 1)), Duration.zero);
    expect(held.endCall(call), isFalse);
    expect(said, isEmpty);
    held.confirm('said:warn:ana');
    expect(held.length, 0);
  });

  test('the feed marks the oldest call first, then a held line', () {
    final said = <String>[];
    final held = ModAttributions(onUnmatched: (_) {}, onUnconfirmed: said.add);
    const key = 'said:warn:ana';
    final first = held.startCall(key);
    final second = held.startCall(key);
    held.confirm(key);
    expect(held.endCall(second), isFalse);
    expect(held.endCall(first), isTrue);
    held
      ..holdConfirmation(key, 'one', start)
      ..holdConfirmation(key, 'two', start);
    final third = held.startCall(key);
    expect(held.endCall(third), isFalse);
    held.confirm(key);
    held.expire(start.add(ModAttributions.confirmationWindow), Duration.zero);
    expect(said, ['two']);
  });

  test('clearing forgets the calls in flight', () {
    final held = ModAttributions(onUnmatched: (_) {});
    final call = held.startCall('said:warn:ana');
    held
      ..clear()
      ..confirm('said:warn:ana');
    expect(held.endCall(call), isFalse);
  });
}
