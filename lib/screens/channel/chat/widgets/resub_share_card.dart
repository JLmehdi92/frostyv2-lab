import 'package:flutter/material.dart';
import 'package:flutter_mobx/flutter_mobx.dart';
import 'package:onset/apis/twitch_viewer_actions_service.dart';
import 'package:onset/l10n/l10n.dart';
import 'package:onset/models/resub_notification.dart';
import 'package:onset/screens/channel/chat/emote_menu/emote_menu_panel.dart';
import 'package:onset/screens/channel/chat/stores/chat_store.dart';
import 'package:onset/screens/channel/stores/channel_events_store.dart';
import 'package:onset/theme.dart';
import 'package:onset/widgets/motion/reduce_motion.dart';
import 'package:onset/widgets/sheet/onset_panel.dart';
import 'package:onset/widgets/sheet/onset_sheet.dart';
import 'package:onset/widgets/sheet/sheet_glyph.dart';

class ResubShareCard extends StatelessWidget {
  const ResubShareCard({super.key, required this.resub, this.onShare});

  final ResubNotification resub;
  final VoidCallback? onShare;

  static const shareKey = ValueKey('resub-share');

  @override
  Widget build(BuildContext context) {
    final colors = SheetColors.of(context);
    final dark = Theme.of(context).brightness == Brightness.dark;
    final l = context.l10n;
    return DecoratedBox(
      decoration: BoxDecoration(
        color: SheetPresentation.isPanel(context)
            ? (dark ? const Color(0xFF202020) : colors.well)
            : colors.well,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: colors.hairline,
          width: OnsetTokens.hairlineWidth,
        ),
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          spacing: 4,
          children: [
            Row(
              spacing: 8,
              children: [
                SheetGlyph(
                  SheetGlyphKind.cake,
                  strokeWidth: 1.9,
                  color: SheetColors.accentOf(context),
                ),
                Expanded(
                  child: Text(
                    l.resubShareTitle(months: resub.months),
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontFamily: OnsetTokens.bodyFamily,
                      fontSize: 14,
                      fontWeight: FontWeight.w700,
                      color: colors.text,
                    ),
                  ),
                ),
              ],
            ),
            Text(
              l.resubShareBody,
              style: TextStyle(
                fontFamily: OnsetTokens.bodyFamily,
                fontSize: 13,
                height: 1.35,
                color: colors.body,
              ),
            ),
            Padding(
              padding: const EdgeInsets.only(top: 4),
              child: TextButton(
                key: shareKey,
                onPressed: onShare,
                style: TextButton.styleFrom(
                  minimumSize: const Size(0, 44),
                  padding: const EdgeInsets.symmetric(horizontal: 16),
                  backgroundColor: SheetColors.accentOf(context),
                  foregroundColor: SheetColors.onAccentOf(context),
                  shape: const StadiumBorder(),
                  tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                  textStyle: const TextStyle(
                    fontFamily: OnsetTokens.bodyFamily,
                    fontSize: 13,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                child: Text(l.streakShareInChat),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

Future<void> shareResubInChat(
  BuildContext context,
  ChannelEventsStore events, {
  ChatStore? chatStore,
}) async {
  final messenger = ScaffoldMessenger.maybeOf(context);
  final l = context.l10n;
  final message = await showDialog<String>(
    context: context,
    builder: (_) => ResubShareDialog(chatStore: chatStore),
  );
  if (message == null) return;
  final outcome = await events.shareResub(message: message);
  if (outcome == null || messenger == null || !messenger.mounted) return;
  messenger
    ..hideCurrentSnackBar()
    ..showSnackBar(
      SnackBar(
        content: Text(
          outcome == ViewerActionOutcome.done
              ? l.resubSharedInChat
              : l.viewerActionResult(status: outcome.name),
        ),
      ),
    );
}

class ResubShareBanner extends StatelessWidget {
  const ResubShareBanner({super.key, required this.events, this.chatStore});

  final ChannelEventsStore events;
  final ChatStore? chatStore;

  static const shareKey = ValueKey('resub-banner-share');
  static const dismissKey = ValueKey('resub-banner-dismiss');

  @override
  Widget build(BuildContext context) => Observer(
    builder: (context) {
      final resub = events.showResubBanner ? events.resubNotification : null;
      return AnimatedSwitcher(
        duration: motionDuration(context, const Duration(milliseconds: 200)),
        transitionBuilder: (child, animation) => FadeTransition(
          opacity: animation,
          child: SizeTransition(
            sizeFactor: animation,
            axisAlignment: -1,
            child: child,
          ),
        ),
        child: resub == null
            ? const SizedBox.shrink()
            : Padding(
                key: ValueKey(resub.tokenId),
                padding: const EdgeInsets.only(top: 6),
                child: _ResubBannerRow(
                  resub: resub,
                  onShare: () =>
                      shareResubInChat(context, events, chatStore: chatStore),
                  onDismiss: events.dismissResubBanner,
                ),
              ),
      );
    },
  );
}

class _ResubBannerRow extends StatelessWidget {
  const _ResubBannerRow({
    required this.resub,
    required this.onShare,
    required this.onDismiss,
  });

  final ResubNotification resub;
  final VoidCallback onShare;
  final VoidCallback onDismiss;

  @override
  Widget build(BuildContext context) {
    final colors = SheetColors.of(context);
    final l = context.l10n;
    return MediaQuery.withClampedTextScaling(
      maxScaleFactor: 1.3,
      child: Container(
        padding: const EdgeInsetsDirectional.fromSTEB(12, 10, 4, 10),
        decoration: ShapeDecoration(
          color: colors.sheet,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(14),
            side: BorderSide(
              color: colors.ring,
              width: OnsetTokens.hairlineWidth,
            ),
          ),
        ),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Padding(
              padding: const EdgeInsets.only(top: 1),
              child: SheetGlyph(
                SheetGlyphKind.cake,
                size: 18,
                strokeWidth: 1.9,
                color: SheetColors.accentOf(context),
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                spacing: 8,
                children: [
                  Text(
                    l.resubShareTitle(months: resub.months),
                    style: TextStyle(
                      fontFamily: OnsetTokens.bodyFamily,
                      fontSize: 13,
                      fontWeight: FontWeight.w600,
                      height: 1.3,
                      color: colors.text,
                    ),
                  ),
                  TextButton(
                    key: ResubShareBanner.shareKey,
                    onPressed: onShare,
                    style: TextButton.styleFrom(
                      minimumSize: const Size(0, 44),
                      padding: const EdgeInsets.symmetric(horizontal: 16),
                      backgroundColor: SheetColors.accentOf(context),
                      foregroundColor: SheetColors.onAccentOf(context),
                      shape: const StadiumBorder(),
                      tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                      textStyle: const TextStyle(
                        fontFamily: OnsetTokens.bodyFamily,
                        fontSize: 13,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    child: Text(l.resubShareSend),
                  ),
                ],
              ),
            ),
            IconButton(
              key: ResubShareBanner.dismissKey,
              tooltip: l.commonHide,
              style: IconButton.styleFrom(
                fixedSize: const Size(40, 40),
                minimumSize: const Size(40, 40),
                padding: EdgeInsets.zero,
                tapTargetSize: MaterialTapTargetSize.shrinkWrap,
              ),
              icon: SheetGlyph(
                SheetGlyphKind.close,
                size: 14,
                strokeWidth: 2.2,
                color: colors.tertiary,
              ),
              onPressed: onDismiss,
            ),
          ],
        ),
      ),
    );
  }
}

class ResubShareDialog extends StatefulWidget {
  const ResubShareDialog({super.key, this.chatStore});

  final ChatStore? chatStore;

  static const messageKey = ValueKey('resub-share-message');
  static const sendKey = ValueKey('resub-share-send');
  static const emotesKey = ValueKey('resub-share-emotes');

  @override
  State<ResubShareDialog> createState() => _ResubShareDialogState();
}

class _ResubShareDialogState extends State<ResubShareDialog> {
  final _message = TextEditingController();
  var _emotesOpen = false;

  @override
  void dispose() {
    _message.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    final field = SheetTextField(
      key: ResubShareDialog.messageKey,
      controller: _message,
      hint: l.resubShareMessageHint,
      maxLength: TwitchViewerActionsService.maxResubMessageLength,
    );
    return OnsetDialog(
      title: l.resubShareDialogTitle,
      content: switch (widget.chatStore) {
        null => field,
        final chatStore => Observer(
          builder: (context) {
            final emotes = chatStore.assetsStore.userEmoteSectionToEmotes;
            if (emotes.isEmpty) return field;
            final colors = SheetColors.of(context);
            final accent = SheetColors.accentOf(context);
            return Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              spacing: 8,
              children: [
                Row(
                  spacing: 4,
                  children: [
                    Expanded(child: field),
                    Semantics(
                      selected: _emotesOpen,
                      child: IconButton(
                        key: ResubShareDialog.emotesKey,
                        tooltip: l.chatEmoteMenu,
                        style: IconButton.styleFrom(
                          fixedSize: const Size(44, 44),
                          minimumSize: const Size(44, 44),
                          padding: EdgeInsets.zero,
                          backgroundColor: _emotesOpen
                              ? accent.withValues(alpha: 0.14)
                              : null,
                        ),
                        icon: SheetGlyph(
                          SheetGlyphKind.emote,
                          color: _emotesOpen ? accent : colors.secondary,
                        ),
                        onPressed: () =>
                            setState(() => _emotesOpen = !_emotesOpen),
                      ),
                    ),
                  ],
                ),
                AnimatedSize(
                  duration: motionDuration(
                    context,
                    const Duration(milliseconds: 200),
                  ),
                  alignment: Alignment.topCenter,
                  child: _emotesOpen
                      ? SizedBox(
                          height: 220,
                          child: EmoteMenuPanel(
                            chatStore: chatStore,
                            twitchEmotes: emotes,
                            onEmote: (emote) =>
                                chatStore.addEmote(emote, into: _message),
                          ),
                        )
                      : const SizedBox(width: double.infinity),
                ),
              ],
            );
          },
        ),
      },
      actions: [
        SheetButton(
          label: l.commonCancel,
          tone: SheetButtonTone.text,
          onPressed: () => Navigator.pop(context),
        ),
        SheetButton(
          key: ResubShareDialog.sendKey,
          label: l.resubShareSend,
          onPressed: () => Navigator.pop(context, _message.text),
        ),
      ],
    );
  }
}
