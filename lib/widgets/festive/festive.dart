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
}

class FestiveScope extends InheritedWidget {
  const FestiveScope({super.key, required this.on, required super.child});

  final bool on;

  static bool of(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<FestiveScope>()?.on ?? false;

  @override
  bool updateShouldNotify(FestiveScope old) => old.on != on;
}
