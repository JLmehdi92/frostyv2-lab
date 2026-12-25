import 'package:flutter/material.dart';
import 'package:flutter_mobx/flutter_mobx.dart';
import 'package:mobx/mobx.dart';
import 'package:onset/screens/channel/hype_train/hype_train_timings.dart';
import 'package:onset/screens/channel/hype_train/stores/hype_train_store.dart';
import 'package:onset/screens/channel/hype_train/widgets/hype_train_approaching_banner.dart';
import 'package:onset/screens/channel/hype_train/widgets/hype_train_banner.dart';
import 'package:onset/screens/channel/hype_train/widgets/hype_train_end_strip.dart';
import 'package:onset/screens/channel/hype_train/widgets/hype_train_sheet.dart';
import 'package:onset/screens/channel/hype_train/widgets/hype_train_tokens.dart';
import 'package:onset/widgets/motion/reduce_motion.dart';

/// Where the hype train lives on screen: nothing when there is no train,
/// else the approaching banner, the banner (or its pill) or the end strip.
/// While mounted it is the store's presenter.
class HypeTrainSlot extends StatefulWidget {
  const HypeTrainSlot({
    super.key,
    required this.store,
    required this.onLearnMore,
    this.compact = false,
    this.onOpenDetails,
    this.detailsMaxHeight,
  });

  final HypeTrainStore store;

  /// Opens the hype train guide (honouring the external-browser setting).
  final VoidCallback onLearnMore;

  /// Compact: the details open here (a sheet) instead of below.
  final VoidCallback? onOpenDetails;

  /// Room for the details below the banner (they stay closed under 60 px);
  /// defaults to 45% of the screen.
  final double? detailsMaxHeight;

  /// Landscape: a one-line banner and short sequences.
  final bool compact;

  @override
  State<HypeTrainSlot> createState() => _HypeTrainSlotState();
}

class _HypeTrainSlotState extends State<HypeTrainSlot> {
  late ReactionDisposer _collapsedReaction;
  var _reduceMotion = false;

  @override
  void initState() {
    super.initState();
    widget.store.attachPresenter();
    _collapsedReaction = reaction(
      (_) => widget.store.collapsed,
      (_) => _updatePresentation(),
    );
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _reduceMotion = reduceMotionOf(context);
    _updatePresentation();
  }

  @override
  void didUpdateWidget(HypeTrainSlot oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.store != widget.store) {
      oldWidget.store.detachPresenter();
      widget.store.attachPresenter();
      _collapsedReaction();
      _collapsedReaction = reaction(
        (_) => widget.store.collapsed,
        (_) => _updatePresentation(),
      );
    }
    _updatePresentation();
  }

  void _updatePresentation() => widget.store.updatePresentation(
    compact: widget.compact || widget.store.collapsed,
    reduceMotion: _reduceMotion,
  );

  @override
  void dispose() {
    _collapsedReaction();
    widget.store.detachPresenter();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final store = widget.store;
    return AnimatedSize(
      duration: HtTimings.short,
      curve: Curves.easeOut,
      alignment: Alignment.topCenter,
      child: Observer(
        builder: (context) {
          final openHere = widget.compact ? widget.onOpenDetails : null;
          final Widget child;
          final String key;
          switch (store.phase) {
            case HtPhase.hidden:
              return const SizedBox(width: double.infinity, height: 0);
            case HtPhase.approaching:
              key = 'approaching';
              child = HypeTrainApproachingBanner(
                store: store,
                compact: widget.compact,
                onTap: openHere,
              );
            case HtPhase.ongoing || HtPhase.ending:
              key = store.collapsed ? 'pill' : 'banner';
              child = store.collapsed
                  ? HypeTrainPill(store: store)
                  : HypeTrainBanner(
                      store: store,
                      compact: widget.compact,
                      onTap: openHere,
                    );
            case HtPhase.rewards || HtPhase.expired:
              key = 'strip';
              child = HypeTrainEndStrip(store: store);
          }
          final switcher = AnimatedSwitcher(
            duration: HtTimings.short,
            child: KeyedSubtree(key: ValueKey('ht-slot-$key'), child: child),
          );
          final room =
              widget.detailsMaxHeight ??
              MediaQuery.sizeOf(context).height * 0.45;
          final details =
              store.expanded &&
              !widget.compact &&
              !store.collapsed &&
              room >= 60;
          // One structure whatever shows, so the banner survives opening
          // the details and cross-fades into the pill. The pill draws its
          // own: the card turns clear and flat under it.
          final pill = key == 'pill';
          return Material(
            key: const ValueKey('ht-card'),
            color: pill
                ? Colors.transparent
                : HtNeutrals.of(Theme.of(context).brightness).backgroundFloat,
            elevation: pill ? 0 : HtDims.elevation,
            borderRadius: BorderRadius.circular(HtDims.radius),
            clipBehavior: Clip.antiAlias,
            // With the details open, the card keeps to the banner's base
            // height and the details' room (the caller's budget): a banner
            // grown for its words takes it from the details.
            child: ConstrainedBox(
              constraints: BoxConstraints(
                maxHeight: details
                    ? room + htBannerHeight(MediaQuery.textScalerOf(context))
                    : double.infinity,
              ),
              child: LayoutBuilder(
                builder: (context, constraints) {
                  final sheet = ConstrainedBox(
                    constraints: BoxConstraints(maxHeight: room),
                    child: SingleChildScrollView(
                      child: HypeTrainSheet(
                        store: store,
                        onLearnMore: widget.onLearnMore,
                      ),
                    ),
                  );
                  return Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      switcher,
                      // The details open below the banner, over the oldest
                      // messages, in the same card; under a banner grown
                      // for its subtitle they give up what it took.
                      if (details)
                        constraints.hasBoundedHeight
                            ? Flexible(child: sheet)
                            : sheet,
                    ],
                  );
                },
              ),
            ),
          );
        },
      ),
    );
  }
}
