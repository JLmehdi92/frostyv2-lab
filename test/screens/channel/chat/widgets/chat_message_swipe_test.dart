import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';
import 'package:onset/models/irc.dart';
import 'package:onset/screens/channel/chat/chat_commands.dart';
import 'package:onset/screens/channel/chat/moderation.dart';
import 'package:onset/screens/channel/chat/widgets/chat_message.dart';
import 'package:onset/screens/channel/chat/widgets/moderation_swipe.dart';
import 'package:onset/screens/settings/stores/settings_store.dart';
import 'package:onset/widgets/sheet/sheet_glyph.dart';

import '../../../../helpers/chat_message_harness.dart';
import '../../../../helpers/l10n.dart';

String _line({
  String id = 'msg-1',
  String login = 'ana',
  String name = 'Ana',
  String userId = '55555',
  bool mod = false,
  String text = 'buy cheap viewers',
}) =>
    '@badge-info=;badges=;color=#00FF00;display-name=$name;emotes=;'
    'id=$id;mod=${mod ? 1 : 0};room-id=12345;user-id=$userId '
    ':$login!$login@$login.tmi.twitch.tv PRIVMSG #channel :$text';

const _timeOutFailed =
    'Couldn’t time out the user: Twitch says you can’t moderate this chat.';

String _said(ModerationCommand command) => switch (command) {
  TimeoutCommand(:final login, :final duration) =>
    'You timed out $login for ${duration.inSeconds} s.',
  UnbanCommand(:final login) => 'You lifted the timeout on $login.',
  BanCommand(:final login) => 'You banned $login.',
  _ => 'Message deleted.',
};

