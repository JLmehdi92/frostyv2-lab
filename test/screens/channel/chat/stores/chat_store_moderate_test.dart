import 'package:fake_async/fake_async.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mobx/mobx.dart' show ObservableList;
import 'package:mocktail/mocktail.dart';
import 'package:onset/apis/base_api_client.dart';
import 'package:onset/models/irc.dart';
import 'package:onset/models/user.dart';
import 'package:onset/screens/channel/chat/chat_commands.dart';
import 'package:onset/screens/channel/chat/moderation.dart';
import 'package:onset/screens/channel/chat/stores/chat_store.dart';
import 'package:onset/screens/settings/stores/settings_store.dart';
import 'package:onset/screens/settings/stores/user_store.dart';

import '../../../../helpers/chat_store_harness.dart';

class _MockUserStore extends Mock implements UserStore {}

const _welcome = ':tmi.twitch.tv 001 justinfan :Welcome, GLHF!';

void main() {
  late List<FakeSocket> sockets;
  late MockTwitchApi api;
  late bool refuse;

  setUpAll(TestWidgetsFlutterBinding.ensureInitialized);

  setUp(() {
    sockets = [];
    refuse = false;
    api = MockTwitchApi();
    when(
      () => api.deleteChatMessages(
        broadcasterId: any(named: 'broadcasterId'),
        moderatorId: any(named: 'moderatorId'),
        messageId: any(named: 'messageId'),
      ),
    ).thenAnswer((_) async {
      if (refuse) throw const ApiException('Forbidden', 403);
    });
  });

  ChatStore chat(FakeAsync async) {
    final user = _MockUserStore();
    when(
      () => user.details,
    ).thenReturn(const UserTwitch('1', 'mod', 'Mod', ''));
    when(() => user.blockedUsers).thenReturn(ObservableList.of([]));
    final store = createTestChatStore(
      settings: SettingsStore.fromJson({})
        ..showRecentMessages = false
        ..autoSyncChatDelay = false
        ..chatDelay = 0,
      sockets: sockets,
      api: api,
      user: user,
    );
    async.flushMicrotasks();
    sockets.single.receive(_welcome);
    async.elapse(const Duration(seconds: 1));
    return store;
  }

  Iterable<String> notices(ChatStore store) => [
    for (final m in [...store.messages, ...store.messageBuffer])
      if (m.command == Command.notice) m.message ?? '',
  ];

  ModerationOutcome? run(FakeAsync async, ChatStore store, {bool? sayInChat}) {
    ModerationOutcome? outcome;
    final future = sayInChat == null
        ? store.moderate(const DeleteMessageCommand('abc-123'))
        : store.moderate(
            const DeleteMessageCommand('abc-123'),
            sayInChat: sayInChat,
          );
    future.then((value) => outcome = value);
    async.elapse(const Duration(seconds: 1));
    return outcome;
  }

  void finish(ChatStore store, FakeAsync async) {
    store.dispose();
    async.elapse(const Duration(seconds: 30));
  }

  test('says the outcome in chat by default', () {
    fakeAsync((async) {
      final store = chat(async);
      final before = notices(store).length;
      final outcome = run(async, store);
      expect(outcome?.ok, isTrue);
      expect(notices(store).length, before + 1);
      expect(notices(store).last, outcome!.message);
      finish(store, async);
    });
  });

  test('says nothing in chat when asked not to, done or refused', () {
    fakeAsync((async) {
      final store = chat(async);
      final before = notices(store).toList();
      final done = run(async, store, sayInChat: false);
      expect(done?.ok, isTrue);
      refuse = true;
      final refused = run(async, store, sayInChat: false);
      expect(refused?.ok, isFalse);
      expect(refused!.message, isNotEmpty);
      expect(notices(store), before);
      finish(store, async);
    });
  });

  test('a cleared chat is confirmed by its chat line, a refusal says so', () {
    fakeAsync((async) {
      final store = chat(async);
      final before = notices(store).toList();
      ModerationOutcome? done;
      store.moderate(const ClearChatCommand()).then((value) => done = value);
      async.elapse(const Duration(seconds: 1));
      expect(done?.ok, isTrue);
      expect(notices(store), before);
      expect(notices(store), isNot(contains('You cleared the chat.')));

      refuse = true;
      ModerationOutcome? refused;
      store.moderate(const ClearChatCommand()).then((value) => refused = value);
      async.elapse(const Duration(seconds: 1));
      expect(refused?.ok, isFalse);
      expect(notices(store).last, refused!.message);
      finish(store, async);
    });
  });
}
