import 'package:onset/apis/twitch_mod_api.dart';
import 'package:onset/models/irc.dart';
import 'package:onset/screens/channel/chat/chat_commands.dart';
import 'package:onset/screens/channel/chat/mod_tools/mod_action_text.dart';
import 'package:onset/screens/channel/chat/mod_tools/mod_events.dart';

typedef _Held = ({
  String key,
  DateTime at,
  ModActionEntry? action,
  List<IRCMessage> content,
  int? seconds,
  String? confirmation,
});

class ModCall {
  ModCall(this.key);

  final String key;
  var reported = false;
}

class ModAttributions {
  ModAttributions({required this.onUnmatched, this.onUnconfirmed});

  static const maxEntries = 200;

  static const confirmationWindow = Duration(seconds: 15);

  static const timeoutTolerance = 5;

  static const chatId = 'chat';

  final void Function(ModActionEntry action) onUnmatched;
  final void Function(String text)? onUnconfirmed;
  final _held = <_Held>[];
  final _calls = <ModCall>[];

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

  static String confirmationKey(String action, String target) =>
      'said:$action:${target.toLowerCase()}';

  static String confirmationKeyOf(ModActionEntry entry) {
    final action = entry.action == 'untimeout' ? 'unban' : entry.action;
    return confirmationKey(action, switch (action) {
      'delete' => entry.messageId ?? '',
      'unraid' => chatId,
      _ => entry.userLogin ?? chatId,
    });
  }

  static String? confirmationKeyFor(
    ModerationCommand command,
  ) => switch (command) {
    BanCommand(:final login) => confirmationKey('ban', login),
    TimeoutCommand(:final login) => confirmationKey('timeout', login),
    UnbanCommand(:final login) => confirmationKey('unban', login),
    WarnCommand(:final login) => confirmationKey('warn', login),
    DeleteMessageCommand(:final messageId) => confirmationKey(
      'delete',
      messageId,
    ),
    RoleCommand(:final login, :final role, :final granted) => confirmationKey(
      '${granted ? '' : 'un'}${role == ChannelRole.moderator ? 'mod' : 'vip'}',
      login,
    ),
    RaidCommand(:final login) => confirmationKey('raid', login),
    UnraidCommand() => confirmationKey('unraid', chatId),
    ChatModeCommand(:final mode, :final on) => confirmationKey(
      '${mode.name.toLowerCase()}${on ? '' : 'off'}',
      chatId,
    ),
    _ => null,
  };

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
      moderatorId: action.moderatorId,
      userId: action.userId,
      userLogin: action.userLogin,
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
          held.key == key &&
          held.action == null &&
          held.confirmation == null &&
          fits(action, held.seconds),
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
    confirmation: null,
  ));

  void holdConfirmation(String key, String text, DateTime now) => _hold((
    key: key,
    at: now,
    action: null,
    content: const [],
    seconds: null,
    confirmation: text,
  ));

  ModCall startCall(String key) {
    final call = ModCall(key);
    _calls.add(call);
    return call;
  }

  bool endCall(ModCall call) {
    _calls.remove(call);
    return call.reported;
  }

  void confirm(String key) {
    for (final call in _calls) {
      if (call.key == key && !call.reported) {
        call.reported = true;
        return;
      }
    }
    final i = _held.indexWhere(
      (held) => held.key == key && held.confirmation != null,
    );
    if (i >= 0) _held.removeAt(i);
  }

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
    confirmation: null,
  ));

  void flush(Set<String> keys) {
    final flushed = [
      for (final held in _held)
        if (keys.contains(held.key)) ?held.action,
    ];
    _held.removeWhere((held) => held.action != null && keys.contains(held.key));
    flushed.forEach(onUnmatched);
  }

  void expire(DateTime now, Duration window) {
    final due = <_Held>[];
    _held.removeWhere((held) {
      final until = held.at.add(
        held.confirmation == null ? window : confirmationWindow,
      );
      if (until.isAfter(now)) return false;
      due.add(held);
      return true;
    });
    due.forEach(_drop);
  }

  void clear() {
    _held.clear();
    _calls.clear();
  }

  void _hold(_Held held) {
    _held.add(held);
    while (_held.length > maxEntries) {
      _drop(_held.removeAt(0));
    }
  }

  void _drop(_Held held) {
    if (held.action case final action?) onUnmatched(action);
    if (held.confirmation case final text?) onUnconfirmed?.call(text);
  }
}
