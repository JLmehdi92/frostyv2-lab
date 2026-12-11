import 'package:fake_async/fake_async.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:onset/screens/channel/chat/stores/chat_store.dart';
import 'package:onset/screens/settings/stores/settings_store.dart';

import '../../../../helpers/chat_store_harness.dart';

const _welcome = ':tmi.twitch.tv 001 justinfan :Welcome, GLHF!';

String _privmsg(String id) =>
    '@badge-info=;badges=;color=#00FF00;display-name=Ana;emotes=;'
    'id=$id;room-id=12345;tmi-sent-ts=1;user-id=33 '
    ':ana!ana@ana.tmi.twitch.tv PRIVMSG #channel :hello $id';

void main() {
  late List<FakeSocket> sockets;

  setUpAll(TestWidgetsFlutterBinding.ensureInitialized);

  setUp(() => sockets = []);

  ChatStore chat(FakeAsync async) {
    final store = createTestChatStore(
      settings: SettingsStore.fromJson({})
        ..showRecentMessages = false
        ..autoSyncChatDelay = false
        ..chatDelay = 0,
      sockets: sockets,
    );
    async.flushMicrotasks();
    sockets.single.receive(_welcome);
    async.elapse(const Duration(seconds: 1));
    return store;
  }

  bool shown(ChatStore store, String id) =>
      store.messages.any((m) => m.tags['id'] == id);

  void finish(ChatStore store, FakeAsync async) {
    store.dispose();
    async.elapse(const Duration(seconds: 30));
  }

  test('a held chat keeps new lines aside, then shows them on release', () {
    fakeAsync((async) {
      final store = chat(async);
      store.holdScroll(true);
      sockets.single.receive(_privmsg('a'));
      async.elapse(const Duration(seconds: 2));
      expect(shown(store, 'a'), isFalse);
      expect(store.messageBuffer.map((m) => m.tags['id']), contains('a'));
      store.holdScroll(false);
      expect(store.messages.last.tags['id'], 'a');
      expect(store.messageBuffer, isEmpty);
      finish(store, async);
    });
  });

  test('two holds need two releases', () {
    fakeAsync((async) {
      final store = chat(async);
      store
        ..holdScroll(true)
        ..holdScroll(true);
      sockets.single.receive(_privmsg('a'));
      async.elapse(const Duration(seconds: 1));
      store.holdScroll(false);
      async.elapse(const Duration(seconds: 1));
      expect(shown(store, 'a'), isFalse);
      store.holdScroll(false);
      expect(shown(store, 'a'), isTrue);
      finish(store, async);
    });
  });

  test('a release without a hold changes nothing', () {
    fakeAsync((async) {
      final store = chat(async);
      store.holdScroll(false);
      sockets.single.receive(_privmsg('a'));
      async.elapse(const Duration(seconds: 1));
      expect(shown(store, 'a'), isTrue);
      finish(store, async);
    });
  });
}
