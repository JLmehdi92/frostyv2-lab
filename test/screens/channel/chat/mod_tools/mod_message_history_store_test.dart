import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:onset/apis/twitch_mod_logs_service.dart';
import 'package:onset/models/irc.dart';
import 'package:onset/screens/channel/chat/mod_tools/stores/mod_message_history_store.dart';

import '../../../../fixtures/mod_logs_payloads.dart';

ModMessageHistoryPage _page(
  List<String> ids, {
  String? cursor,
  bool hasMore = true,
  int day = 3,
}) => TwitchModLogsService.parsePage(
  modLogsPage(
    [
      for (final (index, id) in ids.indexed)
        modLogsChatNode(
          id: id,
          sentAt: DateTime.utc(2026, 11, day, 12, 59 - index).toIso8601String(),
          isDeleted: id.endsWith('deleted'),
        ),
    ],
    cursor: cursor,
    hasNextPage: hasMore,
  ),
)!;

ModMessageHistoryPage _modActionsPage(String cursor) =>
    TwitchModLogsService.parsePage(
      modLogsPage([
        {
          '__typename': 'ViewerCardModLogsModActionsMessage',
          'timestamp': '2026-11-02T19:00:00.000Z',
        },
      ], cursor: cursor),
    )!;

void main() {
  late List<String?> asked;
  late List<Completer<ModMessageHistoryPage?>> pending;

  ModMessageHistoryStore store({bool Function(String text)? muted}) =>
      ModMessageHistoryStore(
        load: (cursor) {
          asked.add(cursor);
          final completer = Completer<ModMessageHistoryPage?>();
          pending.add(completer);
          return completer.future;
        },
        channelId: '12345',
        channelLogin: 'channel',
        viewerLogin: 'mod',
        muted: muted,
      );

  setUp(() {
    asked = [];
    pending = [];
  });

  List<String?> ids(ModMessageHistoryStore history) => [
    for (final line in history.lines) line.tags['id'],
  ];

  test('the first page, newest first, as chat lines', () async {
    final history = store();
    final loading = history.loadMore();
    expect(history.loading, isTrue);
    pending.single.complete(_page(['b', 'a-deleted'], cursor: 'c1'));
    await loading;

    expect(asked, [null]);
    expect(history.loading, isFalse);
    expect(ids(history), ['b', 'a-deleted']);
    expect(history.lines.first.message, 'hello Kappa');
    expect(history.lines.first.tags['historical'], '1');
    expect(history.lines.last.command, Command.clearMessage);
    expect(history.hasMore, isTrue);
    expect(history.failed, isFalse);
    expect(history.reachedStart, isFalse);
  });

  test('the next page follows the cursor and goes on to the end', () async {
    final history = store();
    final first = history.loadMore();
    pending.last.complete(_page(['d', 'c'], cursor: 'c1'));
    await first;
    final second = history.loadMore();
    pending.last.complete(
      _page(['b', 'a'], cursor: 'c2', hasMore: false, day: 2),
    );
    await second;

    expect(asked, [null, 'c1']);
    expect(ids(history), ['d', 'c', 'b', 'a']);
    expect(history.hasMore, isFalse);
    expect(history.reachedStart, isTrue);

    await history.loadMore();
    expect(asked, hasLength(2));
  });

  test('no second load while one is on its way', () async {
    final history = store();
    final first = history.loadMore();
    unawaited(history.loadMore());
    unawaited(history.loadMore());
    expect(asked, [null]);
    pending.single.complete(_page(['a'], cursor: 'c1'));
    await first;
    expect(asked, [null]);
  });

  test('a message seen on two pages is shown once', () async {
    final history = store();
    final first = history.loadMore();
    pending.last.complete(_page(['b', 'a'], cursor: 'c1'));
    await first;
    final second = history.loadMore();
    pending.last.complete(_page(['a', 'z'], cursor: 'c2', day: 2));
    await second;
    expect(ids(history), ['b', 'a', 'z']);
  });

  test('the same cursor twice stops instead of looping', () async {
    final history = store();
    final first = history.loadMore();
    pending.last.complete(_page(['b'], cursor: 'c1'));
    await first;
    final second = history.loadMore();
    pending.last.complete(_page(['a'], cursor: 'c1', day: 2));
    await second;
    expect(history.hasMore, isFalse);
  });

  test('a refused first page fails, for the card to fall back', () async {
    final history = store();
    final loading = history.loadMore();
    pending.single.complete(null);
    await loading;
    expect(history.failed, isTrue);
    expect(history.loading, isFalse);
    expect(history.lines, isEmpty);
    await history.loadMore();
    expect(asked, hasLength(1));
  });

  test('a refused later page keeps what is shown and stops quietly', () async {
    final history = store();
    final first = history.loadMore();
    pending.last.complete(_page(['b'], cursor: 'c1'));
    await first;
    final second = history.loadMore();
    pending.last.complete(null);
    await second;
    expect(history.failed, isFalse);
    expect(ids(history), ['b']);
    expect(history.hasMore, isFalse);
    expect(history.cutShort, isTrue);
    expect(history.reachedStart, isFalse);
  });

  test('an empty history is not a failure', () async {
    final history = store();
    final loading = history.loadMore();
    pending.single.complete(_page(const [], hasMore: false));
    await loading;
    expect(history.failed, isFalse);
    expect(history.lines, isEmpty);
    expect(history.hasMore, isFalse);
    expect(history.reachedStart, isFalse);
  });

  test('a page that adds nothing goes on to the next one', () async {
    final history = store();
    final loading = history.loadMore();
    pending.last.complete(_modActionsPage('c1'));
    await pumpEventQueue();
    expect(asked, [null, 'c1']);
    expect(history.loading, isTrue);
    pending.last.complete(_page(['a'], cursor: 'c2', hasMore: false));
    await loading;
    expect(ids(history), ['a']);
    expect(history.loading, isFalse);
    expect(history.reachedStart, isTrue);
  });

  test('a cursor seen before stops, even two pages back', () async {
    final history = store();
    final loading = history.loadMore();
    for (final cursor in ['A', 'B', 'A']) {
      await pumpEventQueue();
      pending.last.complete(_modActionsPage(cursor));
    }
    await loading;
    expect(asked, [null, 'A', 'B']);
    expect(history.hasMore, isFalse);
    expect(history.loading, isFalse);
  });

  test('muted messages are left out', () async {
    final history = store(muted: (text) => text.contains('Kappa'));
    final loading = history.loadMore();
    pending.single.complete(_page(['a'], cursor: 'c1', hasMore: false));
    await loading;
    expect(history.lines, isEmpty);
  });

  test('paging stops quietly once enough lines are loaded', () async {
    final history = store();
    for (var page = 0; history.hasMore; page++) {
      final loading = history.loadMore();
      pending.last.complete(
        _page([for (var i = 0; i < 50; i++) 'p$page-$i'], cursor: 'c$page'),
      );
      await loading;
    }
    expect(history.lines, hasLength(ModMessageHistoryBase.maxLines));
    expect(asked, hasLength(ModMessageHistoryBase.maxLines ~/ 50));
    expect(history.cutShort, isTrue);
    expect(history.reachedStart, isFalse);
  });

  test('nothing is asked once disposed', () async {
    final history = store()..dispose();
    await history.loadMore();
    expect(asked, isEmpty);
  });

  test('a page that lands after dispose asks for nothing more', () async {
    final history = store();
    final loading = history.loadMore();
    history.dispose();
    pending.single.complete(
      TwitchModLogsService.parsePage(modLogsPage(const [], cursor: 'c1')),
    );
    await loading;
    await pumpEventQueue();
    expect(asked, [null]);
    expect(history.loading, isFalse);
  });

  test('a loader that throws still lets the next load run', () async {
    var calls = 0;
    final history = ModMessageHistoryStore(
      load: (cursor) async {
        calls++;
        throw StateError('boom');
      },
      channelId: '12345',
      channelLogin: 'channel',
    );
    await expectLater(history.loadMore(), throwsStateError);
    expect(history.loading, isFalse);
    await expectLater(history.loadMore(), throwsStateError);
    expect(calls, 2);
  });
}
