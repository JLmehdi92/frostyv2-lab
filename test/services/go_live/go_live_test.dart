import 'dart:async';

import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';
import 'package:onset/apis/base_api_client.dart';
import 'package:onset/apis/twitch_api.dart';
import 'package:onset/l10n/l10n.dart';
import 'package:onset/models/stream.dart';
import 'package:onset/models/user.dart';
import 'package:onset/services/go_live/go_live.dart';
import 'package:onset/services/go_live/go_live_worker.dart';
import 'package:onset/services/notifications/activity_log.dart';
import 'package:shared_preferences/shared_preferences.dart';

class MockTwitchApi extends Mock implements TwitchApi {}

StreamTwitch _stream(
  String id, {
  String title = 'Title',
  String game = 'Game',
  String startedAt = '',
}) =>
    StreamTwitch(id, 'user$id', 'User$id', '1', game, title, 10, startedAt, '');

void main() {
  group('newlyLive', () {
    test('only those not live last time', () {
      expect(
        newlyLive(
          wasLive: {'1'},
          live: [_stream('1'), _stream('2')],
        ).map((s) => s.userId),
        ['2'],
      );
    });

    test('nothing before a first check', () {
      expect(newlyLive(wasLive: null, live: [_stream('1')]), isEmpty);
    });

    test('not a broadcast already announced', () {
      expect(
        newlyLive(
          wasLive: {},
          live: [
            _stream('1', startedAt: '2026-10-20T10:00:00Z'),
            _stream('2', startedAt: '2026-10-20T11:00:00Z'),
          ],
          announced: {'1': '2026-10-20T10:00:00Z', '2': '2026-10-19T09:00:00Z'},
        ).map((s) => s.userId),
        ['2'],
      );
    });

    test('not the muted channels', () {
      expect(
        newlyLive(
          wasLive: {},
          live: [_stream('1'), _stream('2')],
          muted: {'1'},
        ).map((s) => s.userId),
        ['2'],
      );
    });
  });

  test('a notice names the channel, its title and game', () {
    final notice = goLiveNotice(
      _stream('1', title: ' Speedruns ', game: 'Celeste'),
    );
    expect(notice.title, 'User1 is live');
    expect(notice.body, 'Speedruns · Celeste');
    expect(notice.login, 'user1');
    expect(
      goLiveNotice(_stream('3', startedAt: '2026-10-20T10:00:00Z')).startedAt,
      '2026-10-20T10:00:00Z',
    );
    expect(goLiveNotice(_stream('2', title: '', game: '')).body, '');
  });

  test('a go-live is listed in Activity once per broadcast', () {
    final at = DateTime.utc(2026, 10, 20, 12);
    final notice = goLiveNotice(
      _stream('1', title: 'Speedruns', startedAt: '2026-10-20T11:59:00Z'),
    );
    final entry = goLiveEntry(notice, at);
    expect(entry.id, 'live:1:2026-10-20T11:59:00Z');
    expect(entry.kind, ActivityKind.live);
    expect(entry.title, 'User1 is live');
    expect(entry.body, 'Speedruns · Game');
    expect(entry.login, 'user1');
    expect(entry.at, at);
    expect(entry.read, isFalse);
  });

  group('checkGoLive', () {
    late MockTwitchApi api;
    late GoLivePrefs prefs;
    late List<(List<GoLiveNotice>, int)> notified;

    // On the fixtures' day: with the real clock their 2026-10-20 broadcasts
    // turned "older than a day" and were forgotten.
    Future<int> check() => checkGoLive(
      api: api,
      prefs: prefs,
      notify: (notices, more) async => notified.add((notices, more)),
      now: () => DateTime.utc(2026, 10, 20, 12),
    );

    void followedLive(List<StreamTwitch> streams, {String? cursor}) => when(
      () => api.getFollowedStreams(id: '7', cursor: cursor, first: 100),
    ).thenAnswer((_) async => StreamsTwitch(streams, const {}));

    setUp(() async {
      SharedPreferences.setMockInitialValues({});
      api = MockTwitchApi();
      prefs = await GoLivePrefs.load();
      await prefs.setEnabled(true);
      await prefs.setUserId('7');
      notified = [];
    });

    test('off or logged out: nothing is asked', () async {
      await prefs.setEnabled(false);
      expect(await check(), 0);
      await prefs.setEnabled(true);
      await prefs.setUserId(null);
      expect(await check(), 0);
      verifyNever(
        () => api.getFollowedStreams(
          id: any(named: 'id'),
          cursor: any(named: 'cursor'),
          first: any(named: 'first'),
        ),
      );
    });

    test('announced channels carry their avatar from Helix', () async {
      followedLive([_stream('1')]);
      await check();
      when(() => api.getUsersByIds(['2'])).thenAnswer(
        (_) async => const [
          UserTwitch(
            '2',
            'user2',
            'User2',
            'https://static-cdn.jtvnw.net/jtv_user_pictures/a.png',
          ),
        ],
      );
      followedLive([_stream('1'), _stream('2')]);
      await check();
      expect(
        notified.single.$1.single.avatarUrl,
        'https://static-cdn.jtvnw.net/jtv_user_pictures/a.png',
      );
    });

    test('a failed avatar lookup still announces', () async {
      followedLive([_stream('1')]);
      await check();
      when(() => api.getUsersByIds(any())).thenThrow(Exception('helix'));
      followedLive([_stream('1'), _stream('2')]);
      await check();
      expect(notified.single.$1.single.avatarUrl, isNull);
    });

    test('the first check only remembers, later ones announce', () async {
      followedLive([_stream('1')]);
      expect(await check(), 0);
      expect(notified, isEmpty);
      expect(prefs.seen, {'1'});

      followedLive([_stream('1'), _stream('2')]);
      expect(await check(), 1);
      expect(notified.single.$1.single.login, 'user2');

      // Still live: not announced again; gone offline: forgotten.
      followedLive([_stream('2')]);
      expect(await check(), 0);
      expect(prefs.seen, {'2'});
    });

    test('reads every page', () async {
      await prefs.setSeen({});
      when(() => api.getFollowedStreams(id: '7', first: 100)).thenAnswer(
        (_) async => StreamsTwitch([_stream('1')], const {'cursor': 'c1'}),
      );
      when(
        () => api.getFollowedStreams(id: '7', cursor: 'c1', first: 100),
      ).thenAnswer((_) async => StreamsTwitch([_stream('2')], const {}));

      expect(await check(), 2);
      expect(prefs.seen, {'1', '2'});
    });

    test('a burst is capped, the rest summed up', () async {
      await prefs.setSeen({});
      followedLive([for (var i = 0; i < 8; i++) _stream('$i')]);
      expect(await check(), 8);
      expect(notified.single.$1, hasLength(kMaxGoLiveNotices));
      expect(notified.single.$2, 3);
    });

    test('a channel with its bell off is not announced', () async {
      await prefs.setSeen({});
      await prefs.setMuted('1', true);
      await prefs.setMuted('3', true);
      await prefs.setMuted('3', false);
      expect(prefs.muted, {'1'});
      followedLive([_stream('1'), _stream('2')]);
      expect(await check(), 1);
      expect(notified.single.$1.single.userId, '2');
    });

    test('a broadcast seen going off and back on is announced once', () async {
      await prefs.setSeen({});
      final first = _stream('1', startedAt: '2026-10-20T10:00:00Z');
      followedLive([first]);
      expect(await check(), 1);
      followedLive([]);
      expect(await check(), 0);
      followedLive([first]);
      expect(await check(), 0);
      // A new broadcast is.
      followedLive([]);
      await check();
      followedLive([_stream('1', startedAt: '2026-10-20T12:00:00Z')]);
      expect(await check(), 1);
      expect(notified, hasLength(2));
    });

    test(
      'a broadcast live at the first check is not announced later',
      () async {
        final ongoing = _stream('1', startedAt: '2026-10-20T10:00:00Z');
        followedLive([ongoing]);
        expect(await check(), 0);
        followedLive([]);
        await check();
        followedLive([ongoing]);
        expect(await check(), 0);
        expect(notified, isEmpty);
      },
    );

    test('announced broadcasts older than a day are forgotten', () async {
      await prefs.setAnnounced({
        '1': '2026-10-18T10:00:00Z',
        '2': '2026-10-20T09:00:00Z',
      });
      await prefs.setSeen({});
      followedLive([]);
      await checkGoLive(
        api: api,
        prefs: prefs,
        notify: (_, _) async {},
        now: () => DateTime.utc(2026, 10, 20, 12),
      );
      expect(prefs.announced, {'2': '2026-10-20T09:00:00Z'});
    });

    test('skipped when another check ran within minGap', () async {
      await prefs.setSeen({});
      followedLive([_stream('1')]);
      var now = DateTime.utc(2026, 10, 20, 12);
      Future<int> gapped() => checkGoLive(
        api: api,
        prefs: prefs,
        notify: (notices, more) async => notified.add((notices, more)),
        minGap: const Duration(seconds: 60),
        now: () => now,
      );
      expect(await gapped(), 1);
      expect(prefs.checkedAt!.isAtSameMomentAs(now), isTrue);
      now = now.add(const Duration(seconds: 30));
      followedLive([_stream('1'), _stream('2')]);
      expect(await gapped(), 0);
      verify(() => api.getFollowedStreams(id: '7', first: 100)).called(1);
      now = now.add(const Duration(seconds: 31));
      expect(await gapped(), 1);
    });

    test('a failed read keeps the last state', () async {
      await prefs.setSeen({'1'});
      when(
        () => api.getFollowedStreams(
          id: '7',
          cursor: any(named: 'cursor'),
          first: 100,
        ),
      ).thenThrow(const NetworkException('offline'));
      await expectLater(check(), throwsA(isA<NetworkException>()));
      expect(prefs.seen, {'1'});
    });

    test('a notice that fails is announced again next time', () async {
      await prefs.setSeen({});
      followedLive([_stream('1')]);
      await expectLater(
        checkGoLive(
          api: api,
          prefs: prefs,
          notify: (_, _) async => throw StateError('plugin'),
        ),
        throwsStateError,
      );
      expect(prefs.seen, isEmpty);
      expect(await check(), 1);
    });

    test(
      'turning it on again does not announce what happened while off',
      () async {
        await prefs.setSeen({'1'});
        await prefs.setEnabled(false);
        await prefs.setEnabled(true);
        expect(prefs.seen, isNull);
      },
    );

    test('another viewer starts over', () async {
      await prefs.setSeen({'1'});
      await prefs.setUserId('8');
      expect(prefs.seen, isNull);
    });
  });

  group('checkGoLiveInApp', () {
    late MockTwitchApi api;
    late GoLivePrefs prefs;
    var now = DateTime.utc(2026, 10, 20, 12);

    Future<int> check({bool loggedIn = true}) => checkGoLiveInApp(
      api: api,
      prefs: prefs,
      loggedIn: loggedIn,
      notify: (_, _) async {},
      now: () => now,
    );

    setUp(() async {
      SharedPreferences.setMockInitialValues({});
      api = MockTwitchApi();
      prefs = await GoLivePrefs.load();
      await prefs.setEnabled(true);
      await prefs.setUserId('7');
      await prefs.setSeen({});
      when(
        () => api.getFollowedStreams(id: '7', first: 100),
      ).thenAnswer((_) async => StreamsTwitch([_stream('1')], const {}));
    });

    test('logged out: nothing is asked', () async {
      expect(await check(loggedIn: false), 0);
      verifyNever(
        () => api.getFollowedStreams(
          id: any(named: 'id'),
          cursor: any(named: 'cursor'),
          first: any(named: 'first'),
        ),
      );
    });

    test('announces, and skips right after another check', () async {
      expect(await check(), 1);
      now = now.add(kGoLiveMinGap ~/ 2);
      await prefs.setSeen({});
      expect(await check(), 0);
      now = now.add(kGoLiveMinGap);
      expect(await check(), 1);
    });
  });

  group('runGoLiveTask', () {
    late MockTwitchApi api;
    late GoLivePrefs prefs;
    late List<String> problems;
    late List<Object> reported;
    String? token;
    late DateTime now;

    // The background task runs about every 15 minutes.
    Future<bool> run() {
      now = now.add(const Duration(minutes: 15));
      return runGoLiveTask(
        readToken: () async => token,
        buildApi: (_) => api,
        prefs: prefs,
        notify: (_, _) async {},
        notifyProblem: (message) async => problems.add(message),
        report: (error, _) => reported.add(error),
        now: () => now,
      );
    }

    void answer(Object error) => when(
      () => api.getFollowedStreams(
        id: '7',
        cursor: any(named: 'cursor'),
        first: 100,
      ),
    ).thenThrow(error);

    setUp(() async {
      SharedPreferences.setMockInitialValues({});
      api = MockTwitchApi();
      prefs = await GoLivePrefs.load();
      await prefs.setEnabled(true);
      await prefs.setUserId('7');
      problems = [];
      reported = [];
      token = 'token';
      now = DateTime.utc(2026, 10, 20, 12);
    });

    test('no token (logged out): done, nothing asked', () async {
      token = null;
      expect(await run(), isTrue);
      verifyNever(
        () => api.getFollowedStreams(
          id: any(named: 'id'),
          cursor: any(named: 'cursor'),
          first: any(named: 'first'),
        ),
      );
    });

    test('a refused token pauses and says so once', () async {
      answer(const UnauthorizedException('expired'));
      expect(await run(), isTrue);
      expect(await run(), isTrue);
      expect(problems, [kGoLiveLoggedOut]);
      expect(prefs.problem, kGoLiveLoggedOut);

      when(
        () => api.getFollowedStreams(id: '7', first: 100),
      ).thenAnswer((_) async => const StreamsTwitch([], {}));
      expect(await run(), isTrue);
      expect(prefs.problem, isNull);
    });

    test(
      'with the app in French, the background run posts French notices',
      () async {
        SharedPreferences.setMockInitialValues({
          // French picked in the app, on an English device.
          'settings': '{"appLanguage":"fr"}',
          kUiLanguagePrefsKey: 'fr',
          'go_live_enabled': true,
          'go_live_user_id': '7',
          'go_live_seen': <String>[],
        });
        addTearDown(() => L10n.use(const Locale('en')));
        final store = await SharedPreferences.getInstance();
        // As the isolate does before its first notice.
        final l = await useBackgroundLanguage(store, const [Locale('en')]);
        when(() => api.getFollowedStreams(id: '7', first: 100)).thenAnswer(
          (_) async =>
              StreamsTwitch([_stream('9', title: 'Speedrun')], const {}),
        );
        final posted = <GoLiveNotice>[];
        expect(
          await runGoLiveTask(
            readToken: () async => 'token',
            buildApi: (_) => api,
            prefs: GoLivePrefs(store),
            notify: (notices, _) async => posted.addAll(notices),
            notifyProblem: (_) async {},
            report: (error, _) => reported.add(error),
            now: () => now,
          ),
          isTrue,
        );
        expect(posted.single.title, 'User9 est en direct');
        expect(posted.single.body, 'Game · Speedrun');
        // The paused notice too.
        expect(l.notifGoLivePaused, 'Notifications de live en pause');
        expect(
          l.goLiveLogInAgain,
          'Reconnectez-vous pour recevoir les notifications de live.',
        );
      },
    );

    test('done without asking right after the app checked', () async {
      await prefs.setProblem(kGoLiveLoggedOut);
      await prefs.setCheckedAt(
        now.add(const Duration(minutes: 15) - kGoLiveMinGap ~/ 2),
      );
      expect(await run(), isTrue);
      // A skipped check says nothing about the token.
      expect(prefs.problem, kGoLiveLoggedOut);
      verifyNever(
        () => api.getFollowedStreams(
          id: any(named: 'id'),
          cursor: any(named: 'cursor'),
          first: any(named: 'first'),
        ),
      );
    });

    test('the app checking while the token is read wins', () async {
      await prefs.setProblem(kGoLiveLoggedOut);
      final result = await runGoLiveTask(
        readToken: () async {
          // The app's own check claims the slot meanwhile.
          await prefs.setCheckedAt(now);
          return token;
        },
        buildApi: (_) => api,
        prefs: prefs,
        notify: (_, _) async {},
        notifyProblem: (message) async => problems.add(message),
        report: (error, _) => reported.add(error),
        now: () => now.add(const Duration(seconds: 1)),
      );
      expect(result, isTrue);
      verifyNever(
        () => api.getFollowedStreams(
          id: any(named: 'id'),
          cursor: any(named: 'cursor'),
          first: any(named: 'first'),
        ),
      );
      // Skipped, so it says nothing about the token.
      expect(prefs.problem, kGoLiveLoggedOut);
    });

    test('offline: retried later without a report', () async {
      answer(const NetworkException('offline'));
      expect(await run(), isFalse);
      expect(reported, isEmpty);
    });

    test('a connection dropped midway: retried later and reported, as it '
        'always was', () async {
      // Read by a screen as a network error, but not a NetworkException.
      answer(
        const ApiException(
          'Connection reset by peer',
          null,
          null,
          ApiErrorKind.network,
        ),
      );
      expect(await run(), isFalse);
      expect(reported.single, isA<ApiException>());
    });

    test('anything else: retried later and reported', () async {
      answer(StateError('changed'));
      expect(await run(), isFalse);
      expect(reported.single, isA<StateError>());
    });
  });

  group('rich notices', () {
    test('one notice per broadcast: the same one replaces, a new one adds', () {
      final first = goLiveNotice(
        _stream('1', startedAt: '2026-10-20T10:00:00Z'),
      );
      final again = goLiveNotice(
        _stream('1', startedAt: '2026-10-20T10:00:00Z'),
      );
      final next = goLiveNotice(
        _stream('1', startedAt: '2026-10-21T10:00:00Z'),
      );
      expect(goLiveNoticeId(first), goLiveNoticeId(again));
      expect(goLiveNoticeId(first), isNot(goLiveNoticeId(next)));
      expect(goLiveNoticeId(first), greaterThanOrEqualTo(0));
    });

    test('ids are a stable FNV-1a hash, clear of the reserved ids', () {
      expect(
        goLiveNoticeId(
          goLiveNotice(_stream('1', startedAt: '2026-10-20T10:00:00Z')),
        ),
        2060008848,
      );
      expect(
        goLiveNoticeId(
          goLiveNotice(_stream('1', startedAt: '2026-10-21T10:00:00Z')),
        ),
        1774981295,
      );
      expect(goLiveNoticeIdOf('12345|'), 1335181868);
      expect(kGoLiveReservedIds, {0, 1, 2});
      for (var i = 0; i < 5000; i++) {
        expect(kGoLiveReservedIds, isNot(contains(goLiveNoticeIdOf('$i|x'))));
      }
    });

    test('the category art comes from Twitch, only for a real category', () {
      expect(
        goLiveCategoryArtUrl(goLiveNotice(_stream('1'))),
        'https://static-cdn.jtvnw.net/ttv-boxart/1-144x192.jpg',
      );
      final none = StreamTwitch('1', 'a', 'A', '', '', 'T', 1, '', '');
      expect(goLiveCategoryArtUrl(goLiveNotice(none)), isNull);
      expect(isTwitchImageUrl('https://evil.example/x.png'), isFalse);
      expect(isTwitchImageUrl('http://static-cdn.jtvnw.net/x.png'), isFalse);
    });

    test('the avatar is the large icon and the art the big picture', () {
      final bytes = Uint8List.fromList([1, 2, 3]);
      final details = GoLiveNotifications.detailsForNotice(
        L10n.english,
        avatar: bytes,
        categoryArt: bytes,
      ).android!;
      expect(details.largeIcon, isA<ByteArrayAndroidBitmap>());
      expect(details.styleInformation, isA<BigPictureStyleInformation>());
      expect(details.groupKey, 'onset.goLive');
      final plain = GoLiveNotifications.detailsForNotice(L10n.english).android!;
      expect(plain.largeIcon, isNull);
      expect(plain.styleInformation, isNull);
      expect(
        GoLiveNotifications.summaryDetails(
          L10n.english,
        ).android!.setAsGroupSummary,
        isTrue,
      );
    });
  });

  group('notification images', () {
    Dio serving(
      int status,
      Stream<Uint8List> body, {
      Map<String, List<String>> headers = const {},
    }) {
      final dio = Dio();
      dio.interceptors.add(
        InterceptorsWrapper(
          onRequest: (options, handler) => handler.resolve(
            Response(
              requestOptions: options,
              statusCode: status,
              data: ResponseBody(body, status, headers: headers),
            ),
          ),
        ),
      );
      return dio;
    }

    const url = 'https://static-cdn.jtvnw.net/jtv_user_pictures/a.png';

    test('a small image is read', () async {
      final bytes = await GoLiveNotifications.downloadImage(
        url,
        dio: serving(200, Stream.value(Uint8List.fromList([1, 2, 3]))),
      );
      expect(bytes, [1, 2, 3]);
    });

    test('an image past 2 MB is dropped while it streams', () async {
      var sent = 0;
      Stream<Uint8List> big() async* {
        for (var i = 0; i < 100; i++) {
          sent++;
          yield Uint8List(64 * 1024);
        }
      }

      final bytes = await GoLiveNotifications.downloadImage(
        url,
        dio: serving(200, big()),
      );
      expect(bytes, isNull);
      expect(sent, lessThan(100));
    });

    test('the pictures of several notices are asked for together', () async {
      final asked = <Uri>[];
      final answer = Completer<void>();
      final dio = Dio()
        ..interceptors.add(
          InterceptorsWrapper(
            onRequest: (options, handler) async {
              asked.add(options.uri);
              await answer.future;
              handler.resolve(
                Response(
                  requestOptions: options,
                  statusCode: 200,
                  data: ResponseBody(
                    Stream.value(Uint8List.fromList([asked.length])),
                    200,
                  ),
                ),
              );
            },
          ),
        );
      GoLiveNotice notice(String login) => (
        userId: login,
        login: login,
        name: login,
        streamTitle: '',
        category: '',
        title: login,
        body: '',
        startedAt: '',
        gameId: '',
        avatarUrl: 'https://static-cdn.jtvnw.net/jtv_user_pictures/$login.png',
      );
      final pictures = GoLiveNotifications.downloadPictures([
        notice('one'),
        notice('two'),
        notice('three'),
      ], dio: dio);
      await pumpEventQueue();
      expect(asked, hasLength(3));
      answer.complete();
      expect(
        [for (final (avatar, _) in await pictures) avatar],
        [isNotNull, isNotNull, isNotNull],
      );
    });

    test('a redirect is not followed', () async {
      final bytes = await GoLiveNotifications.downloadImage(
        url,
        dio: serving(
          302,
          const Stream.empty(),
          headers: {
            'location': ['https://evil.example/x.png'],
          },
        ),
      );
      expect(bytes, isNull);
    });

    test('another host is never asked', () async {
      expect(
        await GoLiveNotifications.downloadImage('https://evil.example/x.png'),
        isNull,
      );
    });
  });
}
