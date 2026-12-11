import 'package:fake_async/fake_async.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';
import 'package:onset/apis/bttv_api.dart';
import 'package:onset/apis/ffz_api.dart';
import 'package:onset/apis/seventv_api.dart';
import 'package:onset/screens/channel/chat/stores/chat_tabs_store.dart';
import 'package:onset/screens/settings/stores/settings_store.dart';
import 'package:onset/stores/global_assets_store.dart';

import '../../../../helpers/chat_store_harness.dart';

class _MockBTTVApi extends Mock implements BTTVApi {}

class _MockFFZApi extends Mock implements FFZApi {}

class _MockSevenTVApi extends Mock implements SevenTVApi {}

class _MockGlobalAssetsStore extends Mock implements GlobalAssetsStore {}

const _welcome = ':tmi.twitch.tv 001 justinfan :Welcome, GLHF!';

String _privmsg(String id) =>
    '@badge-info=;badges=;color=#00FF00;display-name=Ana;emotes=;'
    'id=$id;room-id=12345;tmi-sent-ts=1;user-id=33 '
    ':ana!ana@ana.tmi.twitch.tv PRIVMSG #channel :hello $id';

void main() {
  late List<FakeSocket> sockets;

  setUpAll(TestWidgetsFlutterBinding.ensureInitialized);

  setUp(() => sockets = []);

  ChatTabsStore merged(FakeAsync async) {
    final settings = SettingsStore.fromJson({})
      ..showRecentMessages = false
      ..autoSyncChatDelay = false
      ..chatDelay = 0
      ..keepScreenAwake = false
      ..persistChatTabs = false;
    final api = MockTwitchApi();
    when(() => api.getUser(id: any(named: 'id'))).thenThrow(Exception('x'));
    final tabs = ChatTabsStore(
      twitchApi: api,
      bttvApi: _MockBTTVApi(),
      ffzApi: _MockFFZApi(),
      sevenTVApi: _MockSevenTVApi(),
      authStore: MockAuthStore(),
      settingsStore: settings,
      globalAssetsStore: _MockGlobalAssetsStore(),
      primaryChannelId: '12345',
      primaryChannelLogin: 'channel',
      primaryDisplayName: 'Channel',
      createChatStore: (_, _) =>
          createTestChatStore(settings: settings, sockets: sockets),
    );
    async.flushMicrotasks();
    sockets.first.receive(_welcome);
    async.elapse(const Duration(seconds: 1));
    tabs.toggleMergedMode();
    return tabs;
  }

  bool shown(ChatTabsStore tabs, String id) =>
      tabs.mergedMessages.any((m) => m.ircMessage.tags['id'] == id);

  void finish(ChatTabsStore tabs, FakeAsync async) {
    tabs.toggleMergedMode();
    for (final tab in tabs.tabs) {
      tab.chatStore?.dispose();
    }
    tabs.mergedScrollController.dispose();
    async.elapse(const Duration(seconds: 30));
  }

  test('a held merged chat keeps new lines aside, then shows them on '
      'release', () {
    fakeAsync((async) {
      final tabs = merged(async);
      tabs.holdMergedScroll(true);
      sockets.first.receive(_privmsg('a'));
      async.elapse(const Duration(seconds: 2));
      expect(
        tabs.tabs.single.chatStore!.messages.map((m) => m.tags['id']),
        contains('a'),
      );
      expect(shown(tabs, 'a'), isFalse);
      tabs.holdMergedScroll(false);
      expect(shown(tabs, 'a'), isTrue);
      finish(tabs, async);
    });
  });

  test('two holds need two releases', () {
    fakeAsync((async) {
      final tabs = merged(async);
      tabs
        ..holdMergedScroll(true)
        ..holdMergedScroll(true);
      sockets.first.receive(_privmsg('a'));
      async.elapse(const Duration(seconds: 1));
      tabs.holdMergedScroll(false);
      async.elapse(const Duration(seconds: 1));
      expect(shown(tabs, 'a'), isFalse);
      tabs.holdMergedScroll(false);
      expect(shown(tabs, 'a'), isTrue);
      finish(tabs, async);
    });
  });

  test('a release without a hold changes nothing', () {
    fakeAsync((async) {
      final tabs = merged(async);
      tabs.holdMergedScroll(false);
      sockets.first.receive(_privmsg('a'));
      async.elapse(const Duration(seconds: 1));
      expect(shown(tabs, 'a'), isTrue);
      tabs.holdMergedScroll(true);
      sockets.first.receive(_privmsg('b'));
      async.elapse(const Duration(seconds: 1));
      expect(shown(tabs, 'b'), isFalse);
      finish(tabs, async);
    });
  });

  test('a moderator named on a shown line redraws the merged chat', () {
    fakeAsync((async) {
      final tabs = merged(async);
      sockets.first.receive(_privmsg('a'));
      async.elapse(const Duration(seconds: 1));
      final line = tabs.mergedMessages
          .singleWhere((m) => m.ircMessage.tags['id'] == 'a')
          .ircMessage;
      final before = tabs.mergedMessages;
      async.elapse(const Duration(seconds: 1));
      expect(tabs.mergedMessages, same(before));
      line.restrictedBy = (moderator: 'Mira', reason: '');
      async.elapse(const Duration(seconds: 1));
      expect(tabs.mergedMessages, isNot(same(before)));
      finish(tabs, async);
    });
  });

  test('a line id a tab removed stays out of the merged chat, whichever '
      'tab holds a copy', () {
    fakeAsync((async) {
      final tabs = merged(async);
      sockets.first.receive(_privmsg('a'));
      async.elapse(const Duration(seconds: 1));
      expect(shown(tabs, 'a'), isTrue);
      tabs.tabs.single.chatStore!.removedLineIds.add('a');
      sockets.first.receive(_privmsg('b'));
      async.elapse(const Duration(seconds: 1));
      expect(shown(tabs, 'a'), isFalse);
      expect(shown(tabs, 'b'), isTrue);
      finish(tabs, async);
    });
  });
}
