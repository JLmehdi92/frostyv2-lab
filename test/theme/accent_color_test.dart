import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:onset/screens/settings/stores/settings_store.dart';
import 'package:onset/theme.dart';

double _contrast(Color a, Color b) {
  final la = a.computeLuminance();
  final lb = b.computeLuminance();
  final lighter = la > lb ? la : lb;
  final darker = la > lb ? lb : la;
  return (lighter + 0.05) / (darker + 0.05);
}

const _selected = {WidgetState.selected};

void _expectControlsFollow(ThemeData theme, Color live) {
  expect(theme.filledButtonTheme.style!.backgroundColor!.resolve({}), live);
  expect(
    theme.segmentedButtonTheme.style!.backgroundColor!.resolve(_selected),
    live,
  );
  expect(theme.switchTheme.trackColor!.resolve(_selected), live);
  expect(theme.checkboxTheme.fillColor!.resolve(_selected), live);
  expect(theme.radioTheme.fillColor!.resolve(_selected), live);
  expect(theme.progressIndicatorTheme.color, live);
  expect(
    WidgetStateProperty.resolveAs<BorderSide?>(
      theme.chipTheme.side,
      _selected,
    )!.color,
    live,
  );
  expect(theme.tabBarTheme.indicatorColor, live);
}

void main() {
  const lime = Color(0xffc8ff3d);

  group('the default accent', () {
    test('is the signal lime', () {
      expect(Color(SettingsStore().accentColor), OnsetTokens.accent);
    });

    test('tints the current drawer row like the old lime tint', () {
      expect(
        OnsetColors.dark.accent.withValues(alpha: 0.1).toARGB32(),
        0x1AC8FF3D,
      );
    });

    test('keeps the ONSET palette in both themes', () {
      const themes = OnsetThemes(colorSchemeSeed: lime);

      expect(
        identical(themes.light.extension<OnsetColors>(), OnsetColors.light),
        isTrue,
      );
      expect(
        identical(themes.dark.extension<OnsetColors>(), OnsetColors.dark),
        isTrue,
      );
      _expectControlsFollow(themes.light, const Color(0xFF6B9E00));
      _expectControlsFollow(themes.dark, OnsetTokens.accent);
      expect(OnsetColors.light.accent, OnsetTokens.accent);
      expect(OnsetColors.dark.accent, OnsetTokens.accent);
      expect(themes.light.colorScheme, ColorScheme.fromSeed(seedColor: lime));
      expect(
        themes.dark.colorScheme,
        ColorScheme.fromSeed(seedColor: lime, brightness: Brightness.dark),
      );
    });
  });

  group('a chosen accent', () {
    const seeds = [
      Colors.blue,
      Colors.red,
      Colors.purple,
      Colors.teal,
      Colors.orange,
      Colors.pink,
      Colors.yellow,
    ];

    for (final seed in seeds) {
      group(seed.toARGB32().toRadixString(16), () {
        final themes = OnsetThemes(colorSchemeSeed: seed);

        for (final theme in [themes.light, themes.dark]) {
          final name = theme.brightness.name;
          final colors = theme.extension<OnsetColors>()!;

          test('$name: the controls take it', () {
            expect(colors.live, theme.colorScheme.primary);
            expect(colors.live, isNot(OnsetColors.light.live));
            expect(colors.live, isNot(OnsetColors.dark.live));
            _expectControlsFollow(theme, colors.live);
          });

          test('$name: what sits on it stays readable', () {
            final style = theme.filledButtonTheme.style!;
            expect(
              _contrast(
                style.foregroundColor!.resolve({})!,
                style.backgroundColor!.resolve({})!,
              ),
              greaterThanOrEqualTo(4.5),
            );
            expect(
              _contrast(
                theme.switchTheme.thumbColor!.resolve(_selected)!,
                theme.switchTheme.trackColor!.resolve(_selected)!,
              ),
              greaterThanOrEqualTo(4.5),
            );
            expect(
              _contrast(
                theme.checkboxTheme.checkColor!.resolve(_selected)!,
                theme.checkboxTheme.fillColor!.resolve(_selected)!,
              ),
              greaterThanOrEqualTo(4.5),
            );
          });

          test('$name: sub notices take it and stay readable', () {
            expect(colors.subNoticeAccent, colors.live);
            expect(colors.subNoticeText, colors.live);
            expect(
              colors.subNoticeBackground,
              isNot(OnsetColors.light.subNoticeBackground),
            );
            expect(
              colors.subNoticeBackground,
              isNot(OnsetColors.dark.subNoticeBackground),
            );
            expect(
              _contrast(colors.subNoticeText, colors.subNoticeBackground),
              greaterThanOrEqualTo(4.5),
            );
            expect(
              _contrast(colors.subNoticeAccent, colors.subNoticeBackground),
              greaterThanOrEqualTo(3),
            );
          });

          test("$name: the bright accent is the dark theme's live", () {
            final dark = themes.dark.extension<OnsetColors>()!;
            expect(colors.accent, dark.live);
            expect(
              _contrast(colors.accent, OnsetTokens.backgroundDark),
              greaterThanOrEqualTo(4.5),
            );
          });
        }
      });
    }
  });

  group('a vivid pick stays close in hue', () {
    const seeds = [
      Color(0xFFC9FF3D),
      Color(0xFFFFEB3B),
      Color(0xFFFF1744),
      Color(0xFF2979FF),
    ];

    for (final seed in seeds) {
      test(seed.toARGB32().toRadixString(16), () {
        final accent = OnsetThemes(
          colorSchemeSeed: seed,
        ).dark.extension<OnsetColors>()!.accent;
        final diff =
            (HSVColor.fromColor(seed).hue - HSVColor.fromColor(accent).hue)
                .abs();
        expect(diff < 180 ? diff : 360 - diff, lessThan(15));
      });
    }
  });

  test('copyWith and lerp carry the bright accent', () {
    expect(OnsetColors.dark.copyWith(accent: Colors.blue).accent, Colors.blue);
    expect(OnsetColors.dark.copyWith(live: Colors.red).accent, lime);
    expect(
      OnsetColors.light
          .copyWith(accent: Colors.blue)
          .lerp(OnsetColors.dark, 0.5)
          .accent,
      Color.lerp(Colors.blue, lime, 0.5),
    );
  });
}
