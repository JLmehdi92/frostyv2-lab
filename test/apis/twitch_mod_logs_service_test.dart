import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http_mock_adapter/http_mock_adapter.dart';
import 'package:onset/apis/twitch_mod_logs_service.dart';
import 'package:onset/apis/twitch_tv_session_interceptor.dart';
import 'package:onset/constants.dart';
import 'package:onset/models/twitch_tv_session.dart';

import '../fixtures/mod_logs_payloads.dart';

const _gql = 'https://gql.twitch.tv/gql';

const _credentials = TwitchTvCredentials(
  session: TwitchTvSession(
    accessToken: 'tv-token',
    userId: '1',
    deviceId: 'device-1',
  ),
  clientSessionId: 'session-1',
);

void main() {
  late Dio dio;
  late DioAdapter adapter;
  late TwitchModLogsService service;
  late List<RequestOptions> requests;

  setUp(() {
    dio = Dio(BaseOptions());
    adapter = DioAdapter(dio: dio);
    requests = [];
    dio.interceptors.add(
      InterceptorsWrapper(
        onRequest: (options, handler) {
          requests.add(options);
          handler.next(options);
        },
      ),
    );
    service = TwitchModLogsService(
      dio,
      timeout: const Duration(milliseconds: 200),
    );
  });

  void reply(Object? body, {int status = 200, Duration? delay}) =>
      adapter.onPost(
        _gql,
        (server) => server.reply(status, body, delay: delay),
        data: Matchers.any,
      );

  Future<ModMessageHistoryPage?> load({
    String channelId = '12345',
    String senderId = '33',
    String? cursor,
    CancelToken? cancelToken,
    void Function(String rejectedToken)? onRejected,
  }) => service.messagesBySender(
    channelId: channelId,
    senderId: senderId,
    credentials: _credentials,
    cursor: cursor,
    cancelToken: cancelToken,
    onRejected: onRejected,
  );

  group('request', () {
    test('a raw ViewerCardModLogsMessagesBySender query with the TV '
        'session', () async {
      reply(modLogsSamplePage);

      await load(cursor: 'cursor-page-1');

      final request = requests.single;
      expect(request.method, 'POST');
      expect(request.uri.toString(), _gql);
      expect(request.headers['Client-Id'], kTwitchTvClientId);
      expect(request.headers['Authorization'], 'OAuth tv-token');
      expect(request.headers['X-Device-Id'], 'device-1');
      expect(request.headers['Client-Session-Id'], 'session-1');
      expect(request.followRedirects, isFalse);
      final data = request.data as Map;
      expect(data['operationName'], 'ViewerCardModLogsMessagesBySender');
      expect(data.containsKey('extensions'), isFalse);
      final query = data['query'] as String;
      expect(query, startsWith('query ViewerCardModLogsMessagesBySender('));
      expect(query, isNot(startsWith('mutation')));
      for (final field in [
        'viewerCardModLogs(channelID: \$channelID, targetID: \$senderID)',
        'messages(first: ${TwitchModLogsService.pageSize}, after: \$cursor)',
        '... on ViewerCardModLogsMessagesConnection',
        '... on ViewerCardModLogsChatMessage',
        'isDeleted',
        'sentAt',
        '... on Emote { id }',
        'pageInfo { hasNextPage }',
      ]) {
        expect(query, contains(field));
      }
      expect(data['variables'], {
        'channelID': '12345',
        'senderID': '33',
        'cursor': 'cursor-page-1',
      });
    });

    test('the first page sends a null cursor', () async {
      reply(modLogsSamplePage);
      await load();
      expect((requests.single.data as Map)['variables']['cursor'], isNull);
    });

    test(
      'nothing is sent for ids or a cursor that are not Twitch ones',
      () async {
        reply(modLogsSamplePage);
        expect(await load(channelId: 'abc'), isNull);
        expect(await load(senderId: '33; drop'), isNull);
        expect(await load(cursor: 'line\nbreak'), isNull);
        expect(await load(cursor: ''), isNull);
        expect(requests, isEmpty);
      },
    );

    test('a user mutation is not what the TV interceptor sees', () async {
      reply(modLogsSamplePage);
      await load();
      expect(
        TwitchTvSessionInterceptor.isUserMutation(requests.single),
        isFalse,
      );
    });
  });

  group('parsing', () {
    test('a page: chat messages in order, deleted marked, emotes and '
        'cursor kept, mod actions skipped', () async {
      reply(modLogsSamplePage);

      final page = await load();

      expect(page, isNotNull);
      expect(page!.messages.map((m) => m.id), ['m-3', 'm-2', 'm-1']);
      expect(page.messages.map((m) => m.deleted), [false, true, false]);
      final first = page.messages.first;
      expect(first.sentAt, DateTime.utc(2026, 11, 3, 10));
      expect(first.sender?.id, '33');
      expect(first.sender?.login, 'troll');
      expect(first.sender?.displayName, 'Troll');
      expect(first.color, '#1E90FF');
      expect(first.badges.single, (setId: 'subscriber', version: '12'));
      expect(first.fragments.map((f) => f.text), ['hello ', 'Kappa']);
      expect(first.fragments.map((f) => f.emoteId), [null, '25']);
      expect(page.cursor, 'cursor-page-1');
      expect(page.hasMore, isTrue);
    });

    test('the last page has no more', () {
      final page = TwitchModLogsService.parsePage(
        modLogsPage([modLogsChatNode()], hasNextPage: false),
      );
      expect(page!.hasMore, isFalse);
      expect(page.messages, hasLength(1));
    });

    test('an empty history is a page, not a failure', () {
      final page = TwitchModLogsService.parsePage(
        modLogsPage(const [], cursor: null, hasNextPage: false),
      );
      expect(page, isNotNull);
      expect(page!.messages, isEmpty);
      expect(page.hasMore, isFalse);
    });

    test('more pages without a cursor stop instead of looping', () {
      final page = TwitchModLogsService.parsePage(
        modLogsPage([modLogsChatNode()], cursor: null),
      );
      expect(page!.hasMore, isFalse);
    });

    test('unknown, missing or odd fields are skipped, not thrown', () {
      final page = TwitchModLogsService.parsePage(
        modLogsPage([
          null,
          'text',
          {'__typename': 'SomethingNew', 'id': 'x'},
          {'__typename': 'ViewerCardModLogsChatMessage'},
          {
            'id': 'm-9',
            'sentAt': '2026-11-01T00:00:00Z',
            'content': {'text': 'no typename, no fragments'},
            'sender': {'id': 33, 'login': 'troll'},
            'senderBadges': 'none',
            'isDeleted': 'yes',
          },
        ]),
      );
      expect(page!.messages.single.id, 'm-9');
      expect(page.messages.single.deleted, isFalse);
      expect(page.messages.single.sender?.id, isNull);
      expect(page.messages.single.badges, isEmpty);
      expect(page.messages.single.fragments.single.text, contains('no'));
    });
  });

  group('refusals are null, quietly', () {
    for (final (name, body) in [
      ('a GQL error', modLogsGqlError),
      ('not a moderator (null logs)', modLogsNotModerator),
      ('the error branch of the union', modLogsErrorUnion),
      ('no data', const {'data': null}),
      ('a list', const ['garbled']),
      ('a string', 'garbled'),
      (
        'edges that are not a list',
        const {
          'data': {
            'viewerCardModLogs': {
              'messages': {'edges': 'none'},
            },
          },
        },
      ),
    ]) {
      test(name, () async {
        reply(body);
        expect(await load(), isNull);
      });
    }

    test('a 401 tells the TV session its token was rejected', () async {
      reply({'error': 'Unauthorized'}, status: 401);
      final rejected = <String>[];
      expect(await load(onRejected: rejected.add), isNull);
      expect(rejected, ['tv-token']);
    });

    test('a server error is not a rejected token', () async {
      reply({'error': 'oops'}, status: 500);
      final rejected = <String>[];
      expect(await load(onRejected: rejected.add), isNull);
      expect(rejected, isEmpty);
    });

    test('a cancelled request is null', () async {
      reply(modLogsSamplePage, delay: const Duration(milliseconds: 100));
      final cancel = CancelToken();
      final loading = load(cancelToken: cancel);
      cancel.cancel();
      expect(await loading, isNull);
    });

    test('it waits 4 seconds by default, like the join history', () {
      expect(TwitchModLogsService(dio).timeout, const Duration(seconds: 4));
    });

    test('no answer in time', () async {
      reply(modLogsSamplePage, delay: const Duration(seconds: 2));
      expect(await load(), isNull);
    });
  });

  group('counts', () {
    Future<ModLogCounts?> counts({
      String channelId = '12345',
      String targetId = '33',
      void Function(String rejectedToken)? onRejected,
    }) => service.counts(
      channelId: channelId,
      targetId: targetId,
      credentials: _credentials,
      onRejected: onRejected,
    );

    test('a raw count query of the messages, timeouts and bans, with the TV '
        'session', () async {
      reply(modLogsCounts());

      await counts();

      final request = requests.single;
      expect(request.uri.toString(), _gql);
      expect(request.headers['Authorization'], 'OAuth tv-token');
      expect(request.headers['Client-Id'], kTwitchTvClientId);
      final data = request.data as Map;
      expect(data['operationName'], 'ViewerCardModLogsCounts');
      final query = data['query'] as String;
      expect(query, startsWith('query ViewerCardModLogsCounts('));
      for (final field in [
        'viewerCardModLogs(channelID: \$channelID, targetID: \$targetID)',
        'messages(first: ${TwitchModLogsService.countLimit}, '
            'excludeModActions: true)',
        '... on ViewerCardModLogsMessagesConnection { count '
            'pageInfo { hasNextPage } }',
        'timeouts: targetedActions('
            'first: ${TwitchModLogsService.actionCountLimit}, type: TIMEOUT)',
        'bans: targetedActions('
            'first: ${TwitchModLogsService.actionCountLimit}, type: BAN)',
        '... on ModLogsTargetedActionsConnection { count '
            'pageInfo { hasNextPage } }',
      ]) {
        expect(query, contains(field));
      }
      expect(query, isNot(contains('edges')));
      expect(data['variables'], {'channelID': '12345', 'targetID': '33'});
      expect(TwitchTvSessionInterceptor.isUserMutation(request), isFalse);
    });

    test('the counts are parsed', () async {
      reply(modLogsCounts());
      final parsed = await counts();
      expect(parsed?.messages, 1284);
      expect(parsed?.moreMessages, isFalse);
      expect(parsed?.timeouts, 3);
      expect(parsed?.bans, 1);
    });

    test('a full first thousand says there are more', () {
      final parsed = TwitchModLogsService.parseCounts(
        modLogsCounts(messages: 1000, hasNextPage: true),
      );
      expect(parsed?.messages, 1000);
      expect(parsed?.moreMessages, isTrue);
    });

    for (final (name, messages, hasNextPage) in [
      ('a count above the thousand asked', 1284, true),
      ('a full thousand with no next page', 1000, false),
      ('a count under the thousand with a next page', 12, true),
    ]) {
      test('$name is exact', () {
        final parsed = TwitchModLogsService.parseCounts(
          modLogsCounts(messages: messages, hasNextPage: hasNextPage),
        );
        expect(parsed?.messages, messages);
        expect(parsed?.moreMessages, isFalse);
      });
    }

    test('full action counts with a next page say there are more', () {
      final parsed = TwitchModLogsService.parseCounts(
        modLogsCounts(
          timeouts: 99,
          moreTimeouts: true,
          bans: 99,
          moreBans: true,
        ),
      );
      expect(parsed?.timeouts, 99);
      expect(parsed?.moreTimeouts, isTrue);
      expect(parsed?.bans, 99);
      expect(parsed?.moreBans, isTrue);
    });

    test('action counts under the cap are exact', () {
      final parsed = TwitchModLogsService.parseCounts(
        modLogsCounts(timeouts: 12, moreTimeouts: true, bans: 99),
      );
      expect(parsed?.moreTimeouts, isFalse);
      expect(parsed?.moreBans, isFalse);
    });

    test('missing action counts are null, the message count stays', () {
      final parsed = TwitchModLogsService.parseCounts(
        modLogsCounts(timeouts: null, bans: 'two'),
      );
      expect(parsed?.messages, 1284);
      expect(parsed?.timeouts, isNull);
      expect(parsed?.bans, isNull);
    });

    for (final (name, body) in [
      ('a missing message count', modLogsCounts(messages: null)),
      ('a message count that is not a number', modLogsCounts(messages: '9')),
      ('a negative count', modLogsCounts(messages: -1)),
      ('not a moderator (null logs)', modLogsNotModerator),
      ('the error branch of the union', modLogsErrorUnion),
      ('a GQL error', modLogsGqlError),
      ('a string', 'garbled'),
    ]) {
      test('$name is null', () async {
        reply(body);
        expect(await counts(), isNull);
      });
    }

    test('nothing is sent for ids that are not Twitch ones', () async {
      reply(modLogsCounts());
      expect(await counts(channelId: 'abc'), isNull);
      expect(await counts(targetId: '33; drop'), isNull);
      expect(requests, isEmpty);
    });

    test('a 401 tells the TV session its token was rejected', () async {
      reply({'error': 'Unauthorized'}, status: 401);
      final rejected = <String>[];
      expect(await counts(onRejected: rejected.add), isNull);
      expect(rejected, ['tv-token']);
    });

    test('no answer in time is null', () async {
      reply(modLogsCounts(), delay: const Duration(seconds: 2));
      expect(await counts(), isNull);
    });
  });
}
