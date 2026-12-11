import 'package:mobx/mobx.dart';
import 'package:onset/apis/twitch_mod_logs_service.dart';
import 'package:onset/models/irc.dart';
import 'package:onset/screens/channel/chat/chat_history.dart';

part 'mod_message_history_store.g.dart';

typedef ModMessageHistoryLoader =
    Future<ModMessageHistoryPage?> Function(String? cursor);

class ModMessageHistoryStore = ModMessageHistoryBase
    with _$ModMessageHistoryStore;

abstract class ModMessageHistoryBase with Store {
  ModMessageHistoryBase({
    required ModMessageHistoryLoader load,
    required this.channelId,
    required this.channelLogin,
    this.viewerLogin,
    this.muted,
  }) : _load = load;

  final ModMessageHistoryLoader _load;
  final String channelId;
  final String channelLogin;
  final String? viewerLogin;
  final bool Function(String text)? muted;

  static const maxLines = 2000;

  final lines = ObservableList<IRCMessage>();
  final _ids = <String>{};
  final _cursors = <String>{};
  String? _cursor;
  var _started = false;
  var _disposed = false;

  @readonly
  var _loading = false;

  @readonly
  var _hasMore = true;

  @readonly
  var _failed = false;

  @readonly
  var _cutShort = false;

  @computed
  bool get reachedStart => !_hasMore && !_cutShort && lines.isNotEmpty;

  void dispose() => _disposed = true;

  @action
  Future<void> loadMore() async {
    if (_disposed || _loading || !_hasMore || _failed) return;
    _loading = true;
    try {
      while (!_disposed) {
        final firstPage = !_started;
        _started = true;
        final page = await _load(_cursor);
        if (_disposed || _apply(page, firstPage: firstPage) || !_hasMore) {
          return;
        }
      }
    } finally {
      _loading = false;
    }
  }

  @action
  bool _apply(ModMessageHistoryPage? page, {required bool firstPage}) {
    if (page == null) {
      if (firstPage) {
        _failed = true;
      } else {
        _cutShort = true;
      }
      _hasMore = false;
      return false;
    }
    final before = lines.length;
    final fresh =
        chatHistoryLines(
          page.messages,
          channelId: channelId,
          channelLogin: channelLogin,
          viewerLogin: viewerLogin,
          muted: muted,
        ).reversed.where((line) {
          final id = line.tags['id'];
          return id == null || _ids.add(id);
        });
    lines.addAll(fresh);
    final cursor = page.cursor;
    _cursor = cursor;
    _hasMore = page.hasMore && cursor != null && _cursors.add(cursor);
    if (_hasMore && lines.length >= maxLines) {
      _hasMore = false;
      _cutShort = true;
    }
    return lines.length > before;
  }
}
