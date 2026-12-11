import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:onset/screens/settings/stores/settings_store.dart';

SettingsStore _restored(SettingsStore store) => SettingsStore.fromJson(
  jsonDecode(jsonEncode(store.toJson())) as Map<String, dynamic>,
);

void main() {
  test('on, at 10 minutes, also for settings saved before it existed', () {
    final store = SettingsStore.fromJson({});
    expect(store.swipeToModerate, isTrue);
    expect(store.swipeTimeoutSeconds, 600);
    expect(SettingsStore().swipeToModerate, isTrue);
    expect(SettingsStore().swipeTimeoutSeconds, 600);
  });

  test('both round-trip through JSON', () {
    final store = SettingsStore.fromJson({})
      ..swipeToModerate = false
      ..swipeTimeoutSeconds = 3600;
    final restored = _restored(store);
    expect(restored.swipeToModerate, isFalse);
    expect(restored.swipeTimeoutSeconds, 3600);
  });

  test('a chat reset brings both back', () {
    final store = SettingsStore.fromJson({})
      ..swipeToModerate = false
      ..swipeTimeoutSeconds = 86400
      ..resetChatSettings();
    expect(store.swipeToModerate, isTrue);
    expect(store.swipeTimeoutSeconds, 600);
  });

  test('a full reset brings both back', () {
    final store = SettingsStore.fromJson({})
      ..swipeToModerate = false
      ..swipeTimeoutSeconds = 60
      ..resetAllSettings();
    expect(store.swipeToModerate, isTrue);
    expect(store.swipeTimeoutSeconds, 600);
  });

  test('the swipe tip is unseen at first, and comes back with a reset', () {
    expect(SettingsStore.fromJson({}).swipeIntroSeen, isFalse);
    expect(SettingsStore().swipeIntroSeen, isFalse);
    final store = SettingsStore.fromJson({})..swipeIntroSeen = true;
    expect(_restored(store).swipeIntroSeen, isTrue);
    store.resetChatSettings();
    expect(store.swipeIntroSeen, isFalse);
    store
      ..swipeIntroSeen = true
      ..resetAllSettings();
    expect(store.swipeIntroSeen, isFalse);
  });
}
