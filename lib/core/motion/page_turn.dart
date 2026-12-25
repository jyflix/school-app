import 'package:material_ui/material_ui.dart';

import 'motion.dart';

/// How one page follows another: the way each phone does it, with three things
/// put right.
///
/// The page that opens is drawn live, so its rows arrive while it does. A page
/// that is still on its way in, or has only just been uncovered, takes no taps:
/// the second half of a double tap would land on whatever happens to be there.
/// And for people who asked for less motion a page fades in where it stands.
/// A back swipe still follows the finger, because it is the finger that moves
/// it.
class PageTurn extends PageTransitionsBuilder {
  const PageTurn(this._usual);

  final PageTransitionsBuilder _usual;

  /// How much of the way a page has to go before it can be tapped.
  static const _ready = .75;

  @override
  Duration get transitionDuration => _usual.transitionDuration;

  @override
  Duration get reverseTransitionDuration => _usual.reverseTransitionDuration;

  @override
  DelegatedTransitionBuilder? get delegatedTransition =>
      _usual.delegatedTransition;

  @override
  Widget buildTransitions<T>(
    PageRoute<T> route,
    BuildContext context,
    Animation<double> animation,
    Animation<double> secondaryAnimation,
    Widget child,
  ) {
    final leaving = animation.status == AnimationStatus.reverse;
    final swiped = route.popGestureInProgress;
    final still = context.calm && !swiped;
    final arriving =
        animation.status == AnimationStatus.forward && animation.value < _ready;
    final uncovered =
        secondaryAnimation.status == AnimationStatus.reverse &&
        1 - secondaryAnimation.value < _ready;
    return IgnorePointer(
      ignoring: !swiped && (arriving || uncovered),
      child: FadeTransition(
        // Either way it is done halfway, and going back starts at once.
        opacity: still
            ? animation.drive(
                CurveTween(
                  curve: leaving
                      ? const Interval(.5, 1)
                      : const Interval(0, .5),
                ),
              )
            : kAlwaysCompleteAnimation,
        child: _usual.buildTransitions(
          route,
          context,
          still ? kAlwaysCompleteAnimation : animation,
          still ? kAlwaysDismissedAnimation : secondaryAnimation,
          child,
        ),
      ),
    );
  }
}
