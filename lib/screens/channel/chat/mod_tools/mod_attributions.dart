import 'package:onset/models/irc.dart';
import 'package:onset/screens/channel/chat/mod_tools/mod_action_text.dart';
import 'package:onset/screens/channel/chat/mod_tools/mod_events.dart';

typedef _Held = ({
  String key,
  DateTime at,
  ModActionEntry? action,
  List<IRCMessage> content,
  int? seconds,
});

class ModAttributions {
  ModAttributions({required this.onUnmatched});

  static const maxEntries = 200;

  static const timeoutTolerance = 5;

  static const chatId = 'chat';

  final void Function(ModActionEntry action) onUnmatched;
  final _held = <_Held>[];

  int get length => _held.length;

  static String keyFor(String action, String id) => '$action:$id';

  static String? keyOf(ModActionEntry entry) {
    final id = switch (entry.action) {
      'delete' => entry.messageId,
      'timeout' || 'ban' => entry.userId,
      'clear' => chatId,
      _ => null,
    };
    return id == null ? null : keyFor(entry.action, id);
  }

  static bool fits(ModActionEntry action, int? seconds) {
    final length = action.timeoutLength;
    if (action.action != 'timeout' || length == null || seconds == null) {
      return true;
    }
    return (length.inMilliseconds / 1000 - seconds).abs() <= timeoutTolerance ||
        roundedTimeoutSeconds(length) ==
            roundedTimeoutSeconds(Duration(seconds: seconds));
  }

  static ModActionEntry timed(ModActionEntry action, int? seconds) {
    if (action.action != 'timeout' || seconds == null) return action;
    return ModActionEntry(
      action: action.action,
      moderatorName: action.moderatorName,
      at: action.at,
      userId: action.userId,
      userName: action.userName,
      messageId: action.messageId,
      reason: action.reason,
      timeoutEndsAt: action.at.add(Duration(seconds: seconds)),
    );
  }

  ModActionEntry? takeAction(String key, {int? seconds}) {
    final i = _held.indexWhere(
      (held) =>
          held.key == key && held.action != null && fits(held.action!, seconds),
    );
    if (i < 0) return null;
    return timed(_held.removeAt(i).action!, seconds);
  }

  ({List<IRCMessage> content, ModActionEntry action})? takeContent(
    String key,
    ModActionEntry action,
  ) {
    final i = _held.indexWhere(
      (held) =>
          held.key == key && held.action == null && fits(action, held.seconds),
    );
    if (i < 0) return null;
    final held = _held.removeAt(i);
    return (content: held.content, action: timed(action, held.seconds));
  }

  void holdAction(String key, ModActionEntry action, DateTime now) => _hold((
    key: key,
    at: now,
    action: action,
    content: const [],
    seconds: null,
  ));

  void holdContent(
    String key,
    List<IRCMessage> content,
    DateTime now, {
    int? seconds,
  }) => _hold((
    key: key,
    at: now,
    action: null,
    content: content,
    seconds: seconds,
  ));

  void flush(Set<String> keys) {
    final flushed = [
      for (final held in _held)
        if (keys.contains(held.key)) ?held.action,
    ];
    _held.removeWhere((held) => held.action != null && keys.contains(held.key));
    flushed.forEach(onUnmatched);
  }

  void expire(DateTime cutoff) {
    while (_held.isNotEmpty && !_held.first.at.isAfter(cutoff)) {
      _dropOldest();
    }
  }

  void clear() => _held.clear();

  void _hold(_Held held) {
    _held.add(held);
    while (_held.length > maxEntries) {
      _dropOldest();
    }
  }

  void _dropOldest() {
    if (_held.removeAt(0).action case final action?) onUnmatched(action);
  }
}