void main() {
  setUpAll(() => registerFallbackValue(const DeleteMessageCommand('x')));

  late List<ModerationCommand> commands;
  late List<String?> userIds;
  late List<String?> messageIds;
  late List<bool> holds;
  late List<bool> said;

  MockChatStore moderatingStore({
    bool mod = true,
    SettingsStore? settings,
    FutureOr<ModerationOutcome> Function(ModerationCommand command)? outcome,
  }) {
    commands = [];
    userIds = [];
    messageIds = [];
    holds = [];
    said = [];
    final store = fakeChatStore(settings: settings);
    when(() => store.canModerate).thenReturn(mod);
    when(
      () => store.moderate(
        any(),
        userId: any(named: 'userId'),
        messageId: any(named: 'messageId'),
        sayInChat: any(named: 'sayInChat'),
      ),
    ).thenAnswer((invocation) async {
      final command =
          invocation.positionalArguments.single as ModerationCommand;
      commands.add(command);
      userIds.add(invocation.namedArguments[#userId] as String?);
      messageIds.add(invocation.namedArguments[#messageId] as String?);
      said.add(invocation.namedArguments[#sayInChat] as bool);
      return await outcome?.call(command) ??
          (ok: true, message: _said(command));
    });
    when(() => store.holdScroll(any())).thenAnswer((invocation) {
      holds.add(invocation.positionalArguments.single as bool);
    });
    return store;
  }

  Future<MockChatStore> pumpRows(
    WidgetTester tester,
    List<IRCMessage> messages, {
    bool mod = true,
    SettingsStore? settings,
    Locale locale = en,
    Size size = const Size(390, 844),
    double? chatWidth,
    double textScale = 1,
    FutureOr<ModerationOutcome> Function(ModerationCommand command)? outcome,
  }) async {
    final store = moderatingStore(
      mod: mod,
      settings: settings,
      outcome: outcome,
    );
    await pumpLocalized(
      tester,
      Scaffold(
        body: Align(
          alignment: Alignment.topLeft,
          child: SizedBox(
            width: chatWidth ?? size.width,
            child: ListView(
              children: [
                for (final message in messages)
                  ChatMessage(
                    key: ObjectKey(message),
                    ircMessage: message,
                    chatStore: store,
                  ),
              ],
            ),
          ),
        ),
      ),
      locale: locale,
      size: size,
      textScale: textScale,
    );
    await tester.pump();
    return store;
  }

  List<String> captureHaptics(WidgetTester tester) {
    final haptics = <String>[];
    tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
      SystemChannels.platform,
      (call) async {
        if (call.method == 'HapticFeedback.vibrate') {
          haptics.add(call.arguments as String);
        }
        return null;
      },
    );
    addTearDown(
      () => tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
        SystemChannels.platform,
        null,
      ),
    );
    return haptics;
  }

  Future<TestGesture> dragBy(
    WidgetTester tester,
    Finder row,
    double dx, {
    double step = 20,
  }) async {
    final gesture = await tester.startGesture(tester.getCenter(row));
    var moved = 0.0;
    while (moved.abs() < dx.abs()) {
      final next = dx.sign * step;
      await gesture.moveBy(Offset(next, 0));
      moved += next;
      await tester.pump();
    }
    return gesture;
  }

  Future<void> swipe(WidgetTester tester, Finder row, double dx) async {
    final gesture = await dragBy(tester, row, dx);
    await gesture.up();
    await tester.pumpAndSettle();
  }

  Future<void> settleSnackBar(WidgetTester tester) async {
    await tester.pump(const Duration(seconds: 6));
    await tester.pumpAndSettle();
  }

  void expectReleased(List<bool> holds) {
    for (var i = 0; i < holds.length; i++) {
      expect(holds[i], i.isEven, reason: 'holds: $holds');
    }
    expect(holds.length.isEven, isTrue, reason: 'holds: $holds');
  }

  final row = find.byType(ChatMessage);
  final backdrop = find.descendant(
    of: find.byType(ModerationSwipe),
    matching: find.byType(AnimatedContainer),
  );

  Color backdropColor(WidgetTester tester) =>
      (tester.widget<AnimatedContainer>(backdrop).decoration! as BoxDecoration)
          .color!;

  double glyphScale(WidgetTester tester) => tester
      .widget<AnimatedScale>(
        find.ancestor(
          of: find.byType(SheetGlyph),
          matching: find.byType(AnimatedScale),
        ),
      )
      .scale;

  testWidgets('swiping left past the threshold deletes the message once', (
    tester,
  ) async {
    await pumpRows(tester, [IRCMessage.fromString(_line())]);
    await swipe(tester, row, -200);
    expect(commands, hasLength(1));
    expect((commands.single as DeleteMessageCommand).messageId, 'msg-1');
    expect(find.byType(SnackBar), findsNothing);
  });

  testWidgets('a refused delete is said in a snack bar', (tester) async {
    await pumpRows(tester, [
      IRCMessage.fromString(_line()),
    ], outcome: (_) => (ok: false, message: 'Couldn’t delete the message.'));
    await swipe(tester, row, -200);
    expect(find.text('Couldn’t delete the message.'), findsOneWidget);
    expect(find.text('Undo'), findsNothing);
    await settleSnackBar(tester);
  });

  testWidgets('swiping right times out the author for the chosen length', (
    tester,
  ) async {
    final settings = SettingsStore.fromJson({})..swipeTimeoutSeconds = 3600;
    await pumpRows(tester, [
      IRCMessage.fromString(_line()),
    ], settings: settings);
    await swipe(tester, row, 200);
    final command = commands.single as TimeoutCommand;
    expect(command.login, 'ana');
    expect(command.duration, const Duration(hours: 1));
    expect(userIds.single, '55555');
    expect(messageIds.single, 'msg-1');
    expect(find.text('You timed out ana for 3600 s.'), findsOneWidget);
    expect(find.byType(SnackBar), findsOneWidget);
    expect(
      tester.widget<SnackBar>(find.byType(SnackBar)).dismissDirection,
      DismissDirection.horizontal,
    );
    expect(find.text('Undo'), findsOneWidget);
    await settleSnackBar(tester);
  });

  testWidgets('ten minutes by default', (tester) async {
    await pumpRows(tester, [IRCMessage.fromString(_line())]);
    await swipe(tester, row, 200);
    expect(
      (commands.single as TimeoutCommand).duration,
      const Duration(minutes: 10),
    );
    await settleSnackBar(tester);
  });

  testWidgets('no undo for a one-second purge', (tester) async {
    final settings = SettingsStore.fromJson({})..swipeTimeoutSeconds = 1;
    await pumpRows(tester, [
      IRCMessage.fromString(_line()),
    ], settings: settings);
    await swipe(tester, row, 200);
    expect(
      (commands.single as TimeoutCommand).duration,
      const Duration(seconds: 1),
    );
    expect(find.text('You timed out ana for 1 s.'), findsOneWidget);
    expect(find.text('Undo'), findsNothing);
    await settleSnackBar(tester);
  });

  testWidgets('released before the threshold, nothing happens', (tester) async {
    await pumpRows(tester, [IRCMessage.fromString(_line())]);
    final left = tester.getTopLeft(row);
    await swipe(tester, row, -80);
    await swipe(tester, row, 80);
    expect(commands, isEmpty);
    expect(find.byType(SnackBar), findsNothing);
    expect(tester.getTopLeft(row), left);
  });

  testWidgets('a vertical scroll never moderates nor freezes the chat', (
    tester,
  ) async {
    await pumpRows(tester, [
      for (var i = 0; i < 60; i++)
        IRCMessage.fromString(_line(id: 'msg-$i', text: 'line $i')),
    ]);
    final scroll = tester.state<ScrollableState>(find.byType(Scrollable));
    await tester.drag(row.at(3), const Offset(0, -300));
    await tester.pumpAndSettle();
    expect(scroll.position.pixels, greaterThan(0));
    await tester.drag(row.at(3), const Offset(60, -300));
    await tester.pumpAndSettle();
    await tester.drag(row.at(3), const Offset(-60, 300));
    await tester.pumpAndSettle();
    final diagonal = await tester.startGesture(tester.getCenter(row.at(3)));
    await diagonal.moveBy(const Offset(30, -25));
    await tester.pump();
    await diagonal.moveBy(const Offset(10, -100));
    await tester.pump();
    await diagonal.up();
    await tester.pumpAndSettle();
    expect(commands, isEmpty);
    expectReleased(holds);
  });

  testWidgets('one light haptic when crossing the threshold', (tester) async {
    final haptics = captureHaptics(tester);
    await pumpRows(tester, [IRCMessage.fromString(_line())]);
    final gesture = await dragBy(tester, row, 100);
    expect(haptics, isEmpty);
    for (var i = 0; i < 5; i++) {
      await gesture.moveBy(const Offset(20, 0));
      await tester.pump();
    }
    expect(haptics, ['HapticFeedbackType.lightImpact']);
    for (var i = 0; i < 6; i++) {
      await gesture.moveBy(const Offset(-20, 0));
      await tester.pump();
    }
    expect(haptics, hasLength(1));
    await gesture.up();
    await tester.pumpAndSettle();
    expect(commands, isEmpty);
  });

  testWidgets(
    'the revealed side shows its glyph and length, darker until armed',
    (tester) async {
      final settings = SettingsStore.fromJson({})..swipeTimeoutSeconds = 86400;
      await pumpRows(tester, [
        IRCMessage.fromString(_line()),
      ], settings: settings);

      var gesture = await dragBy(tester, row, 60);
      await tester.pumpAndSettle();
      expect(
        tester.widget<SheetGlyph>(find.byType(SheetGlyph)).kind,
        SheetGlyphKind.timer,
      );
      expect(find.text('1 day'), findsOneWidget);
      expect(
        backdropColor(tester),
        Color.lerp(kSwipeTimeoutColor, Colors.black, 0.35),
      );
      expect(glyphScale(tester), 1);
      for (var i = 0; i < 5; i++) {
        await gesture.moveBy(const Offset(20, 0));
        await tester.pump();
      }
      await tester.pumpAndSettle();
      expect(backdropColor(tester), kSwipeTimeoutColor);
      expect(glyphScale(tester), 1.15);
      await gesture.moveBy(const Offset(-300, 0));
      await tester.pump();
      await gesture.cancel();
      await tester.pumpAndSettle();

      gesture = await dragBy(tester, row, -60);
      await tester.pumpAndSettle();
      expect(
        tester.widget<SheetGlyph>(find.byType(SheetGlyph)).kind,
        SheetGlyphKind.trash,
      );
      expect(find.text('Delete'), findsOneWidget);
      expect(
        backdropColor(tester),
        Color.lerp(kSwipeDeleteColor, Colors.black, 0.35),
      );
      await gesture.cancel();
      await tester.pumpAndSettle();
      expect(commands, isEmpty);
    },
  );

  testWidgets('the dragged row is clipped to its own line', (tester) async {
    await pumpRows(tester, [IRCMessage.fromString(_line())]);
    final gesture = await dragBy(tester, row, 200);
    final clip = find
        .descendant(
          of: find.byType(ModerationSwipe),
          matching: find.byType(ClipRect),
        )
        .first;
    expect(
      find.descendant(of: clip, matching: find.byType(Stack)),
      findsWidgets,
    );
    expect(tester.getRect(clip), tester.getRect(find.byType(ModerationSwipe)));
    await gesture.cancel();
    await tester.pumpAndSettle();
  });

  testWidgets('the chat holds still from the first touch, then goes on', (
    tester,
  ) async {
    await pumpRows(tester, [IRCMessage.fromString(_line())]);
    final gesture = await tester.startGesture(tester.getCenter(row));
    await tester.pump();
    expect(holds, [true]);
    for (var i = 0; i < 3; i++) {
      await gesture.moveBy(const Offset(20, 0));
      await tester.pump();
    }
    expect(holds, [true]);
    await gesture.up();
    await tester.pumpAndSettle();
    expect(holds, [true, false]);
    await swipe(tester, row, -200);
    expect(holds, [true, false, true, false]);
  });

  testWidgets('a tap or a long press lets the chat go on', (tester) async {
    await pumpRows(tester, [IRCMessage.fromString(_line())]);
    await tester.tap(row);
    await tester.pumpAndSettle();
    expect(holds, [true, false]);
    await tester.longPress(row);
    await tester.pumpAndSettle();
    expect(holds, [true, false, true, false]);
    expect(find.text('Delete message'), findsOneWidget);
    expect(commands, isEmpty);
  });

  testWidgets('a swipe or a menu timeout is confirmed without a chat line, '
      'the menu Delete with one', (tester) async {
    await pumpRows(tester, [IRCMessage.fromString(_line())]);
    await swipe(tester, row, 200);
    await settleSnackBar(tester);
    await swipe(tester, row, -200);
    await tester.longPress(row);
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('timeout-60')));
    await tester.pumpAndSettle();
    await settleSnackBar(tester);
    await tester.longPress(row);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Delete message'));
    await tester.pumpAndSettle();
    expect(commands, [
      isA<TimeoutCommand>(),
      isA<DeleteMessageCommand>(),
      isA<TimeoutCommand>(),
      isA<DeleteMessageCommand>(),
    ]);
    expect(said, [false, false, false, true]);
  });

  testWidgets(
    'lines arriving before the drag starts leave the touched row under the '
    'finger, and the action hits it',
    (tester) async {
      final store = moderatingStore();
      final shown = ValueNotifier(<IRCMessage>[]);
      final waiting = <IRCMessage>[];
      var held = 0;
      void arrive(IRCMessage message) => held > 0
          ? waiting.add(message)
          : shown.value = [...shown.value, message];
      when(() => store.holdScroll(any())).thenAnswer((invocation) {
        final hold = invocation.positionalArguments.single as bool;
        holds.add(hold);
        held += hold ? 1 : -1;
        if (held == 0 && waiting.isNotEmpty) {
          shown.value = [...shown.value, ...waiting];
          waiting.clear();
        }
      });
      final a = IRCMessage.fromString(_line(id: 'A', text: 'first'));
      arrive(a);
      await pumpLocalized(
        tester,
        Scaffold(
          body: ValueListenableBuilder<List<IRCMessage>>(
            valueListenable: shown,
            builder: (context, messages, _) => ListView.builder(
              reverse: true,
              itemCount: messages.length,
              findChildIndexCallback: (key) {
                final index = messages.indexOf(
                  (key as ObjectKey).value! as IRCMessage,
                );
                return index < 0 ? null : messages.length - 1 - index;
              },
              itemBuilder: (context, index) {
                final message = messages[messages.length - 1 - index];
                return ChatMessage(
                  key: ObjectKey(message),
                  ircMessage: message,
                  chatStore: store,
                );
              },
            ),
          ),
        ),
        locale: en,
      );
      await tester.pump();
      final touched = find.byKey(ObjectKey(a));
      final start = tester.getCenter(touched);
      final gesture = await tester.startGesture(start);
      await tester.pump();
      for (final id in ['B', 'C', 'D']) {
        arrive(
          IRCMessage.fromString(
            _line(id: id, login: 'u$id', userId: '7$id', text: 'line $id'),
          ),
        );
      }
      await tester.pump();
      expect(tester.getCenter(touched), start);
      for (var i = 0; i < 10; i++) {
        await gesture.moveBy(const Offset(-20, 0));
        await tester.pump();
      }
      await gesture.up();
      await tester.pumpAndSettle();
      expect((commands.single as DeleteMessageCommand).messageId, 'A');
      expect(holds, [true, false]);
      expect(shown.value, hasLength(4));
    },
  );

  testWidgets('a request in flight is not sent again by a second swipe', (
    tester,
  ) async {
    final pending = Completer<ModerationOutcome>();
    await pumpRows(
      tester,
      [
        IRCMessage.fromString(_line()),
        IRCMessage.fromString(_line(id: 'msg-2', text: 'again')),
      ],
      outcome: (command) => command is DeleteMessageCommand
          ? (ok: true, message: _said(command))
          : pending.future,
    );
    await swipe(tester, row.first, 200);
    await swipe(tester, row.first, 200);
    await swipe(tester, row.last, 200);
    expect(commands, hasLength(1));
    pending.complete((ok: true, message: 'You timed out ana.'));
    await tester.pumpAndSettle();
    await swipe(tester, row.first, -200);
    await swipe(tester, row.first, -200);
    expect(commands, hasLength(3));
    await settleSnackBar(tester);
  });

  testWidgets('a delete in flight is not sent twice', (tester) async {
    final pending = Completer<ModerationOutcome>();
    await pumpRows(tester, [
      IRCMessage.fromString(_line()),
    ], outcome: (_) => pending.future);
    await swipe(tester, row, -200);
    await swipe(tester, row, -200);
    expect(commands, hasLength(1));
    pending.complete((ok: true, message: 'Message deleted.'));
    await tester.pumpAndSettle();
  });

  testWidgets('undo of a timeout lifts it while it runs', (tester) async {
    final store = await pumpRows(tester, [IRCMessage.fromString(_line())]);
    await swipe(tester, row, 200);
    store.modTools.noteClearChat('55555', 600);
    expect(find.text('Undo'), findsOneWidget);
    await tester.tap(find.text('Undo'));
    await tester.pumpAndSettle();
    final undo = commands.last as UnbanCommand;
    expect(undo.login, 'ana');
    expect(undo.timeout, isTrue);
    expect(userIds.last, '55555');
    expect(messageIds.last, isNull);
    expect(find.byType(SnackBar), findsNothing);
  });

  testWidgets('undo does nothing once the author was banned meanwhile', (
    tester,
  ) async {
    final store = await pumpRows(tester, [IRCMessage.fromString(_line())]);
    await swipe(tester, row, 200);
    store.modTools.noteClearChat('55555', null);
    await tester.tap(find.text('Undo'));
    await tester.pumpAndSettle();
    expect(commands.single, isA<TimeoutCommand>());
    expect(find.text('Ana is banned now. Nothing to undo.'), findsOneWidget);
    await settleSnackBar(tester);
  });

  testWidgets('undo does nothing once the timeout ended', (tester) async {
    final store = await pumpRows(tester, [IRCMessage.fromString(_line())]);
    await swipe(tester, row, 200);
    store.modTools.noteClearChat('55555', -5);
    await tester.tap(find.text('Undo'));
    await tester.pumpAndSettle();
    expect(commands.single, isA<TimeoutCommand>());
  });

  testWidgets('a refusal is said in plain words, with no undo', (tester) async {
    await pumpRows(tester, [
      IRCMessage.fromString(_line()),
    ], outcome: (_) => (ok: false, message: _timeOutFailed));
    await swipe(tester, row, 200);
    expect(find.text(_timeOutFailed), findsOneWidget);
    expect(find.text('Undo'), findsNothing);
    await settleSnackBar(tester);
  });

  testWidgets('our snack bar replaces our own, never another one', (
    tester,
  ) async {
    await pumpRows(tester, [
      IRCMessage.fromString(_line()),
      IRCMessage.fromString(
        _line(id: 'msg-2', login: 'bo', name: 'Bo', userId: '66666'),
      ),
    ]);
    final messenger = tester.state<ScaffoldMessengerState>(
      find.byType(ScaffoldMessenger),
    );
    messenger.showSnackBar(const SnackBar(content: Text('Clip saved.')));
    await tester.pumpAndSettle();
    await swipe(tester, row.first, 200);
    expect(find.text('Clip saved.'), findsOneWidget);
    expect(find.text('You timed out ana for 600 s.'), findsNothing);
    await tester.pump(const Duration(seconds: 5));
    await tester.pumpAndSettle();
    expect(find.text('You timed out ana for 600 s.'), findsOneWidget);
    await swipe(tester, row.last, 200);
    expect(find.text('You timed out ana for 600 s.'), findsNothing);
    expect(find.text('You timed out bo for 600 s.'), findsOneWidget);
    await settleSnackBar(tester);
  });

  group('no gesture', () {
    Future<void> expectNoSwipe(
      WidgetTester tester,
      IRCMessage message, {
      bool mod = true,
      SettingsStore? settings,
    }) async {
      await pumpRows(tester, [message], mod: mod, settings: settings);
      expect(find.byType(ModerationSwipe), findsNothing);
      await tester.drag(row, const Offset(-250, 0));
      await tester.drag(row, const Offset(250, 0));
      await tester.pumpAndSettle();
      expect(commands, isEmpty);
      expect(holds, isEmpty);
    }

    testWidgets('for a viewer who does not moderate', (tester) async {
      await expectNoSwipe(tester, IRCMessage.fromString(_line()), mod: false);
    });

    testWidgets('on the viewer’s own message', (tester) async {
      await expectNoSwipe(
        tester,
        IRCMessage.fromString(_line(login: 'me', name: 'Me', userId: '99999')),
      );
    });

    testWidgets('on the broadcaster’s message', (tester) async {
      await expectNoSwipe(
        tester,
        IRCMessage.fromString(
          _line(login: 'channel', name: 'Channel', userId: '12345'),
        ),
      );
    });

    testWidgets('on another moderator’s message', (tester) async {
      await expectNoSwipe(tester, IRCMessage.fromString(_line(mod: true)));
    });

    testWidgets('on a notice', (tester) async {
      await expectNoSwipe(
        tester,
        IRCMessage.createNotice(message: 'You are in slow mode.'),
      );
    });

    testWidgets('on a line with no user id', (tester) async {
      await expectNoSwipe(
        tester,
        IRCMessage.fromString(
          '@display-name=Ana;id=msg-1;room-id=12345 '
          ':ana!ana@ana.tmi.twitch.tv PRIVMSG #channel :hi',
        ),
      );
    });

    testWidgets('on a line from another channel of a shared chat', (
      tester,
    ) async {
      await expectNoSwipe(
        tester,
        IRCMessage.fromString(
          '@display-name=Ana;id=msg-1;room-id=12345;source-room-id=777;'
          'user-id=55555 :ana!ana@ana.tmi.twitch.tv PRIVMSG #channel :hi',
        ),
      );
    });

    testWidgets('on a message already deleted', (tester) async {
      await expectNoSwipe(
        tester,
        IRCMessage.fromString(_line())..command = Command.clearMessage,
      );
    });

    testWidgets('on a message whose author is already timed out', (
      tester,
    ) async {
      final message = IRCMessage.fromString(_line())
        ..command = Command.clearChat;
      message.tags['ban-duration'] = '600';
      await expectNoSwipe(tester, message);
    });

    testWidgets('with the setting off', (tester) async {
      await expectNoSwipe(
        tester,
        IRCMessage.fromString(_line()),
        settings: SettingsStore.fromJson({})..swipeToModerate = false,
      );
    });
  });

  testWidgets('turning the setting off removes the gesture at once', (
    tester,
  ) async {
    final settings = SettingsStore.fromJson({});
    await pumpRows(tester, [
      IRCMessage.fromString(_line()),
    ], settings: settings);
    expect(find.byType(ModerationSwipe), findsOneWidget);
    settings.swipeToModerate = false;
    await tester.pump();
    expect(find.byType(ModerationSwipe), findsNothing);
  });

  testWidgets(
    'the long-press menu puts Ban beside Delete, and the timeouts last',
    (tester) async {
      await pumpRows(tester, [IRCMessage.fromString(_line())]);
      await tester.longPress(row);
      await tester.pumpAndSettle();
      final delete = tester.getCenter(find.text('Delete message')).dy;
      final ban = tester.getCenter(find.text('Ban Ana')).dy;
      final timeout = tester.getCenter(find.text('TIMEOUT')).dy;
      final pills = tester
          .getCenter(find.byKey(const ValueKey('timeout-1')))
          .dy;
      expect(delete, lessThan(ban));
      expect(ban - delete, lessThan(80));
      expect(ban, lessThan(timeout));
      expect(timeout, lessThan(pills));
      for (final label in [
        '1 second (purge)',
        '1 minute',
        '10 minutes',
        '1 hour',
        '1 day',
        '1 week',
        '2 weeks',
      ]) {
        expect(find.text(label), findsOneWidget, reason: label);
      }
      expect(find.bySemanticsLabel('Time out for 1 minute'), findsOneWidget);
      await tester.tap(find.byKey(const ValueKey('timeout-60')));
      await tester.pumpAndSettle();
      expect(
        (commands.single as TimeoutCommand).duration,
        const Duration(minutes: 1),
      );
      expect(messageIds.single, 'msg-1');
      expect(find.text('You timed out ana for 60 s.'), findsOneWidget);
      await settleSnackBar(tester);

      await tester.longPress(row);
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('ban-user')));
      await tester.pumpAndSettle();
      expect(find.text('Ban Ana?'), findsOneWidget);
      await tester.tap(find.text('Ban'));
      await tester.pumpAndSettle();
      final ban2 = commands.last as BanCommand;
      expect(ban2.login, 'ana');
      expect(userIds.last, '55555');
      expect(messageIds.last, 'msg-1');
      expect(find.byType(SnackBar), findsNothing);
    },
  );

  testWidgets('a refused ban is said in a snack bar', (tester) async {
    await pumpRows(tester, [
      IRCMessage.fromString(_line()),
    ], outcome: (_) => (ok: false, message: 'Couldn’t ban the user.'));
    await tester.longPress(row);
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('ban-user')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Ban'));
    await tester.pumpAndSettle();
    expect(find.text('Couldn’t ban the user.'), findsOneWidget);
    await settleSnackBar(tester);
  });

  testWidgets('a long press on a user card row offers Delete, never Ban nor '
      'the timeouts', (tester) async {
    final store = moderatingStore();
    await pumpLocalized(
      tester,
      Scaffold(
        body: ListView(
          children: [
            ChatMessage(
              ircMessage: IRCMessage.fromString(_line()),
              chatStore: store,
              isModal: true,
            ),
          ],
        ),
      ),
      locale: en,
    );
    await tester.pump();
    expect(find.byType(ModerationSwipe), findsNothing);
    await tester.longPress(row);
    await tester.pumpAndSettle();
    expect(find.text('Delete message'), findsOneWidget);
    expect(find.byKey(const ValueKey('ban-user')), findsNothing);
    expect(find.text('TIMEOUT'), findsNothing);
  });

  testWidgets('no timeouts nor Ban in the menu for a viewer', (tester) async {
    await pumpRows(tester, [IRCMessage.fromString(_line())], mod: false);
    await tester.longPress(row);
    await tester.pumpAndSettle();
    expect(find.text('TIMEOUT'), findsNothing);
    expect(find.byKey(const ValueKey('ban-user')), findsNothing);
    expect(find.byKey(const ValueKey('swipe-tip')), findsNothing);
  });

  group('the swipe tip', () {
    const tip =
        'Tip: swipe a message left to delete it, or right to time out its '
        'author.';

    Future<void> openMenu(WidgetTester tester) async {
      await tester.longPress(row);
      await tester.pumpAndSettle();
    }

    Future<void> closeMenu(WidgetTester tester) async {
      await tester.tapAt(const Offset(5, 5));
      await tester.pumpAndSettle();
    }

    testWidgets('shows in the menu until the first successful swipe', (
      tester,
    ) async {
      final settings = SettingsStore.fromJson({});
      await pumpRows(tester, [
        IRCMessage.fromString(_line()),
      ], settings: settings);
      await openMenu(tester);
      expect(find.text(tip), findsOneWidget);
      await closeMenu(tester);
      await swipe(tester, row, -200);
      expect(settings.swipeIntroSeen, isTrue);
      await openMenu(tester);
      expect(find.text(tip), findsNothing);
    });

    testWidgets('stays after a refused swipe or a menu action', (tester) async {
      final settings = SettingsStore.fromJson({});
      await pumpRows(
        tester,
        [IRCMessage.fromString(_line())],
        settings: settings,
        outcome: (command) => command is TimeoutCommand
            ? (ok: true, message: _said(command))
            : (ok: false, message: 'Couldn’t delete the message.'),
      );
      await swipe(tester, row, -200);
      expect(settings.swipeIntroSeen, isFalse);
      await settleSnackBar(tester);
      await openMenu(tester);
      await tester.tap(find.byKey(const ValueKey('timeout-60')));
      await tester.pumpAndSettle();
      expect(settings.swipeIntroSeen, isFalse);
      await settleSnackBar(tester);
    });

    testWidgets('not with swipes off', (tester) async {
      await pumpRows(tester, [
        IRCMessage.fromString(_line()),
      ], settings: SettingsStore.fromJson({})..swipeToModerate = false);
      await openMenu(tester);
      expect(find.text(tip), findsNothing);
    });

    testWidgets('in French', (tester) async {
      await pumpRows(tester, [IRCMessage.fromString(_line())], locale: fr);
      await openMenu(tester);
      expect(
        find.text(
          'Astuce : glissez un message vers la gauche pour le '
          'supprimer, ou vers la droite pour TO son auteur.',
        ),
        findsOneWidget,
      );
      expect(find.text('Bannir Ana'), findsOneWidget);
    });
  });

  group('a screen reader', () {
    List<String> actionLabels(WidgetTester tester) {
      final node = tester.getSemantics(
        find.descendant(of: row, matching: find.byType(InkWell)),
      );
      return [
        for (final id in node.getSemanticsData().customSemanticsActionIds ?? [])
          ?CustomSemanticsAction.getAction(id)?.label,
      ];
    }

    testWidgets('can delete and time out without the gesture', (tester) async {
      final handle = tester.ensureSemantics();
      await pumpRows(tester, [IRCMessage.fromString(_line())]);
      const delete = CustomSemanticsAction(label: 'Delete message');
      const timeOut = CustomSemanticsAction(label: 'Time out for 10 minutes');
      final node = tester.getSemantics(
        find.descendant(of: row, matching: find.byType(InkWell)),
      );
      expect(
        actionLabels(tester),
        containsAll(['Delete message', 'Time out for 10 minutes']),
      );
      node.owner!.performAction(
        node.id,
        SemanticsAction.customAction,
        CustomSemanticsAction.getIdentifier(timeOut),
      );
      await tester.pumpAndSettle();
      expect(
        (commands.single as TimeoutCommand).duration,
        const Duration(minutes: 10),
      );
      node.owner!.performAction(
        node.id,
        SemanticsAction.customAction,
        CustomSemanticsAction.getIdentifier(delete),
      );
      await tester.pumpAndSettle();
      expect(commands.last, isA<DeleteMessageCommand>());
      expect(said, [false, true]);
      await settleSnackBar(tester);
      handle.dispose();
    });

    testWidgets('keeps both actions with swipes off', (tester) async {
      final handle = tester.ensureSemantics();
      await pumpRows(tester, [
        IRCMessage.fromString(_line()),
      ], settings: SettingsStore.fromJson({})..swipeToModerate = false);
      expect(
        actionLabels(tester),
        containsAll(['Delete message', 'Time out for 10 minutes']),
      );
      handle.dispose();
    });

    testWidgets('offers only a delete on another moderator’s message to '
        'the broadcaster', (tester) async {
      final handle = tester.ensureSemantics();
      final store = moderatingStore();
      when(() => store.channelName).thenReturn('me');
      when(() => store.channelId).thenReturn('99999');
      await pumpLocalized(
        tester,
        Scaffold(
          body: ListView(
            children: [
              ChatMessage(
                ircMessage: IRCMessage.fromString(
                  _line(
                    mod: true,
                  ).replaceFirst('room-id=12345', 'room-id=99999'),
                ),
                chatStore: store,
              ),
            ],
          ),
        ),
        locale: en,
      );
      expect(find.byType(ModerationSwipe), findsNothing);
      expect(actionLabels(tester), ['Delete message']);
      handle.dispose();
    });

    testWidgets('offers nothing to a viewer', (tester) async {
      final handle = tester.ensureSemantics();
      await pumpRows(tester, [IRCMessage.fromString(_line())], mod: false);
      expect(actionLabels(tester), isEmpty);
      handle.dispose();
    });
  });

  group('at the trigger point', () {
    Rect glyphsOf(RenderParagraph paragraph) {
      final boxes = paragraph.getBoxesForSelection(
        TextSelection(
          baseOffset: 0,
          extentOffset: paragraph.text.toPlainText().length,
        ),
      );
      var lines = boxes.first.toRect();
      for (final box in boxes.skip(1)) {
        lines = lines.expandToInclude(box.toRect());
      }
      return MatrixUtils.transformRect(paragraph.getTransformTo(null), lines);
    }

    bool inside(Rect inner, Rect outer) =>
        inner.left >= outer.left - 0.5 &&
        inner.right <= outer.right + 0.5 &&
        inner.top >= outer.top - 0.5 &&
        inner.bottom <= outer.bottom + 0.5;

    for (final (name, size, width) in [
      ('a 240 dp side chat', const Size(844, 390), 240.0),
      ('a phone', const Size(390, 844), null),
      ('a tablet', const Size(1280, 854), null),
    ]) {
      for (final locale in [en, fr]) {
        for (final scale in [1.0, 1.3]) {
          for (final seconds in [600, 1, 1209600]) {
            testWidgets('the glyph and the label show whole or ellipsized, in '
                '$name, ${locale.languageCode}, ×$scale, ${seconds}s', (
              tester,
            ) async {
              final settings = SettingsStore.fromJson({})
                ..swipeTimeoutSeconds = seconds;
              await pumpRows(
                tester,
                [IRCMessage.fromString(_line())],
                settings: settings,
                locale: locale,
                size: size,
                chatWidth: width,
                textScale: scale,
              );
              for (final direction in [1.0, -1.0]) {
                final gesture = await tester.startGesture(
                  tester.getCenter(row),
                );
                while (!backdrop.evaluate().isNotEmpty ||
                    glyphScale(tester) < 1.15) {
                  await gesture.moveBy(Offset(direction * 2, 0));
                  await tester.pump();
                }
                await tester.pumpAndSettle();
                final visible = tester.getRect(backdrop);
                expect(
                  visible.width,
                  closeTo(
                    ModerationSwipe.thresholdOf(width ?? size.width),
                    2.5,
                  ),
                );
                expect(
                  inside(tester.getRect(find.byType(SheetGlyph)), visible),
                  isTrue,
                  reason:
                      'glyph ${tester.getRect(find.byType(SheetGlyph))} '
                      'in $visible',
                );
                final paragraph = tester.renderObject<RenderParagraph>(
                  find.descendant(
                    of: backdrop,
                    matching: find.byType(RichText),
                  ),
                );
                final label = paragraph.text.toPlainText();
                final whole =
                    paragraph.getMaxIntrinsicWidth(double.infinity) <=
                    paragraph.size.width + 0.5;
                expect(
                  whole || paragraph.didExceedMaxLines,
                  isTrue,
                  reason: '"$label" cut without an ellipsis',
                );
                if (whole) {
                  expect(
                    inside(glyphsOf(paragraph), visible),
                    isTrue,
                    reason: '"$label" ${glyphsOf(paragraph)} in $visible',
                  );
                }
                expect(tester.takeException(), isNull);
                await gesture.moveBy(Offset(-direction * 400, 0));
                await tester.pump();
                await gesture.cancel();
                await tester.pumpAndSettle();
              }
              expect(commands, isEmpty);
            });
          }
        }
      }
    }
  });

  for (final (name, size, width) in [
    ('a 240 dp landscape side chat', const Size(844, 390), 240.0),
    ('a tablet', const Size(1280, 854), null),
  ]) {
    testWidgets('fits $name while dragging, in French', (tester) async {
      final settings = SettingsStore.fromJson({})
        ..swipeTimeoutSeconds = 1209600;
      await pumpRows(
        tester,
        [IRCMessage.fromString(_line())],
        settings: settings,
        locale: fr,
        size: size,
        chatWidth: width,
      );
      for (final dx in [200.0, -200.0]) {
        final gesture = await dragBy(tester, row, dx);
        expect(tester.takeException(), isNull);
        await gesture.moveBy(Offset(-dx * 2, 0));
        await tester.pump();
        await gesture.cancel();
        await tester.pumpAndSettle();
      }
      final gesture = await dragBy(tester, row, (width ?? size.width) * 0.9);
      expect(tester.takeException(), isNull);
      expect(find.text('14 j'), findsOneWidget);
      expect(ellipsizedAppTexts(tester), isEmpty);
      await gesture.moveBy(const Offset(-2000, 0));
      await tester.pump();
      await gesture.cancel();
      await tester.pumpAndSettle();
      expect(commands, isEmpty);
    });
  }

  testWidgets('French labels', (tester) async {
    await pumpRows(tester, [IRCMessage.fromString(_line())], locale: fr);
    var gesture = await dragBy(tester, row, -200);
    expect(find.text('Supprimer'), findsOneWidget);
    await gesture.up();
    await tester.pumpAndSettle();
    expect(find.byType(SnackBar), findsNothing);

    gesture = await dragBy(tester, row, 200);
    expect(find.text('10 min'), findsOneWidget);
    await gesture.up();
    await tester.pumpAndSettle();
    expect(find.text('You timed out ana for 600 s.'), findsOneWidget);
    expect(find.text('Annuler'), findsOneWidget);
    await settleSnackBar(tester);
  });

  testWidgets('the compact lengths, in English and French', (tester) async {
    for (final (locale, expected) in [
      (
        en,
        [
          '1 second (purge)',
          '1 min',
          '10 min',
          '1 h',
          '1 day',
          '7 days',
          '14 days',
        ],
      ),
      (
        fr,
        ['1 seconde (purge)', '1 min', '10 min', '1 h', '1 j', '7 j', '14 j'],
      ),
    ]) {
      final shown = <String>[];
      for (final seconds in [1, 60, 600, 3600, 86400, 604800, 1209600]) {
        final settings = SettingsStore.fromJson({})
          ..swipeTimeoutSeconds = seconds;
        await pumpRows(
          tester,
          [IRCMessage.fromString(_line())],
          settings: settings,
          locale: locale,
        );
        final gesture = await dragBy(tester, row, 60);
        shown.add(
          tester
              .renderObject<RenderParagraph>(
                find.descendant(of: backdrop, matching: find.byType(RichText)),
              )
              .text
              .toPlainText(),
        );
        await gesture.cancel();
        await tester.pumpAndSettle();
      }
      expect(shown, expected);
    }
  });

  test('white on both backdrops reads at 4.5:1 at least', () {
    double contrast(Color color) => 1.05 / (color.computeLuminance() + 0.05);
    expect(contrast(kSwipeDeleteColor), greaterThanOrEqualTo(4.5));
    expect(contrast(kSwipeTimeoutColor), greaterThanOrEqualTo(4.5));
  });
}
