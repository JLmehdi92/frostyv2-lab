Map<String, Object?> modLogsChatNode({
  String id = 'm-1',
  String sentAt = '2026-11-02T18:04:05.000Z',
  bool isDeleted = false,
  String text = 'hello Kappa',
  Object? fragments,
  Object? sender = const {
    'id': '33',
    'login': 'troll',
    'displayName': 'Troll',
    'chatColor': '#1E90FF',
  },
}) => {
  '__typename': 'ViewerCardModLogsChatMessage',
  'id': id,
  'sentAt': sentAt,
  'isDeleted': isDeleted,
  'sender': sender,
  'senderBadges': [
    {'setID': 'subscriber', 'version': '12'},
  ],
  'content': {
    'text': text,
    'fragments':
        fragments ??
        [
          {'text': 'hello ', 'content': null},
          {
            'text': 'Kappa',
            'content': {'__typename': 'Emote', 'id': '25'},
          },
        ],
  },
};

Map<String, Object?> modLogsPage(
  List<Object?> nodes, {
  String? cursor = 'cursor-page-1',
  bool hasNextPage = true,
}) => {
  'data': {
    'viewerCardModLogs': {
      'messages': {
        'edges': [
          for (final node in nodes) {'cursor': cursor, 'node': node},
        ],
        'pageInfo': {'hasNextPage': hasNextPage},
      },
    },
  },
  'extensions': {'operationName': 'ViewerCardModLogsMessagesBySender'},
};

final modLogsSamplePage = modLogsPage([
  modLogsChatNode(id: 'm-3', sentAt: '2026-11-03T10:00:00.000Z'),
  {
    '__typename': 'ViewerCardModLogsModActionsMessage',
    'timestamp': '2026-11-02T19:00:00.000Z',
    'content': {'fallbackString': 'troll was timed out'},
  },
  modLogsChatNode(
    id: 'm-2',
    sentAt: '2026-11-02T18:30:00.000Z',
    isDeleted: true,
    text: 'rude words',
    fragments: [
      {'text': 'rude words', 'content': null},
    ],
  ),
  modLogsChatNode(),
]);

const modLogsNotModerator = {
  'data': {'viewerCardModLogs': null},
};

const modLogsErrorUnion = {
  'data': {
    'viewerCardModLogs': {
      'messages': {'code': 'FORBIDDEN'},
    },
  },
};

const modLogsGqlError = {
  'errors': [
    {'message': 'failed integrity check'},
  ],
  'data': null,
};

Map<String, Object?> modLogsCounts({
  Object? messages = 1284,
  bool hasNextPage = false,
  Object? timeouts = 3,
  bool moreTimeouts = false,
  Object? bans = 1,
  bool moreBans = false,
}) => {
  'data': {
    'viewerCardModLogs': {
      'messages': {
        'count': messages,
        'pageInfo': {'hasNextPage': hasNextPage},
      },
      'timeouts': {
        'count': timeouts,
        'pageInfo': {'hasNextPage': moreTimeouts},
      },
      'bans': {
        'count': bans,
        'pageInfo': {'hasNextPage': moreBans},
      },
    },
  },
};
