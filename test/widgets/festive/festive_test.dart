import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:onset/l10n/l10n.dart';
import 'package:onset/screens/settings/stores/settings_store.dart';
import 'package:onset/widgets/festive/festive.dart';
import 'package:onset/widgets/festive/festive_snow.dart';
import 'package:onset/widgets/festive/festive_thumb.dart';
import 'package:onset/widgets/launch/festive_intro.dart';
import 'package:onset/widgets/launch/launch_intro.dart';
import 'package:provider/provider.dart';

Widget _app(
  Widget child, {
  SettingsStore? settings,
  bool reduceMotion = false,
  Locale locale = const Locale('en'),
}) => Provider<SettingsStore>.value(
  value: settings ?? SettingsStore(),
  child: MaterialApp(
    locale: locale,
    supportedLocales: AppLocalizations.supportedLocales,
    localizationsDelegates: AppLocalizations.localizationsDelegates,
    navigatorObservers: [Festive.navigatorObserver],
    builder: (context, page) => MediaQuery(
      data: MediaQuery.of(context).copyWith(disableAnimations: reduceMotion),
      child: page!,
    ),
    home: Scaffold(body: child),
  ),
);

void main() {
  setUp(() => Festive.clock = () => DateTime(2026, 12, 24, 20));
  tearDown(() => Festive.clock = DateTime.now);

  test('the season runs from December 1 to January 1', () {
    expect(Festive.inSeason(DateTime(2026, 11, 30)), isFalse);
    expect(Festive.inSeason(DateTime(2026, 12)), isTrue);
    expect(Festive.inSeason(DateTime(2026, 12, 31, 23, 59)), isTrue);
    expect(Festive.inSeason(DateTime(2027, 1, 1, 23)), isTrue);
    expect(Festive.inSeason(DateTime(2027, 1, 2)), isFalse);
  });

  group('falling snow', () {
    testWidgets('falls in the season with the setting on', (tester) async {
      await tester.pumpWidget(_app(const FestiveSnow()));
      await tester.pump(const Duration(milliseconds: 100));
      expect(find.byType(SnowField), findsOneWidget);
    });

    testWidgets('never falls with the setting off', (tester) async {
      final settings = SettingsStore()..festiveEffects = false;
      await tester.pumpWidget(_app(const FestiveSnow(), settings: settings));
      expect(find.byType(SnowField), findsNothing);
    });

    testWidgets('never falls outside the season', (tester) async {
      Festive.clock = () => DateTime(2027, 1, 2);
      await tester.pumpWidget(_app(const FestiveSnow()));
      expect(find.byType(SnowField), findsNothing);
    });

    testWidgets('never falls under reduce motion', (tester) async {
      await tester.pumpWidget(_app(const FestiveSnow(), reduceMotion: true));
      expect(find.byType(SnowField), findsNothing);
    });

    testWidgets('stops while a player hides it, and comes back', (
      tester,
    ) async {
      await tester.pumpWidget(_app(const FestiveSnow()));
      Festive.hide();
      await tester.pump();
      await tester.pump();
      expect(find.byType(SnowField), findsNothing);
      Festive.show();
      await tester.pump();
      await tester.pump();
      expect(find.byType(SnowField), findsOneWidget);
    });

    testWidgets('a player opening hides it without a build error', (
      tester,
    ) async {
      await tester.pumpWidget(
        _app(
          Stack(
            children: [
              Builder(
                builder: (context) => TextButton(
                  onPressed: () => Navigator.of(context).push(
                    MaterialPageRoute<void>(builder: (_) => const _Player()),
                  ),
                  child: const Text('open'),
                ),
              ),
              const Positioned.fill(child: FestiveSnow()),
            ],
          ),
        ),
      );
      await tester.tap(find.text('open'));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      expect(find.byType(SnowField), findsNothing);
      Navigator.of(tester.element(find.byType(_Player))).pop();
      await tester.pumpAndSettle();
      expect(find.byType(SnowField), findsOneWidget);
    });

    testWidgets('steps aside for a dialog and the keyboard', (tester) async {
      await tester.pumpWidget(
        _app(
          Stack(
            children: [
              Builder(
                builder: (context) => TextButton(
                  onPressed: () => showDialog<void>(
                    context: context,
                    builder: (_) => const AlertDialog(content: Text('hi')),
                  ),
                  child: const Text('ask'),
                ),
              ),
              const Positioned(
                left: 0,
                top: 100,
                width: 320,
                height: 180,
                child: FestiveThumbDecor(id: 'behind', live: true),
              ),
              const Positioned.fill(child: FestiveSnow()),
            ],
          ),
        ),
      );
      await tester.tap(find.text('ask'));
      await tester.pump(const Duration(milliseconds: 400));
      await tester.pump();
      expect(find.byType(SnowField), findsNothing);
      expect(
        find.descendant(
          of: find.byType(FestiveThumbDecor),
          matching: find.byType(CustomPaint),
        ),
        findsWidgets,
      );
      Navigator.of(tester.element(find.text('hi'))).pop();
      await tester.pump(const Duration(milliseconds: 400));
      await tester.pump();
      expect(find.byType(SnowField), findsOneWidget);
    });

    testWidgets('steps aside while the keyboard is open', (tester) async {
      await tester.pumpWidget(
        _app(
          Builder(
            builder: (context) => MediaQuery(
              data: MediaQuery.of(
                context,
              ).copyWith(viewInsets: const EdgeInsets.only(bottom: 300)),
              child: const FestiveSnow(),
            ),
          ),
        ),
      );
      expect(find.byType(SnowField), findsNothing);
    });

    testWidgets('turning the setting off removes it at once', (tester) async {
      final settings = SettingsStore();
      await tester.pumpWidget(_app(const FestiveSnow(), settings: settings));
      expect(find.byType(SnowField), findsOneWidget);
      settings.festiveEffects = false;
      await tester.pump();
      expect(find.byType(SnowField), findsNothing);
    });
  });

  group('thumbnail snow and garlands', () {
    Widget card(VoidCallback onTap, {bool live = true}) => Center(
      child: SizedBox(
        width: 320,
        height: 180,
        child: GestureDetector(
          onTap: onTap,
          child: Stack(
            fit: StackFit.expand,
            children: [
              const ColoredBox(color: Colors.black),
              FestiveThumbDecor(id: 'x', live: live),
            ],
          ),
        ),
      ),
    );

    testWidgets('a tap still opens the card under the snow', (tester) async {
      var taps = 0;
      await tester.pumpWidget(_app(card(() => taps++)));
      await tester.pump(const Duration(milliseconds: 100));
      await tester.tap(find.byType(GestureDetector).first);
      expect(taps, 1);
    });

    testWidgets('brushing the snow keeps the card scrollable and calm', (
      tester,
    ) async {
      await tester.pumpWidget(_app(card(() {})));
      final topLeft = tester.getTopLeft(find.byType(FestiveThumbDecor));
      final gesture = await tester.startGesture(topLeft + const Offset(10, 4));
      for (var x = 10.0; x < 300; x += 12) {
        await gesture.moveTo(topLeft + Offset(x, 6));
        await tester.pump(const Duration(milliseconds: 16));
      }
      await gesture.up();
      await tester.pump(const Duration(seconds: 2));
      expect(tester.takeException(), isNull);
    });

    testWidgets('a long press still enlarges the picture', (tester) async {
      var presses = 0;
      await tester.pumpWidget(
        _app(
          Center(
            child: SizedBox(
              width: 320,
              height: 180,
              child: Stack(
                fit: StackFit.expand,
                children: [
                  GestureDetector(
                    onLongPress: () => presses++,
                    child: const ColoredBox(color: Colors.black),
                  ),
                  const FestiveThumbDecor(id: 'y', live: true),
                ],
              ),
            ),
          ),
        ),
      );
      await tester.longPress(find.byType(ColoredBox).last);
      expect(presses, 1);
    });

    testWidgets('stays off small pictures', (tester) async {
      await tester.pumpWidget(
        _app(
          const Center(
            child: SizedBox(
              width: 120,
              height: 68,
              child: FestiveThumbDecor(id: 'z', live: true),
            ),
          ),
        ),
      );
      expect(
        find.descendant(
          of: find.byType(FestiveThumbDecor),
          matching: find.byType(CustomPaint),
        ),
        findsNothing,
      );
    });

    testWidgets('shows nothing with the setting off', (tester) async {
      final settings = SettingsStore()..festiveEffects = false;
      await tester.pumpWidget(_app(card(() {}), settings: settings));
      expect(
        find.descendant(
          of: find.byType(FestiveThumbDecor),
          matching: find.byType(CustomPaint),
        ),
        findsNothing,
      );
    });
  });

  group('holiday launch', () {
    for (final (name, size) in [
      ('phone', const Size(390, 844)),
      ('tablet', const Size(1280, 854)),
    ]) {
      testWidgets('draws every step on a $name', (tester) async {
        tester.view.physicalSize = size;
        tester.view.devicePixelRatio = 1;
        addTearDown(tester.view.reset);
        await tester.pumpWidget(
          _app(
            Builder(
              builder: (context) => Stack(
                children: [
                  for (final t in [0.0, 0.2, 0.45, 0.55, 0.63, 0.75, 0.9])
                    Positioned.fill(
                      child: FestiveIntroFrame(
                        t: t,
                        slot: const Rect.fromLTWH(16, 38, 28, 28),
                        slotIsReal: false,
                        slotRadius: null,
                      ),
                    ),
                ],
              ),
            ),
          ),
        );
        expect(tester.takeException(), isNull);
        expect(find.text('HAPPY HOLIDAYS'), findsWidgets);
      });
    }

    testWidgets('wishes happy holidays in French', (tester) async {
      await tester.pumpWidget(
        _app(
          const FestiveIntroFrame(
            t: 0.63,
            slot: Rect.fromLTWH(16, 38, 28, 28),
            slotIsReal: false,
            slotRadius: null,
          ),
          locale: const Locale('fr'),
        ),
      );
      expect(find.text('JOYEUSES FÊTES'), findsOneWidget);
    });

    Widget intro({bool holdOnName = false, SettingsStore? settings}) =>
        Provider<SettingsStore>.value(
          value: settings ?? SettingsStore(),
          child: MaterialApp(
            supportedLocales: AppLocalizations.supportedLocales,
            localizationsDelegates: AppLocalizations.localizationsDelegates,
            builder: (context, child) =>
                LaunchIntro(play: true, holdOnName: holdOnName, child: child!),
            home: const Scaffold(body: Center(child: Text('home'))),
          ),
        );

    testWidgets('plays the snowflake in the season, then shows the app', (
      tester,
    ) async {
      await tester.pumpWidget(intro());
      await tester.pump(const Duration(milliseconds: 300));
      expect(find.byType(FestiveIntroFrame), findsOneWidget);
      await tester.pump(FestiveIntro.duration);
      await tester.pump();
      expect(find.byKey(LaunchIntro.overlayKey), findsNothing);
      expect(find.text('home'), findsOneWidget);
    });

    testWidgets('plays the snowflake at every launch of the season', (
      tester,
    ) async {
      final settings = SettingsStore();
      for (var launch = 0; launch < 2; launch++) {
        await tester.pumpWidget(intro(settings: settings));
        await tester.pump(const Duration(milliseconds: 300));
        expect(find.byType(FestiveIntroFrame), findsOneWidget);
        await tester.pumpWidget(const SizedBox());
      }
    });

    testWidgets('waits for the native splash tile before the snowflake', (
      tester,
    ) async {
      final splash = ValueNotifier<Rect?>(null);
      await tester.pumpWidget(
        Provider<SettingsStore>.value(
          value: SettingsStore(),
          child: MaterialApp(
            supportedLocales: AppLocalizations.supportedLocales,
            localizationsDelegates: AppLocalizations.localizationsDelegates,
            builder: (context, child) => LaunchIntro(
              play: true,
              fromTile: true,
              splashTile: splash,
              child: child!,
            ),
            home: const Scaffold(body: Text('home')),
          ),
        ),
      );
      await tester.pump(const Duration(milliseconds: 200));
      expect(
        tester.widget<FestiveIntroFrame>(find.byType(FestiveIntroFrame)).t,
        0,
      );
      splash.value = const Rect.fromLTWH(159, 386, 72, 72);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));
      expect(
        tester.widget<FestiveIntroFrame>(find.byType(FestiveIntroFrame)).t,
        greaterThan(0),
      );
      await tester.pump(FestiveIntro.duration);
      await tester.pump();
      expect(find.byKey(LaunchIntro.overlayKey), findsNothing);
    });

    testWidgets('keeps the usual intro for a first run', (tester) async {
      await tester.pumpWidget(intro(holdOnName: true));
      await tester.pump(const Duration(milliseconds: 300));
      expect(find.byType(FestiveIntroFrame), findsNothing);
    });

    testWidgets('keeps the usual intro outside the season', (tester) async {
      Festive.clock = () => DateTime(2027, 2);
      await tester.pumpWidget(intro());
      await tester.pump(const Duration(milliseconds: 300));
      expect(find.byType(FestiveIntroFrame), findsNothing);
      await tester.pump(LaunchIntro.duration);
      await tester.pump();
    });
  });
}

class _Player extends StatefulWidget {
  const _Player();

  @override
  State<_Player> createState() => _PlayerState();
}

class _PlayerState extends State<_Player> {
  @override
  void initState() {
    super.initState();
    Festive.hide();
  }

  @override
  void dispose() {
    Festive.show();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => const Scaffold(body: Text('player'));
}
