import 'package:material_ui/material_ui.dart';

/// Holds buttons that do something else once [value] has changed.
///
/// Whatever comes in their place takes no taps until the second half of a
/// double tap has passed. Otherwise it would do the next thing as well.
class OneStep extends StatefulWidget {
  const OneStep({super.key, required this.value, required this.child});

  /// What a tap changes, such as a status.
  final Object? value;
  final Widget child;

  @override
  State<OneStep> createState() => _OneStepState();
}

class _OneStepState extends State<OneStep> with SingleTickerProviderStateMixin {
  late final AnimationController _fresh;

  @override
  void initState() {
    super.initState();
    _fresh = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 500),
      // Fingers are no faster with motion off.
      animationBehavior: AnimationBehavior.preserve,
    );
  }

  @override
  void didUpdateWidget(OneStep old) {
    super.didUpdateWidget(old);
    if (old.value != widget.value) _fresh.forward(from: 0);
  }

  @override
  void dispose() {
    _fresh.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AnimatedBuilder(
    animation: _fresh,
    builder: (context, child) =>
        AbsorbPointer(absorbing: _fresh.isAnimating, child: child),
    child: widget.child,
  );
}
