import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../data/stores/session_store.dart';

/// Timing and easing shared by every animation in the app.
abstract final class Motion {
  /// Press feedback, small fades.
  static const quick = Duration(milliseconds: 160);

  /// Most state changes.
  static const base = Duration(milliseconds: 260);

  /// Things that travel or grow.
  static const slow = Duration(milliseconds: 420);

  /// One-off moments worth watching.
  static const scene = Duration(milliseconds: 700);

  /// Arriving: quick to start, long to settle.
  static const enter = Cubic(.16, 1, .3, 1);

  /// Moving from one place to another.
  static const move = Cubic(.6, 0, .2, 1);

  /// Leaving.
  static const exit = Cubic(.5, 0, .9, .4);

  /// Arriving with a small overshoot, for things that land.
  static const pop = Cubic(.3, 1.45, .5, 1);

  /// How long each neighbour waits before following the last.
  static const stagger = Duration(milliseconds: 45);
}

extension MotionContext on BuildContext {
  /// True when the person asked for less movement, in this app or in their
  /// phone's settings. Skip travel and loops; short fades are fine.
  bool get calm => MediaQuery.disableAnimationsOf(this);

  /// [duration], or nothing at all when [calm].
  Duration motion(Duration duration) => calm ? Duration.zero : duration;
}

/// Small vibrations, switched off in settings.
abstract final class Haptic {
  static bool _on(BuildContext context) =>
      Provider.of<SessionStore?>(context, listen: false)?.haptics ?? true;

  /// Passing a notch: a dial, a stepper, a page.
  static void tick(BuildContext context) {
    if (_on(context)) HapticFeedback.selectionClick();
  }

  /// Something changed because you touched it.
  static void tap(BuildContext context) {
    if (_on(context)) HapticFeedback.lightImpact();
  }

  /// Something finished: sent, paid, saved.
  static void success(BuildContext context) {
    if (_on(context)) HapticFeedback.mediumImpact();
  }

  /// Something was refused.
  static void warn(BuildContext context) {
    if (_on(context)) HapticFeedback.heavyImpact();
  }
}
