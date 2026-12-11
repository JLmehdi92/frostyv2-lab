import 'package:collection/collection.dart';
import 'package:dio/dio.dart' show CancelToken;
import 'package:flutter/material.dart';
import 'package:flutter_mobx/flutter_mobx.dart';
import 'package:intl/intl.dart';
import 'package:onset/apis/twitch_mod_logs_service.dart';
import 'package:onset/l10n/l10n.dart';
import 'package:onset/models/irc.dart';
import 'package:onset/screens/channel/chat/mod_tools/stores/mod_message_history_store.dart';
import 'package:onset/screens/channel/chat/mod_tools/widgets/user_card_mod_panel.dart';
import 'package:onset/screens/channel/chat/muted_words.dart';
import 'package:onset/screens/channel/chat/stores/chat_store.dart';
import 'package:onset/screens/channel/chat/widgets/chat_message.dart';
import 'package:onset/screens/channel/chat/widgets/chat_moderation_bar.dart';
import 'package:onset/screens/channel/chat/widgets/user_card_info.dart';
import 'package:onset/screens/channel_profile/channel_profile_screen.dart';
import 'package:onset/screens/settings/stores/settings_store.dart';
import 'package:onset/screens/settings/stores/twitch_tv_session_store.dart';
import 'package:onset/screens/whispers/whisper_conversation.dart';
import 'package:onset/theme.dart';
import 'package:onset/utils/common_utils.dart';
import 'package:onset/widgets/alert_message.dart';
import 'package:onset/widgets/onset_scrollbar.dart';
import 'package:onset/widgets/profile_picture.dart';
import 'package:onset/widgets/sheet/onset_panel.dart';
import 'package:onset/widgets/sheet/onset_sheet.dart';
import 'package:onset/widgets/sheet/sheet_glyph.dart';
import 'package:onset/widgets/user_actions_modal.dart';
import 'package:provider/provider.dart';

/// Opens someone's user card: a sheet on a
/// phone (under the video), a panel beside the chat on a tablet when
/// [anchor] (what was tapped) leaves room for it.
Future<void> showChatUserCard(
  BuildContext context, {
  required ChatStore chatStore,
  required String username,
  required String userId,
  required String displayName,
  Rect? anchor,
}) => showSheetOrPanel<void>(
  context: context,
  size: ChatUserModal.panelSize,
  sides: const [PanelSide.left, PanelSide.right, PanelSide.above],
  anchor: anchor,
  region: PanelRegion.of(context),
  builder: (context) => ChatUserModal(
    chatStore: chatStore,
    username: username,
    userId: userId,
    displayName: displayName,
  ),
);

class ChatUserModal extends StatefulWidget {
  final ChatStore chatStore;
  final String username;
  final String displayName;
  final String userId;

  const ChatUserModal({
    super.key,
    required this.chatStore,
    required this.username,
    required this.displayName,
    required this.userId,
  });

  /// The tablet panel.
  static const panelSize = Size(384, 344);

  /// The phone sheet.
  static const sheetHeight = 470.0;

  @override
  State<ChatUserModal> createState() => _ChatUserModalState();
}

class _ChatUserModalState extends State<ChatUserModal> {
  ModMessageHistoryStore? _history;
  Future<ModLogCounts?>? _counts;
  final _historyScroll = ScrollController();
  final _historyCancel = CancelToken();
  final _countsCancel = CancelToken();

  @override
  void initState() {
    super.initState();
    _history = _historyStore()?..loadMore();
    _counts = _countsRequest();
  }

  @override
  void dispose() {
    _history?.dispose();
    _historyCancel.cancel();
    _countsCancel.cancel();
    _historyScroll.dispose();
    super.dispose();
  }

  ModMessageHistoryStore? _historyStore() {
    final service = context.read<TwitchModLogsService?>();
    final session = context.read<TwitchTvSessionStore?>();
    final store = widget.chatStore;
    if (service == null ||
        session == null ||
        session.credentials == null ||
        !store.canModerate) {
      return null;
    }
    return ModMessageHistoryStore(
      load: (cursor) async {
        final credentials = session.credentials;
        if (credentials == null) return null;
        return service.messagesBySender(
          channelId: store.channelId,
          senderId: widget.userId,
          credentials: credentials,
          cursor: cursor,
          cancelToken: _historyCancel,
          onRejected: session.markRejected,
        );
      },
      channelId: store.channelId,
      channelLogin: store.channelName,
      viewerLogin: store.auth.user.details?.login,
      muted: (text) => isMuted(
        text,
        store.settings.mutedWords,
        wholeWord: store.settings.matchWholeWord,
      ),
    );
  }

