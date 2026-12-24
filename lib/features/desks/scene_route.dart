import 'package:material_ui/material_ui.dart';

/// A page that fades in around something flying into it, while the page below
/// stays where it is. The back swipe still works as it does everywhere else.
class SceneRoute<T> extends MaterialPageRoute<T> {
  SceneRoute({
    required super.builder,
    super.settings,
    this.enter = const Duration(milliseconds: 720),
    this.leave = const Duration(milliseconds: 560),
  });

  final Duration enter;
  final Duration leave;

  @override
  Duration get transitionDuration => enter;

  @override
  Duration get reverseTransitionDuration => leave;

  @override
  bool canTransitionFrom(TransitionRoute<dynamic> previousRoute) => false;

  @override
  Widget buildTransitions(
    BuildContext context,
    Animation<double> animation,
    Animation<double> secondaryAnimation,
    Widget child,
  ) {
    final swiping = popGestureInProgress;
    return FadeTransition(
      opacity: swiping
          ? kAlwaysCompleteAnimation
          : animation.drive(CurveTween(curve: const Interval(.3, .72))),
      child: super.buildTransitions(
        context,
        swiping ? animation : kAlwaysCompleteAnimation,
        secondaryAnimation,
        child,
      ),
    );
  }
}
