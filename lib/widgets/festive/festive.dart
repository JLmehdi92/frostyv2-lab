import 'package:flutter/foundation.dart';
import 'package:flutter/scheduler.dart';
import 'package:flutter/widgets.dart';
import 'package:onset/screens/settings/stores/settings_store.dart';
import 'package:onset/widgets/motion/reduce_motion.dart';
import 'package:provider/provider.dart';

abstract final class Festive {
  static DateTime Function() clock = DateTime.now;

  static bool inSeason(DateTime now) =>
      now.month == 12 || (now.month == 1 && now.day == 1);

  static bool showsIn(BuildContext context) {
    final settings = context.read<SettingsStore?>();
    return (settings?.festiveEffects ?? false) &&
        inSeason(clock()) &&
        !reduceMotionOf(context);
  }

  static bool claimIntro(BuildContext context) =>
      showsIn(context) &&
      context.read<SettingsStore>().claimFestiveIntro(clock());

  static final _hidden = ValueNotifier<int>(0);
  static final _covered = ValueNotifier<int>(0);
  static int _count = 0;
  static int _popups = 0;
  static bool _scheduled = false;

  static ValueListenable<int> get hiddenBy => _hidden;

  static ValueListenable<int> get coveredBy => _covered;

  static void hide() {
    _count++;
    _publish();
  }

  static void show() {
    if (_count > 0) _count--;
    _publish();
  }

  static void _popupOpened() {
    _popups++;
    _publish();
  }

  static void _popupClosed() {
    if (_popups > 0) _popups--;
    _publish();
  }

  static void _publish() {
    if (_scheduled) return;
    _scheduled = true;
    SchedulerBinding.instance
      ..addPostFrameCallback((_) {
        _scheduled = false;
        _hidden.value = _count;
        _covered.value = _count + _popups;
      })
      ..scheduleFrame();
  }

  static final NavigatorObserver navigatorObserver = _PopupObserver();
}

class _PopupObserver extends NavigatorObserver {
  @override
  void didPush(Route<dynamic> route, Route<dynamic>? previousRoute) {
    if (route is PopupRoute) Festive._popupOpened();
  }

  @override
  void didPop(Route<dynamic> route, Route<dynamic>? previousRoute) {
    if (route is PopupRoute) Festive._popupClosed();
  }

  @override
  void didRemove(Route<dynamic> route, Route<dynamic>? previousRoute) {
    if (route is PopupRoute) Festive._popupClosed();
  }

  @override
  void didReplace({Route<dynamic>? newRoute, Route<dynamic>? oldRoute}) {
    if (oldRoute is PopupRoute) Festive._popupClosed();
    if (newRoute is PopupRoute) Festive._popupOpened();
  }
}
