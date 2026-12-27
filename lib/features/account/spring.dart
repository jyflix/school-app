import 'package:flutter/physics.dart';

/// A value on a spring. It goes to its [target] from wherever it is and at the
/// speed it has, so it can be sent somewhere else at any moment.
class Spring {
  Spring(
    this.value, {
    required double stiffness,
    required double damping,
    required this.fine,
  }) : target = value,
       _pull = SpringDescription(
         mass: 1,
         stiffness: stiffness,
         damping: damping,
       );

  double value;
  double target;

  /// Per second.
  double speed = 0;

  /// A difference too small to see.
  final double fine;
  final SpringDescription _pull;

  bool get still => value == target && speed == 0;

  void jump([double? to]) {
    value = target = to ?? target;
    speed = 0;
  }

  void step(double seconds) {
    if (still) return;
    final s = SpringSimulation(_pull, value, target, speed);
    value = s.x(seconds);
    speed = s.dx(seconds);
    if ((value - target).abs() < fine && speed.abs() < fine * 20) jump();
  }
}