  Future<ModLogCounts?>? _countsRequest() {
    final service = context.read<TwitchModLogsService?>();
    final session = context.read<TwitchTvSessionStore?>();
    final credentials = session?.credentials;
    final store = widget.chatStore;
    if (service == null ||
        session == null ||
        credentials == null ||
        !store.canModerate) {
      return null;
    }
    return service.counts(
      channelId: store.channelId,
      targetId: widget.userId,
      credentials: credentials,
      cancelToken: _countsCancel,
      onRejected: session.markRejected,
    );
  }

  bool get _showsHistory => !(_history?.failed ?? true);

  Widget _action({
    required String tooltip,
    required SheetGlyphKind glyph,
    required VoidCallback onPressed,
  }) => IconButton(
    tooltip: tooltip,
    onPressed: onPressed,
    style: IconButton.styleFrom(
      fixedSize: const Size(44, 44),
      minimumSize: const Size(44, 44),
      padding: EdgeInsets.zero,
      tapTargetSize: MaterialTapTargetSize.shrinkWrap,
    ),
    icon: SheetGlyph(glyph, color: SheetColors.of(context).text),
  );

  @override
  Widget build(BuildContext context) {
    final name = getReadableName(widget.displayName, widget.username);
    final colors = SheetColors.of(context);
    final dense = SheetPresentation.isPanel(context);

    final header = Padding(
      padding: EdgeInsets.fromLTRB(16, dense ? 12 : 6, dense ? 6 : 4, 0),
      child: Row(
        spacing: 12,
        children: [
          ProfilePicture(userLogin: widget.username, radius: dense ? 22 : 24),
          Expanded(
            child: Tooltip(
              message: name,
              child: Text(
                name,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: SheetText.subtitle.copyWith(color: colors.text),
              ),
            ),
          ),
          Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (widget.chatStore.auth.isLoggedIn)
                _action(
                  tooltip: context.l10n.chatReply,
                  glyph: SheetGlyphKind.reply,
                  onPressed: () {
                    widget.chatStore.textController.text =
                        '@${widget.username} ';
                    Navigator.pop(context);
                    widget.chatStore.safeRequestFocus();
                  },
                ),
              if (widget.chatStore.auth.isLoggedIn &&
                  widget.chatStore.whispers != null)
                _action(
                  tooltip: context.l10n.chatUserWhisper,
                  glyph: SheetGlyphKind.whisper,
                  onPressed: () {
                    final navigator = Navigator.of(context);
                    navigator
                      ..pop()
                      ..push(
                        WhisperConversation.route(
                          store: widget.chatStore.whispers!,
                          userId: widget.userId,
                          login: widget.username,
                          displayName: name,
                        ),
                      );
                  },
                ),
              _action(
                tooltip: context.l10n.chatUserProfile,
                glyph: SheetGlyphKind.profile,
                onPressed: () {
                  Navigator.pop(context);
                  ChannelProfileScreen.open(
                    context,
                    login: widget.username,
                    userId: widget.userId,
                    displayName: name,
                    // The streamer of this chat: Watch goes back to it.
                    fromChannel:
                        widget.username.toLowerCase() ==
                        widget.chatStore.channelName.toLowerCase(),
                  );
                },
              ),
              _action(
                tooltip: context.l10n.chatMoreOptions,
                glyph: SheetGlyphKind.more,
                onPressed: () => showOnsetSheet<void>(
                  context: context,
                  panel: true,
                  builder: (context) => UserActionsModal(
                    authStore: widget.chatStore.auth,
                    name: name,
                    userLogin: widget.username,
                    userId: widget.userId,
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );

    final info = Builder(
      builder: (context) {
        final store = widget.chatStore;
        final isBroadcaster =
            widget.username.toLowerCase() == store.channelName.toLowerCase();
        return UserCardInfo(
          api: store.twitchApi,
          userId: widget.userId,
          channelId: store.channelId,
          showFollowAge: store.canModerate && !isBroadcaster,
          dense: dense,
          badges: userCardBadges(
            store.messages.lastWhereOrNull(
              (message) => message.user == widget.username,
            ),
            store.assetsStore.twitchBadgesToObject,
            context.l10n,
          ),
        );
      },
    );

    final moderation = Observer(
      builder: (context) {
        final store = widget.chatStore;
        final login = widget.username.toLowerCase();
        // Twitch refuses actions on the broadcaster and on oneself.
        if (!store.canModerate ||
            login == store.channelName.toLowerCase() ||
            login == store.auth.user.details?.login.toLowerCase()) {
          return const SizedBox.shrink();
        }
        final badges =
            store.messages
                .lastWhereOrNull((message) => message.user == widget.username)
                ?.tags['badges'] ??
            '';
        return Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            UserCardModPills(
              tools: store.modTools,
              userId: widget.userId,
              dense: dense,
            ),
            Padding(
              padding: const EdgeInsets.only(top: 12),
              child: ChatModerationBar(
                login: widget.username,
                name: name,
                dense: dense,
                onModerate: (command) =>
                    store.moderate(command, userId: widget.userId),
              ),
            ),
            Align(
              alignment: AlignmentDirectional.centerStart,
              child: Padding(
                padding: const EdgeInsets.fromLTRB(8, 4, 8, 0),
                child: TextButton.icon(
                  onPressed: () => showOnsetSheet<void>(
                    context: context,
                    panel: true,
                    builder: (context) => UserCardModActions(
                      chatStore: store,
                      login: widget.username,
                      userId: widget.userId,
                      name: name,
                      isModerator: badges.contains('moderator/'),
                      isVip: badges.contains('vip/'),
                    ),
                  ),
                  style: TextButton.styleFrom(
                    foregroundColor: colors.secondary,
                    textStyle: SheetText.pill,
                  ),
                  icon: SheetGlyph(
                    SheetGlyphKind.shield,
                    size: 16,
                    color: colors.secondary,
                  ),
                  label: Text(context.l10n.modToolsMoreActions),
                ),
              ),
            ),
          ],
        );
      },
    );

    final divider = Container(
      height: OnsetTokens.hairlineWidth,
      margin: EdgeInsets.fromLTRB(16, dense ? 2 : 4, 16, 0),
      color: colors.hairline,
    );

    Widget scaled(Widget child) => MediaQuery(
      data: MediaQuery.of(context).copyWith(
        textScaler: TextScaler.linear(widget.chatStore.settings.messageScale),
      ),
      child: DefaultTextStyle(
        style: DefaultTextStyle.of(
          context,
        ).style.copyWith(fontSize: widget.chatStore.settings.fontSize),
        child: child,
      ),
    );

    DateTime? sentAt(IRCMessage line) =>
        switch (int.tryParse(line.tags['tmi-sent-ts'] ?? '')) {
          final ms? => DateTime.fromMillisecondsSinceEpoch(ms),
          null => null,
        };

    Widget hairline() => Expanded(
      child: Container(
        height: OnsetTokens.hairlineWidth,
        color: colors.hairline,
      ),
    );

    final small = SheetText.status.copyWith(
      fontSize: 11.5,
      color: colors.tertiary,
    );

    Widget messages({required bool shrinkWrap}) => Observer(
      builder: (context) {
        final history = _history;
        final showsHistory = history != null && !history.failed;
        final live = widget.chatStore.messages.reversed
            .where((message) => message.user == widget.username)
            .toList();
        final liveIds = {for (final line in live) ?line.tags['id']};
        final rows = [
          ...live,
          if (showsHistory)
            ...history.lines.where(
              (line) => !liveIds.contains(line.tags['id']),
            ),
        ];
        if (showsHistory) {
          final slots = [
            for (final (index, line) in rows.indexed)
              if (sentAt(line) != null) index,
          ];
          final timed = [for (final index in slots) rows[index]];
          mergeSort(timed, compare: (a, b) => sentAt(b)!.compareTo(sentAt(a)!));
          for (final (position, index) in slots.indexed) {
            rows[index] = timed[position];
          }
        }
        final settings = widget.chatStore.settings;
        final showsTimes = settings.showUserCardTimes;
        final rowTimes =
            showsTimes && settings.timestampType == TimestampType.disabled;
        final hasMore = showsHistory && history.hasMore;
        if (rows.isEmpty && !hasMore) {
          return Padding(
            padding: const EdgeInsets.symmetric(vertical: 24),
            child: AlertMessage(
              message: showsHistory
                  ? context.l10n.chatUserNoMessageHistory
                  : context.l10n.chatUserNoRecentMessages,
            ),
          );
        }
        final reachedStart = showsHistory && history.reachedStart;
        final locale = dateLocaleOf(context.l10n);
        final days = DateFormat.yMMMd(locale);
        final times = DateFormat.jm(locale);
        return scaled(
          OnsetScrollbar(
            controller: _historyScroll,
            child: ListView.builder(
              controller: _historyScroll,
              reverse: true,
              shrinkWrap: shrinkWrap,
              padding: EdgeInsets.fromLTRB(4, dense ? 10 : 8, 4, 14),
              itemCount: rows.length + 1,
              itemBuilder: (context, index) {
                if (index == rows.length) {
                  if (hasMore) {
                    WidgetsBinding.instance.addPostFrameCallback(
                      (_) => history.loadMore(),
                    );
                    return Semantics(
                      label: context.l10n.chatUserMessageHistoryLoading,
                      child: Padding(
                        padding: const EdgeInsets.all(12),
                        child: Center(
                          child: SizedBox.square(
                            dimension: 18,
                            child: CircularProgressIndicator(
                              strokeWidth: 2,
                              color: colors.secondary,
                            ),
                          ),
                        ),
                      ),
                    );
                  }
                  if (!reachedStart) return const SizedBox.shrink();
                  return Padding(
                    padding: const EdgeInsets.fromLTRB(12, 8, 12, 12),
                    child: Text(
                      context.l10n.chatUserMessageHistoryEnd,
                      textAlign: TextAlign.center,
                      style: SheetText.status.copyWith(color: colors.tertiary),
                    ),
                  );
                }
                final line = rows[index];
                final sent = sentAt(line);
                final older = index + 1 < rows.length
                    ? sentAt(rows[index + 1])
                    : null;
                return Column(
                  key: ValueKey(line.tags['id'] ?? index),
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    if (showsTimes &&
                        sent != null &&
                        (older == null || !DateUtils.isSameDay(sent, older)))
                      Padding(
                        padding: const EdgeInsets.fromLTRB(12, 10, 12, 2),
                        child: Row(
                          spacing: 8,
                          children: [
                            hairline(),
                            Text(days.format(sent), style: small),
                            hairline(),
                          ],
                        ),
                      ),
                    if (sent != null && rowTimes)
                      Padding(
                        padding: const EdgeInsets.fromLTRB(12, 6, 12, 0),
                        child: Text(times.format(sent), style: small),
                      ),
                    ChatMessage(
                      ircMessage: line,
                      chatStore: widget.chatStore,
                      isModal: true,
                    ),
                  ],
                );
              },
            ),
          ),
        );
      },
    );

    Widget label(String text) => SheetSectionLabel(
      text,
      padding: const EdgeInsets.fromLTRB(16, 10, 16, 0),
    );

    final counts = FutureBuilder<ModLogCounts?>(
      future: _counts,
      builder: (context, snapshot) {
        final counts = snapshot.data;
        final loading = snapshot.connectionState != ConnectionState.done;
        if (_counts == null || (counts == null && !loading)) {
          return const SizedBox.shrink();
        }
        final l = context.l10n;
        return Padding(
          padding: EdgeInsets.fromLTRB(16, dense ? 6 : 2, 16, 0),
          child: Text(
            counts == null
                ? ''
                : [
                    if (counts.moreMessages)
                      l.chatUserMessageCountMore(count: counts.messages)
                    else
                      l.chatUserMessageCount(count: counts.messages),
                    if (counts.timeouts case final timeouts? when timeouts > 0)
                      counts.moreTimeouts
                          ? l.chatUserTimeoutCountMore(count: timeouts)
                          : l.chatUserTimeoutCount(count: timeouts),
                    if (counts.bans case final bans? when bans > 0)
                      counts.moreBans
                          ? l.chatUserBanCountMore(count: bans)
                          : l.chatUserBanCount(count: bans),
                  ].reduce(
                    (start, next) =>
                        l.chatUserCardCounts(start: start, next: next),
                  ),
            style: small,
            strutStyle: StrutStyle.fromTextStyle(small, forceStrutHeight: true),
          ),
        );
      },
    );

    final top = [
      header,
      info,
      moderation,
      divider,
      if (!dense)
        Observer(
          warnWhenNoObservables: false,
          builder: (context) => label(
            _showsHistory
                ? context.l10n.chatUserMessageHistory
                : context.l10n.chatUserRecentMessages,
          ),
        ),
      counts,
    ];

    return SizedBox(
      height: dense ? null : ChatUserModal.sheetHeight,
      child: LayoutBuilder(
        builder: (context, constraints) {
          // A short screen (a phone turned) scrolls the whole card.
          if (constraints.maxHeight < (dense ? 280 : 380)) {
            return SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  ...top,
                  ConstrainedBox(
                    constraints: const BoxConstraints(maxHeight: 200),
                    child: messages(shrinkWrap: true),
                  ),
                ],
              ),
            );
          }
          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              ...top,
              Expanded(child: messages(shrinkWrap: false)),
            ],
          );
        },
      ),
    );
  }
}
