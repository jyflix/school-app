import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../../core/core.dart';
import '../../data/data.dart';
import 'badge.dart';

/// A badge in one of the two places it flies between: the printer and the rail.
class BadgeHero extends StatelessWidget {
  const BadgeHero({
    super.key,
    required this.place,
    required this.visitor,
    this.brief = false,
    required this.child,
  });

  /// The page the badge lands on, so two rails never claim the same one.
  final String place;
  final Visitor visitor;

  /// Whether the badge that lands here is a small one in its short form.
  final bool brief;
  final Widget child;

  /// How long the way to the rail takes.
  static const flight = Duration(milliseconds: 620);

  @override
  Widget build(BuildContext context) => context.calm
      ? child
      : Hero(
          tag: ('badge', place, visitor.id),
          curve: Curves.linear,
          createRectTween: (from, to) => _HangPath(begin: from, end: to),
          flightShuttleBuilder: (_, way, _, _, _) => Material(
            type: MaterialType.transparency,
            child: LayoutBuilder(
              builder: (context, box) => VisitorBadge(
                visitor,
                width: box.maxWidth,
                // The page it came from is leaving, so this runs from 1 to 0.
                brief: brief ? 1 - way.value : 0,
              ),
            ),
          ),
          child: child,
        );
}

/// Carried to just above its hook, then dropped onto it.
class _HangPath extends RectTween {
  _HangPath({super.begin, super.end});

  static const _above = 24.0;
  static const _over = .76;

  @override
  Rect lerp(double t) {
    final carried = Motion.move.transform(math.min(1, t / _over));
    final dropped = Curves.easeInQuad.transform(
      ((t - _over) / (1 - _over)).clamp(0.0, 1.0),
    );
    return Rect.lerp(
      begin,
      end!.shift(const Offset(0, -_above)),
      carried,
    )!.shift(Offset(0, dropped * _above));
  }
}
