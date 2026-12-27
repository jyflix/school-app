import 'package:flutter/rendering.dart';
import 'package:material_ui/material_ui.dart';

/// Lets no new touch in for a moment after a sheet opens or closes, and when
/// somebody signs in or out.
///
/// Many people tap twice where once is enough. The first tap opens a question,
/// and without this the second one would answer it, or press whatever lies
/// under a sheet that is on its way out. Pages have the same rule in
/// `PageTurn`. A finger that is already down is left alone, and so are screen
/// readers, which do not press by touching the glass.
class TapGuard extends StatefulWidget {
  const TapGuard({super.key, required this.child});

  final Widget child;

  static TapGuardState? of(BuildContext context) =>
      context.findAncestorStateOfType<TapGuardState>();

  @override
  State<TapGuard> createState() => TapGuardState();
}

class TapGuardState extends State<TapGuard>
    with SingleTickerProviderStateMixin {
  /// A little longer than the gap in a slow double tap, whether or not
  /// animations are turned off.
  late final _moment = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 350),
    animationBehavior: AnimationBehavior.preserve,
  );

  /// The moment begins once the next frame is up. What opens there may take a
  /// slow phone a while to build, and the finger does not wait for it.
  void hold() {
    if (!mounted) return;
    _moment.forward(from: 0);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _moment.forward(from: 0);
    });
  }

  @override
  void dispose() {
    _moment.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => _Gate(_moment, child: widget.child);
}

/// Answers at the moment of the touch, so nothing is built or painted again.
class _Gate extends SingleChildRenderObjectWidget {
  const _Gate(this.moment, {super.child});

  final AnimationController moment;

  @override
  RenderObject createRenderObject(BuildContext context) => _RenderGate(moment);

  @override
  void updateRenderObject(BuildContext context, _RenderGate renderObject) =>
      renderObject.moment = moment;
}

class _RenderGate extends RenderProxyBox {
  _RenderGate(this.moment);

  AnimationController moment;

  @override
  bool hitTest(BoxHitTestResult result, {required Offset position}) =>
      !moment.isAnimating && super.hitTest(result, position: position);
}
