import 'dart:async' show TimeoutException;

import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart';
import 'package:onset/apis/base_api_client.dart' hide TimeoutException;
import 'package:onset/apis/twitch_tv_session_interceptor.dart';
import 'package:onset/constants.dart';
import 'package:onset/models/chat_history.dart';

@immutable
class ModMessageHistoryPage {
  const ModMessageHistoryPage({
    required this.messages,
    required this.cursor,
    required this.hasMore,
  });

  final List<ChatHistoryMessage> messages;
  final String? cursor;
  final bool hasMore;
}

@immutable
class ModLogCounts {
  const ModLogCounts({
    required this.messages,
    required this.moreMessages,
    this.timeouts,
    this.moreTimeouts = false,
    this.bans,
    this.moreBans = false,
  });

  final int messages;
  final bool moreMessages;
  final int? timeouts;
  final bool moreTimeouts;
  final int? bans;
  final bool moreBans;
}

class TwitchModLogsService extends BaseApiClient {
  TwitchModLogsService(Dio dio, {this.timeout = const Duration(seconds: 4)})
    : super(dio, '');

  final Duration timeout;

  static const pageSize = 50;

  static const countLimit = 1000;

  static const actionCountLimit = 99;

  static final _numericId = RegExp(r'^[0-9]{1,20}$');
  static final _cursor = RegExp(r'^[\x21-\x7E]{1,1024}$');

  static const _query =
      'query ViewerCardModLogsMessagesBySender(\$channelID: ID!, '
      '\$senderID: ID!, \$cursor: Cursor) { '
      'viewerCardModLogs(channelID: \$channelID, targetID: \$senderID) { '
      'messages(first: $pageSize, after: \$cursor) { '
      '... on ViewerCardModLogsMessagesConnection { '
      'edges { cursor node { __typename '
      '... on ViewerCardModLogsChatMessage { id sentAt isDeleted '
      'sender { id login displayName chatColor } '
      'senderBadges(channelID: \$channelID) { setID version } '
      'content { text fragments { text content { __typename '
      '... on Emote { id } } } } } } } '
      'pageInfo { hasNextPage } } } } }';

  static const _countsQuery =
      'query ViewerCardModLogsCounts(\$channelID: ID!, \$targetID: ID!) { '
      'viewerCardModLogs(channelID: \$channelID, targetID: \$targetID) { '
      'messages(first: $countLimit, excludeModActions: true) { '
      '... on ViewerCardModLogsMessagesConnection { count '
      'pageInfo { hasNextPage } } } '
      'timeouts: targetedActions(first: $actionCountLimit, type: TIMEOUT) { '
      '... on ModLogsTargetedActionsConnection { count '
      'pageInfo { hasNextPage } } } '
      'bans: targetedActions(first: $actionCountLimit, type: BAN) { '
      '... on ModLogsTargetedActionsConnection { count '
      'pageInfo { hasNextPage } } } } }';

  Future<ModMessageHistoryPage?> messagesBySender({
    required String channelId,
    required String senderId,
    required TwitchTvCredentials credentials,
    String? cursor,
    CancelToken? cancelToken,
    void Function(String rejectedToken)? onRejected,
  }) async {
    if (!_numericId.hasMatch(channelId) ||
        !_numericId.hasMatch(senderId) ||
        (cursor != null && !_cursor.hasMatch(cursor))) {
      return null;
    }
    return _ask(
      'ViewerCardModLogsMessagesBySender',
      _query,
      {'channelID': channelId, 'senderID': senderId, 'cursor': cursor},
      parsePage,
      credentials,
      cancelToken,
      onRejected,
    );
  }

  Future<ModLogCounts?> counts({
    required String channelId,
    required String targetId,
    required TwitchTvCredentials credentials,
    CancelToken? cancelToken,
    void Function(String rejectedToken)? onRejected,
  }) async {
    if (!_numericId.hasMatch(channelId) || !_numericId.hasMatch(targetId)) {
      return null;
    }
    return _ask(
      'ViewerCardModLogsCounts',
      _countsQuery,
      {'channelID': channelId, 'targetID': targetId},
      parseCounts,
      credentials,
      cancelToken,
      onRejected,
    );
  }

  Future<T?> _ask<T>(
    String operationName,
    String query,
    Map<String, Object?> variables,
    T? Function(Object? body) parse,
    TwitchTvCredentials credentials,
    CancelToken? cancelToken,
    void Function(String rejectedToken)? onRejected,
  ) async {
    final cancel = cancelToken ?? CancelToken();
    try {
      final body =
          await post<Object?>(
            kTwitchGqlUrl,
            headers: TwitchTvSessionInterceptor.headersFor(credentials),
            data: {
              'operationName': operationName,
              'query': query,
              'variables': variables,
            },
            cancelToken: cancel,
            followRedirects: false,
          ).timeout(
            timeout,
            onTimeout: () {
              cancel.cancel();
              throw TimeoutException('Mod logs', timeout);
            },
          );
      return parse(body);
    } on UnauthorizedException {
      onRejected?.call(credentials.session.accessToken);
      return null;
    } catch (e) {
      if (kDebugMode) debugPrint('Mod logs unavailable: ${e.runtimeType}');
      return null;
    }
  }

  @visibleForTesting
  static ModLogCounts? parseCounts(Object? body) {
    if (body is! Map || body['errors'] != null) return null;
    final data = body['data'];
    final logs = data is Map ? data['viewerCardModLogs'] : null;
    if (logs is! Map) return null;
    int? count(Object? connection) => switch (connection) {
      {'count': final int count} when count >= 0 => count,
      _ => null,
    };
    bool capped(Object? connection, int limit) => switch (connection) {
      {'count': final int count, 'pageInfo': {'hasNextPage': true}} =>
        count == limit,
      _ => false,
    };
    final messages = count(logs['messages']);
    if (messages == null) return null;
    return ModLogCounts(
      messages: messages,
      moreMessages: capped(logs['messages'], countLimit),
      timeouts: count(logs['timeouts']),
      moreTimeouts: capped(logs['timeouts'], actionCountLimit),
      bans: count(logs['bans']),
      moreBans: capped(logs['bans'], actionCountLimit),
    );
  }

  @visibleForTesting
  static ModMessageHistoryPage? parsePage(Object? body) {
    if (body is! Map || body['errors'] != null) return null;
    final data = body['data'];
    final logs = data is Map ? data['viewerCardModLogs'] : null;
    final connection = logs is Map ? logs['messages'] : null;
    if (connection is! Map) return null;
    final edges = connection['edges'];
    if (edges is! List) return null;
    final messages = <ChatHistoryMessage>[];
    String? cursor;
    for (final edge in edges.take(pageSize * 2)) {
      if (edge is! Map) continue;
      final edgeCursor = edge['cursor'];
      if (edgeCursor is String && _cursor.hasMatch(edgeCursor)) {
        cursor = edgeCursor;
      }
      final node = edge['node'];
      if (node is! Map) continue;
      final type = node['__typename'];
      if (type != null && type != 'ViewerCardModLogsChatMessage') continue;
      final message = ChatHistoryMessage.tryParse({
        ...node,
        'deletedAt': node['isDeleted'] == true ? true : null,
      });
      if (message != null) messages.add(message);
    }
    final pageInfo = connection['pageInfo'];
    final hasNext = pageInfo is Map && pageInfo['hasNextPage'] == true;
    return ModMessageHistoryPage(
      messages: messages,
      cursor: cursor,
      hasMore: hasNext && cursor != null,
    );
  }
}
