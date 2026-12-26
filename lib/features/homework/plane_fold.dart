import 'package:material_ui/material_ui.dart';

/// How far along each fold is, from 0 (flat) to 1 (done).
@immutable
class PlaneFold {
  const PlaneFold({
    this.tuck = 0,
    this.corners = 0,
    this.edges = 0,
    this.half = 0,
    this.wings = 0,
    this.lean = 0,
  }) : assert(
         edges <= 0 || corners >= 1,
         'The edges can only come in once the corners are down.',
       );

  /// A finished plane.
  static const done = PlaneFold(
    tuck: 1,
    corners: 1,
    edges: 1,
    half: 1,
    wings: 1,
  );

  /// The foot of a long page goes up behind it.
  final double tuck;

  /// Both top corners come in to the middle.
  final double corners;

  /// The slanted edges come in to the middle again.
  final double edges;

  /// The two halves close like a book.
  final double half;

  /// The wings open out from the body.
  final double wings;

  /// Seen a little from one side, -1 to 1, as it banks.
  final double lean;
}
