import 'dart:async';

import 'package:fake_async/fake_async.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mobx/mobx.dart' show ObservableList;
import 'package:mocktail/mocktail.dart';
import 'package:onset/models/irc.dart';
import 'package:onset/models/user.dart';
import 'package:onset/screens/channel/chat/mod_tools/mod_features.dart';
import 'package:onset/screens/channel/chat/stores/chat_store.dart';
import 'package:onset/screens/settings/stores/settings_store.dart';
import 'package:onset/screens/settings/stores/user_store.dart';
import 'package:onset/services/realtime/twitch_eventsub_client.dart';

import '../../../../helpers/chat_store_harness.dart';

class _MockUserStore extends Mock implements UserStore {}

const _welcome = ':tmi.twitch.tv 001 justinfan :Welcome, GLHF!';

String _privmsg(String id) =>
    '@badge-info=;badges=;color=#00FF00;display-name=Ana;emotes=;'
    'id=$id;room-id=12345;tmi-sent-ts=1;user-id=33 '
    ':ana!ana@ana.tmi.twitch.tv PRIVMSG #channel :hello $id';

String _other(String id) =>
    '@badge-info=;badges=;color=#00FF00;display-name=Kim;emotes=;'
    'id=$id;room-id=12345;tmi-sent-ts=1;user-id=77 '
    ':kim!kim@kim.tmi.twitch.tv PRIVMSG #channel :hi $id';

String _clearmsg(String id) =>
    '@login=ana;room-id=12345;target-msg-id=$id;tmi-sent-ts=2 '
    ':tmi.twitch.tv CLEARMSG #channel :hello $id';

String _clearchat({
  int? seconds,
  String userId = '33',
  String login = 'ana',
  int sentAt = 3,
  String? sourceRoomId,
}) =>
    '@${seconds == null ? '' : 'ban-duration=$seconds;'}room-id=12345;'
    '${sourceRoomId == null ? '' : 'source-room-id=$sourceRoomId;'}'
    'target-user-id=$userId;tmi-sent-ts=$sentAt '
    ':tmi.twitch.tv CLEARCHAT #channel :$login';

const _clearAll =
    '@room-id=12345;tmi-sent-ts=8 :tmi.twitch.tv CLEARCHAT #channel';

Map<String, Object?> _delete(String id) => {
  'action': 'delete',
  'moderator_user_name': 'Mira',
  'delete': {
    'user_id': '33',
    'user_login': 'ana',
    'user_name': 'Ana',
    'message_id': id,
    'message_body': 'hello $id',
  },
};

Map<String, Object?> _timeout() => {
  'action': 'timeout',
  'moderator_user_name': 'Mira',
  'timeout': {
    'user_id': '33',
    'user_login': 'ana',
    'user_name': 'Ana',
    'reason': '',
    'expires_at': DateTime.now()
        .toUtc()
        .add(const Duration(minutes: 10))
        .toIso8601String(),
  },
};

Map<String, Object?> _timeoutBy(
  String moderator,
  Duration length, {
  Duration skew = Duration.zero,
}) => {
  'action': 'timeout',
  'moderator_user_name': moderator,
  'timeout': {
    'user_id': '33',
    'user_login': 'ana',
    'user_name': 'Ana',
    'reason': '',
    'expires_at': DateTime.now().toUtc().add(length + skew).toIso8601String(),
  },
};

Map<String, Object?> _lift(String action) => {
  'action': action,
  'moderator_user_name': 'Mira',
  action: {'user_id': '33', 'user_login': 'ana', 'user_name': 'Ana'},
};

Map<String, Object?> _ban({String reason = ''}) => {
  'action': 'ban',
  'moderator_user_name': 'Mira',
  'ban': {
    'user_id': '33',
    'user_login': 'ana',
    'user_name': 'Ana',
    'reason': reason,
  },
};

