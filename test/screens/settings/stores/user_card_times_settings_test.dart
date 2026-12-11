import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:onset/screens/settings/stores/settings_store.dart';

void main() {
  test('on, also for settings saved before it existed', () {
    expect(SettingsStore.fromJson({}).showUserCardTimes, isTrue);
    expect(SettingsStore().showUserCardTimes, isTrue);
  });

  test('off round-trips through JSON', () {
    final store = SettingsStore.fromJson({})..showUserCardTimes = false;
    final restored = SettingsStore.fromJson(
      jsonDecode(jsonEncode(store.toJson())) as Map<String, dynamic>,
    );
    expect(restored.showUserCardTimes, isFalse);
  });

  test('a chat reset and a full reset turn it back on', () {
    final store = SettingsStore.fromJson({})
      ..showUserCardTimes = false
      ..resetChatSettings();
    expect(store.showUserCardTimes, isTrue);
    store
      ..showUserCardTimes = false
      ..resetAllSettings();
    expect(store.showUserCardTimes, isTrue);
  });
}