void main() {
  late List<FakeSocket> sockets;
  late SettingsStore settings;
  late Map<String, StreamController<EventSubTopicEvent>> topics;

  setUpAll(TestWidgetsFlutterBinding.ensureInitialized);

  setUp(() {
    sockets = [];
    topics = {};
    settings = SettingsStore.fromJson({})
      ..showRecentMessages = false
      ..autoSyncChatDelay = false
      ..showVideo = true
      ..chatDelay = 0;
  });

  UserStore owner() {
    final user = _MockUserStore();
    when(
      () => user.details,
    ).thenReturn(const UserTwitch('12345', 'channel', 'Channel', ''));
    when(() => user.blockedUsers).thenReturn(ObservableList.of([]));
    return user;
  }

  EventSubHandle listen(EventSubTopic topic) {
    final controller = topics.putIfAbsent(
      topic.type,
      StreamController<EventSubTopicEvent>.broadcast,
    );
    return EventSubHandle.forTesting(topic, controller.stream, () {});
  }

  ChatStore moderatorChat(FakeAsync async) {
    final api = MockTwitchApi();
    when(
      () => api.getTokenScopes(),
    ).thenAnswer((_) async => ModFeature.allScopes);
    final store = createTestChatStore(
      settings: settings,
      sockets: sockets,
      api: api,
      user: owner(),
      listenEvents: listen,
    );
    async.flushMicrotasks();
    sockets.single.receive(_welcome);
    async.elapse(const Duration(seconds: 4));
    store.addMessages();
    async.elapse(const Duration(milliseconds: 400));
    return store;
  }

  void emit(FakeAsync async, Map<String, Object?> event) {
    topics['channel.moderate']!.add(EventSubData(event));
    async.flushMicrotasks();
  }

  Iterable<IRCMessage> lines(ChatStore store) => [
    ...store.messages,
    ...store.messageBuffer,
  ];

  IRCMessage line(ChatStore store, String id) =>
      lines(store).singleWhere((m) => m.tags['id'] == id);

  Iterable<String> notices(ChatStore store) => [
    for (final m in lines(store))
      if (m.command == Command.notice) m.message ?? '',
  ];

  Iterable<String> naming(ChatStore store) =>
      notices(store).where((text) => text.contains('Mira'));

  void finish(ChatStore store, FakeAsync async) {
    store.dispose();
    async.elapse(const Duration(seconds: 30));
  }

  void arrive(FakeAsync async, String data) {
    sockets.single.receive(data);
    async.elapse(const Duration(seconds: 4));
  }

  Iterable<String> aboutAna(ChatStore store) =>
      notices(store).where((text) => text.toLowerCase().contains('ana'));

  for (final delay in [0, 3]) {
    group('with a chat delay of ${delay}s', () {
      setUp(() => settings.chatDelay = delay.toDouble());

      test('a deleted message names its moderator, EventSub first', () {
        fakeAsync((async) {
          final store = moderatorChat(async);
          arrive(async, _privmsg('msg-1'));
          emit(async, _delete('msg-1'));
          expect(naming(store), isEmpty);
          arrive(async, _clearmsg('msg-1'));
          expect(line(store, 'msg-1').command, Command.clearMessage);
          expect(line(store, 'msg-1').moderator, 'Mira');
          async.elapse(const Duration(seconds: 30));
          expect(naming(store), isEmpty, reason: 'no duplicate line');
          expect(store.heldModAttributions, 0);
          finish(store, async);
        });
      });

      test('a deleted message names its moderator, EventSub second', () {
        fakeAsync((async) {
          final store = moderatorChat(async);
          arrive(async, _privmsg('msg-1'));
          arrive(async, _clearmsg('msg-1'));
          expect(line(store, 'msg-1').moderator, isNull);
          emit(async, _delete('msg-1'));
          expect(line(store, 'msg-1').moderator, 'Mira');
          async.elapse(const Duration(seconds: 30));
          expect(naming(store), isEmpty, reason: 'no duplicate line');
          finish(store, async);
        });
      });

      test('a timeout notice names its moderator, EventSub first', () {
        fakeAsync((async) {
          final store = moderatorChat(async);
          emit(async, _timeout());
          expect(naming(store), isEmpty);
          arrive(async, _clearchat(seconds: 600));
          async.elapse(const Duration(seconds: 30));
          expect(naming(store), ['Mira timed out Ana for 10 minutes.']);
          expect(
            notices(store).where((t) => t.contains('has been timed out')),
            isEmpty,
          );
          finish(store, async);
        });
      });

      test('a timeout notice names its moderator, EventSub second', () {
        fakeAsync((async) {
          final store = moderatorChat(async);
          arrive(async, _clearchat(seconds: 600));
          expect(
            notices(store),
            contains('ana has been timed out for 10 minutes.'),
          );
          emit(async, _timeout());
          async.elapse(const Duration(seconds: 30));
          expect(naming(store), ['Mira timed out Ana for 10 minutes.']);
          expect(
            notices(store).where((t) => t.contains('has been timed out')),
            isEmpty,
          );
          finish(store, async);
        });
      });

      test('a ban notice names its moderator and reason, both orders', () {
        fakeAsync((async) {
          final store = moderatorChat(async);
          emit(async, _ban(reason: 'spam'));
          arrive(async, _clearchat());
          expect(naming(store), ['Mira banned Ana. Reason: “spam”.']);

          arrive(async, _clearchat(userId: '44', login: 'kai'));
          emit(async, {
            'action': 'ban',
            'moderator_user_name': 'Mira',
            'ban': {'user_id': '44', 'user_name': 'Kai', 'reason': ''},
          });
          async.elapse(const Duration(seconds: 30));
          expect(naming(store), [
            'Mira banned Ana. Reason: “spam”.',
            'Mira banned Kai.',
          ]);
          expect(
            notices(store).where((t) => t.contains('permanently banned')),
            isEmpty,
          );
          finish(store, async);
        });
      });

      test('two timeouts of one user name each moderator, IRC first', () {
        fakeAsync((async) {
          final store = moderatorChat(async);
          sockets.single.receive(_clearchat(seconds: 600));
          sockets.single.receive(_clearchat(seconds: 1, sentAt: 5));
          async.elapse(const Duration(seconds: 4));
          emit(async, _timeoutBy('Mira', const Duration(minutes: 10)));
          emit(async, _timeoutBy('Kai', const Duration(seconds: 1)));
          async.elapse(const Duration(seconds: 30));
          expect(aboutAna(store), [
            'Mira timed out Ana for 10 minutes.',
            'Kai timed out Ana for 1 second.',
          ]);
          expect(store.heldModAttributions, 0);
          finish(store, async);
        });
      });

      test('two timeouts of one user name each moderator, EventSub first', () {
        fakeAsync((async) {
          final store = moderatorChat(async);
          emit(async, _timeoutBy('Kai', const Duration(seconds: 1)));
          emit(async, _timeoutBy('Mira', const Duration(minutes: 10)));
          sockets.single.receive(_clearchat(seconds: 600));
          sockets.single.receive(_clearchat(seconds: 1, sentAt: 5));
          async.elapse(const Duration(seconds: 30));
          expect(aboutAna(store), [
            'Mira timed out Ana for 10 minutes.',
            'Kai timed out Ana for 1 second.',
          ]);
          expect(store.heldModAttributions, 0);
          finish(store, async);
        });
      });

      test('a shared chat partner\'s timeout stays generic', () {
        fakeAsync((async) {
          final store = moderatorChat(async);
          emit(async, _timeoutBy('Mira', const Duration(minutes: 10)));
          sockets.single.receive(
            _clearchat(seconds: 600, sentAt: 4, sourceRoomId: '999'),
          );
          sockets.single.receive(_clearchat(seconds: 600, sentAt: 5));
          async.elapse(const Duration(seconds: 30));
          expect(aboutAna(store), [
            'ana has been timed out for 10 minutes.',
            'Mira timed out Ana for 10 minutes.',
          ]);
          finish(store, async);
        });
      });

      test('a lifted timeout comes after the timeout it lifts', () {
        fakeAsync((async) {
          final store = moderatorChat(async);
          emit(async, _timeoutBy('Mira', const Duration(minutes: 10)));
          sockets.single.receive(_clearchat(seconds: 600));
          async.elapse(const Duration(milliseconds: 500));
          emit(async, _lift('untimeout'));
          async.elapse(const Duration(milliseconds: 400));
          expect(naming(store), [
            'Mira timed out Ana for 10 minutes.',
            'Mira lifted the timeout on Ana.',
          ]);
          finish(store, async);
        });
      });

      test('a timeout notice keeps Twitch\'s length on a skewed clock', () {
        fakeAsync((async) {
          final store = moderatorChat(async);
          emit(
            async,
            _timeoutBy(
              'Mira',
              const Duration(seconds: 30),
              skew: const Duration(seconds: 4),
            ),
          );
          arrive(async, _clearchat(seconds: 30));
          arrive(async, _clearchat(seconds: 1, sentAt: 5));
          emit(
            async,
            _timeoutBy(
              'Kai',
              const Duration(seconds: 1),
              skew: const Duration(seconds: -3),
            ),
          );
          async.elapse(const Duration(seconds: 30));
          expect(aboutAna(store), [
            'Mira timed out Ana for 30 seconds.',
            'Kai timed out Ana for 1 second.',
          ]);
          finish(store, async);
        });
      });

      test('a deleted line keeps its moderator when its author is timed '
          'out, both orders', () {
        fakeAsync((async) {
          final store = moderatorChat(async);
          arrive(async, _privmsg('msg-1'));
          emit(async, _delete('msg-1'));
          arrive(async, _clearmsg('msg-1'));
          emit(async, _timeoutBy('Kai', const Duration(minutes: 10)));
          arrive(async, _clearchat(seconds: 600));
          expect(line(store, 'msg-1').command, Command.clearChat);
          expect(line(store, 'msg-1').moderator, 'Mira');
          expect(line(store, 'msg-1').restrictedBy?.moderator, 'Kai');

          arrive(async, _privmsg('msg-2'));
          emit(async, _timeoutBy('Kai', const Duration(minutes: 10)));
          arrive(async, _clearchat(seconds: 600, sentAt: 7));
          emit(async, _delete('msg-2'));
          arrive(async, _clearmsg('msg-2'));
          expect(line(store, 'msg-2').tags['ban-duration'], '600');
          expect(line(store, 'msg-2').moderator, 'Mira');
          expect(line(store, 'msg-2').restrictedBy?.moderator, 'Kai');
          async.elapse(const Duration(seconds: 30));
          expect(naming(store), isEmpty);
          expect(aboutAna(store), isEmpty, reason: 'no separate line');
          finish(store, async);
        });
      });

      test('a timed-out user\'s lines name the moderator instead of a '
          'separate line, EventSub first', () {
        fakeAsync((async) {
          final store = moderatorChat(async);
          arrive(async, _privmsg('msg-1'));
          arrive(async, _privmsg('msg-2'));
          emit(async, _timeout());
          arrive(async, _clearchat(seconds: 600));
          for (final id in ['msg-1', 'msg-2']) {
            expect(line(store, id).command, Command.clearChat);
            expect(line(store, id).restrictedBy, (
              moderator: 'Mira',
              reason: '',
            ));
          }
          async.elapse(const Duration(seconds: 30));
          expect(aboutAna(store), isEmpty);
          expect(naming(store), isEmpty);
          expect(store.heldModAttributions, 0);
          finish(store, async);
        });
      });

      test('a timed-out user\'s lines name the moderator and Twitch\'s '
          'line goes, EventSub second', () {
        fakeAsync((async) {
          final store = moderatorChat(async);
          arrive(async, _privmsg('msg-1'));
          arrive(async, _clearchat(seconds: 600));
          expect(aboutAna(store), [
            'Ana has been timed out for 10 minutes.',
          ], reason: 'Twitch\'s line until the moderator is known');
          expect(line(store, 'msg-1').restrictedBy, isNull);
          emit(async, _timeout());
          expect(line(store, 'msg-1').restrictedBy?.moderator, 'Mira');
          expect(aboutAna(store), isEmpty);
          async.elapse(const Duration(seconds: 30));
          expect(aboutAna(store), isEmpty);
          expect(naming(store), isEmpty);
          finish(store, async);
        });
      });

      test('a banned user\'s lines name the moderator and the reason, '
          'both orders', () {
        fakeAsync((async) {
          final store = moderatorChat(async);
          arrive(async, _privmsg('msg-1'));
          emit(async, _ban(reason: 'spam'));
          arrive(async, _clearchat());
          expect(line(store, 'msg-1').restrictedBy, (
            moderator: 'Mira',
            reason: 'spam',
          ));

          arrive(
            async,
            _privmsg('msg-2')
                .replaceAll('user-id=33', 'user-id=44')
                .replaceAll(':ana!ana@ana', ':kai!kai@kai'),
          );
          arrive(async, _clearchat(userId: '44', login: 'kai', sentAt: 9));
          emit(async, {
            'action': 'ban',
            'moderator_user_name': 'Mira',
            'ban': {'user_id': '44', 'user_name': 'Kai', 'reason': ''},
          });
          expect(line(store, 'msg-2').restrictedBy, (
            moderator: 'Mira',
            reason: '',
          ));
          async.elapse(const Duration(seconds: 30));
          expect(
            notices(
              store,
            ).where((t) => t.contains('banned') || t.contains('Mira')),
            isEmpty,
          );
          finish(store, async);
        });
      });

      test('a ban after a timeout drops the timeout\'s length and '
          'moderator', () {
        fakeAsync((async) {
          final store = moderatorChat(async);
          arrive(async, _privmsg('msg-1'));
          emit(async, _timeoutBy('Kai', const Duration(minutes: 10)));
          arrive(async, _clearchat(seconds: 600));
          expect(line(store, 'msg-1').restrictedBy?.moderator, 'Kai');
          arrive(async, _clearchat(sentAt: 9));
          expect(line(store, 'msg-1').tags['ban-duration'], isNull);
          expect(line(store, 'msg-1').restrictedBy, isNull);
          emit(async, _ban());
          expect(line(store, 'msg-1').restrictedBy?.moderator, 'Mira');
          finish(store, async);
        });
      });

      for (final eventSubFirst in [true, false]) {
        test(
          'a timeout whose lines are all out of sight keeps a line naming '
          'the moderator (EventSub ${eventSubFirst ? 'first' : 'second'})',
          () {
            fakeAsync((async) {
              final store = moderatorChat(async);
              arrive(async, _privmsg('msg-1'));
              arrive(
                async,
                [for (var i = 0; i < 150; i++) _other('o$i')].join('\r\n'),
              );
              store.addMessages();
              if (eventSubFirst) emit(async, _timeout());
              arrive(async, _clearchat(seconds: 600, sentAt: 9));
              if (!eventSubFirst) emit(async, _timeout());
              async.elapse(const Duration(seconds: 30));
              expect(line(store, 'msg-1').restrictedBy?.moderator, 'Mira');
              expect(
                store.renderMessages.map((m) => m.message),
                contains('Mira timed out Ana for 10 minutes.'),
              );
              expect(aboutAna(store), ['Mira timed out Ana for 10 minutes.']);
              finish(store, async);
            });
          },
        );
      }

      test('a timeout then a ban, both before the feed, label each line by '
          'what it is now', () {
        fakeAsync((async) {
          final store = moderatorChat(async);
          arrive(async, _privmsg('msg-1'));
          arrive(async, _clearchat(seconds: 600));
          arrive(async, _clearchat(sentAt: 9));
          emit(async, _timeoutBy('Kai', const Duration(minutes: 10)));
          expect(line(store, 'msg-1').restrictedBy, isNull);
          emit(async, _ban(reason: 'spam'));
          async.elapse(const Duration(seconds: 30));
          expect(line(store, 'msg-1').tags['ban-duration'], isNull);
          expect(line(store, 'msg-1').restrictedBy, (
            moderator: 'Mira',
            reason: 'spam',
          ));
          expect(aboutAna(store), ['Kai timed out Ana for 10 minutes.']);
          finish(store, async);
        });
      });

      test('a timeout and a purge before the feed label the lines with the '
          'purge only', () {
        fakeAsync((async) {
          final store = moderatorChat(async);
          arrive(async, _privmsg('msg-1'));
          arrive(async, _clearchat(seconds: 600));
          arrive(async, _clearchat(seconds: 1, sentAt: 9));
          emit(async, _timeoutBy('Mira', const Duration(minutes: 10)));
          expect(line(store, 'msg-1').restrictedBy, isNull);
          emit(async, _timeoutBy('Kai', const Duration(seconds: 1)));
          async.elapse(const Duration(seconds: 30));
          expect(line(store, 'msg-1').restrictedBy?.moderator, 'Kai');
          expect(aboutAna(store), ['Mira timed out Ana for 10 minutes.']);
          finish(store, async);
        });
      });

      test('a held scroll keeps Twitch\'s line, reworded with the '
          'moderator', () {
        fakeAsync((async) {
          final store = moderatorChat(async);
          arrive(async, _privmsg('msg-1'));
          store.holdScroll(true);
          arrive(async, _clearchat(seconds: 600));
          emit(async, _timeout());
          expect(line(store, 'msg-1').restrictedBy?.moderator, 'Mira');
          expect(aboutAna(store), ['Mira timed out Ana for 10 minutes.']);
          store.holdScroll(false);
          async.elapse(const Duration(seconds: 30));
          expect(aboutAna(store), ['Mira timed out Ana for 10 minutes.']);
          expect(store.removedLineIds, isEmpty);
          finish(store, async);
        });
      });

      test('the reason shows on the newest named line only', () {
        fakeAsync((async) {
          final store = moderatorChat(async);
          arrive(async, _privmsg('msg-1'));
          arrive(async, _privmsg('msg-2'));
          emit(async, _ban(reason: 'spam'));
          arrive(async, _clearchat());
          expect(line(store, 'msg-1').restrictedBy, (
            moderator: 'Mira',
            reason: '',
          ));
          expect(line(store, 'msg-2').restrictedBy, (
            moderator: 'Mira',
            reason: 'spam',
          ));
          finish(store, async);
        });
      });

      test('a removed line is remembered by its id', () {
        fakeAsync((async) {
          final store = moderatorChat(async);
          arrive(async, _privmsg('msg-1'));
          arrive(async, _clearchat(seconds: 600, sentAt: 9));
          emit(async, _timeout());
          expect(aboutAna(store), isEmpty);
          expect(store.removedLineIds, ['clearchat-33-9']);
          finish(store, async);
        });
      });

      test('a timeout no feed names keeps Twitch\'s line and generic rows', () {
        fakeAsync((async) {
          final store = moderatorChat(async);
          arrive(async, _privmsg('msg-1'));
          emit(async, _timeoutBy('Kai', const Duration(minutes: 10)));
          arrive(async, _clearchat(seconds: 600));
          expect(line(store, 'msg-1').restrictedBy?.moderator, 'Kai');
          arrive(async, _clearchat(seconds: 1, sentAt: 9));
          expect(line(store, 'msg-1').restrictedBy, isNull);
          async.elapse(const Duration(seconds: 30));
          expect(line(store, 'msg-1').restrictedBy, isNull);
          expect(aboutAna(store), ['Ana has been timed out for 1 second.']);
          expect(store.heldModAttributions, 0);
          finish(store, async);
        });
      });

      test('a shared chat partner\'s timeout leaves the lines unnamed', () {
        fakeAsync((async) {
          final store = moderatorChat(async);
          arrive(async, _privmsg('msg-1'));
          emit(async, _timeoutBy('Mira', const Duration(minutes: 10)));
          arrive(
            async,
            _clearchat(seconds: 600, sentAt: 4, sourceRoomId: '999'),
          );
          expect(line(store, 'msg-1').restrictedBy, isNull);
          expect(aboutAna(store), ['Ana has been timed out for 10 minutes.']);
          async.elapse(const Duration(seconds: 30));
          expect(line(store, 'msg-1').restrictedBy, isNull);
          finish(store, async);
        });
      });

      test('a cleared chat shows one line naming its moderator, '
          'EventSub first', () {
        fakeAsync((async) {
          final store = moderatorChat(async);
          arrive(async, _privmsg('msg-1'));
          emit(async, {'action': 'clear', 'moderator_user_name': 'Mira'});
          expect(naming(store), isEmpty);
          arrive(async, _clearAll);
          async.elapse(const Duration(seconds: 30));
          expect(notices(store), ['Mira cleared the chat.']);
          expect(store.heldModAttributions, 0);
          finish(store, async);
        });
      });

      test('a cleared chat shows one line naming its moderator, '
          'EventSub second', () {
        fakeAsync((async) {
          final store = moderatorChat(async);
          arrive(async, _privmsg('msg-1'));
          arrive(async, _clearAll);
          expect(notices(store), ['Chat was cleared by a moderator.']);
          emit(async, {'action': 'clear', 'moderator_user_name': 'Mira'});
          async.elapse(const Duration(seconds: 30));
          expect(notices(store), ['Mira cleared the chat.']);
          finish(store, async);
        });
      });
    });
  }

  test('a delete that never meets its message falls back to a line', () {
    fakeAsync((async) {
      final store = moderatorChat(async);
      emit(async, _delete('gone'));
      async.elapse(const Duration(seconds: 5));
      expect(naming(store), isEmpty, reason: 'still waiting for IRC');
      async.elapse(const Duration(seconds: 15));
      expect(naming(store), ['Mira deleted a message from Ana.']);
      async.elapse(const Duration(seconds: 30));
      expect(naming(store), hasLength(1));
      expect(store.heldModAttributions, 0);
      finish(store, async);
    });
  });

  test('a delete of a message no longer in chat says so at once', () {
    fakeAsync((async) {
      final store = moderatorChat(async);
      emit(async, _delete('gone'));
      arrive(async, _clearmsg('gone'));
      expect(naming(store), ['Mira deleted a message from Ana.']);
      finish(store, async);
    });
  });

  test('a timeout with its notices off keeps the separate line', () {
    fakeAsync((async) {
      settings.showModerationNotices = false;
      final store = moderatorChat(async);
      emit(async, _timeout());
      arrive(async, _clearchat(seconds: 600));
      expect(naming(store), ['Mira timed out Ana for 10 minutes.']);
      finish(store, async);
    });
  });

  test('a timeout with its notices off, IRC first, says so at once', () {
    fakeAsync((async) {
      settings.showModerationNotices = false;
      final store = moderatorChat(async);
      sockets.single.receive(_clearchat(seconds: 600));
      async.elapse(const Duration(milliseconds: 300));
      emit(async, _timeout());
      async.elapse(const Duration(milliseconds: 400));
      expect(naming(store), ['Mira timed out Ana for 10 minutes.']);
      expect(store.heldModAttributions, 0);
      async.elapse(const Duration(seconds: 30));
      expect(naming(store), hasLength(1));
      finish(store, async);
    });
  });

  test('a delete of a message no longer in chat, IRC first, says so at '
      'once', () {
    fakeAsync((async) {
      final store = moderatorChat(async);
      arrive(async, _clearmsg('gone'));
      emit(async, _delete('gone'));
      async.elapse(const Duration(milliseconds: 400));
      expect(naming(store), ['Mira deleted a message from Ana.']);
      expect(store.heldModAttributions, 0);
      async.elapse(const Duration(seconds: 30));
      expect(naming(store), hasLength(1));
      finish(store, async);
    });
  });

  test('a shared chat partner\'s delete is not named', () {
    fakeAsync((async) {
      final store = moderatorChat(async);
      arrive(async, _privmsg('msg-1'));
      emit(async, _delete('msg-1'));
      arrive(
        async,
        _clearmsg(
          'msg-1',
        ).replaceFirst('room-id=12345;', 'room-id=12345;source-room-id=999;'),
      );
      expect(line(store, 'msg-1').command, Command.clearMessage);
      expect(line(store, 'msg-1').moderator, isNull);
      async.elapse(const Duration(seconds: 30));
      expect(naming(store), ['Mira deleted a message from Ana.']);
      finish(store, async);
    });
  });

  test('a lifted ban comes after the ban it lifts', () {
    fakeAsync((async) {
      settings.chatDelay = 3;
      final store = moderatorChat(async);
      emit(async, _ban());
      sockets.single.receive(_clearchat());
      async.elapse(const Duration(milliseconds: 500));
      emit(async, _lift('unban'));
      async.elapse(const Duration(milliseconds: 400));
      expect(naming(store), ['Mira banned Ana.', 'Mira unbanned Ana.']);
      finish(store, async);
    });
  });

  test('other actions keep their separate line at once', () {
    fakeAsync((async) {
      final store = moderatorChat(async);
      emit(async, {
        'action': 'slow',
        'moderator_user_name': 'Mira',
        'slow': {'wait_time_seconds': 10},
      });
      emit(async, {
        'action': 'unban',
        'moderator_user_name': 'Mira',
        'unban': {'user_id': '33', 'user_name': 'Ana'},
      });
      async.elapse(const Duration(milliseconds: 400));
      expect(naming(store), [
        'Mira turned slow mode on.',
        'Mira unbanned Ana.',
      ]);
      expect(store.heldModAttributions, 0);
      finish(store, async);
    });
  });

  test('with mod actions off in chat, no name shows anywhere', () {
    fakeAsync((async) {
      settings.showModActionsInChat = false;
      final store = moderatorChat(async);
      arrive(async, _privmsg('msg-1'));
      emit(async, _delete('msg-1'));
      emit(async, _ban());
      arrive(async, _clearmsg('msg-1'));
      arrive(async, _clearchat());
      async.elapse(const Duration(seconds: 30));
      expect(line(store, 'msg-1').moderator, isNull);
      expect(naming(store), isEmpty);
      expect(notices(store), contains('Ana has been permanently banned.'));
      expect(store.heldModAttributions, 0);
      finish(store, async);
    });
  });

  test('with mod actions off in chat, a timeout and a clear stay '
      'generic', () {
    fakeAsync((async) {
      settings.showModActionsInChat = false;
      final store = moderatorChat(async);
      arrive(async, _privmsg('msg-1'));
      emit(async, _timeout());
      arrive(async, _clearchat(seconds: 600));
      expect(line(store, 'msg-1').restrictedBy, isNull);
      expect(aboutAna(store), ['Ana has been timed out for 10 minutes.']);
      emit(async, {'action': 'clear', 'moderator_user_name': 'Mira'});
      arrive(async, _clearAll);
      async.elapse(const Duration(seconds: 30));
      expect(notices(store), ['Chat was cleared by a moderator.']);
      finish(store, async);
    });
  });

  test('a clear that never meets its CLEARCHAT falls back to a line', () {
    fakeAsync((async) {
      final store = moderatorChat(async);
      emit(async, {'action': 'clear', 'moderator_user_name': 'Mira'});
      async.elapse(const Duration(seconds: 30));
      expect(naming(store), ['Mira cleared the chat.']);
      expect(store.heldModAttributions, 0);
      finish(store, async);
    });
  });

  test('a regular viewer sees Twitch\'s notices and holds nothing', () {
    fakeAsync((async) {
      final store = createTestChatStore(
        settings: settings,
        sockets: sockets,
        listenEvents: listen,
      );
      async.flushMicrotasks();
      arrive(async, _welcome);
      store.addMessages();
      arrive(async, _privmsg('msg-1'));
      arrive(async, _clearmsg('msg-1'));
      arrive(async, _clearchat(seconds: 600));
      expect(line(store, 'msg-1').moderator, isNull);
      expect(line(store, 'msg-1').restrictedBy, isNull);
      expect(
        notices(store),
        contains('Ana has been timed out for 10 minutes.'),
      );
      arrive(async, _clearAll);
      expect(notices(store), ['Chat was cleared by a moderator.']);
      expect(store.heldModAttributions, 0);
      finish(store, async);
    });
  });

  test('a ban wave keeps the held attributions bounded', () {
    fakeAsync((async) {
      final store = moderatorChat(async);
      sockets.single.receive(
        [
          for (var i = 0; i < 300; i++)
            _clearchat(userId: '${1000 + i}', login: 'user$i'),
        ].join('\r\n'),
      );
      async.elapse(const Duration(seconds: 1));
      expect(store.heldModAttributions, lessThanOrEqualTo(200));
      async.elapse(const Duration(seconds: 30));
      expect(store.heldModAttributions, 0);
      finish(store, async);
    });
  });
}
