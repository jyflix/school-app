import 'dart:ui' show lerpDouble;

import 'package:material_ui/material_ui.dart';

import '../../core/core.dart';

/// A card away from the middle of the stack: it leans, and shows the word it is
/// heading for.
class HeldCard extends StatelessWidget {
  const HeldCard({
    super.key,
    required this.offset,
    required this.lean,
    required this.enough,
    required this.size,
    required this.child,
  });

  /// How far it is from the middle.
  final Offset offset;

  /// 1 when held by the top half, -1 by the bottom half.
  final double lean;

  /// How far sideways it has to go to count.
  final double enough;
  final Size size;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final share = (offset.dx / size.width).clamp(-1.4, 1.4);
    return Transform(
      alignment: Alignment.center,
      transform: Matrix4.identity()
        ..translateByDouble(offset.dx, offset.dy, 0, 1)
        ..rotateZ(share * .3 * lean),
      child: SizedBox.fromSize(
        size: size,
        child: Stack(
          fit: StackFit.expand,
          clipBehavior: Clip.none,
          children: [
            child,
            if (offset.dx != 0)
              Positioned(
                top: 54,
                left: offset.dx > 0 ? 16 : null,
                right: offset.dx > 0 ? null : 16,
                child: IgnorePointer(
                  child: _Heading(
                    known: offset.dx > 0,
                    sure: (offset.dx.abs() / enough).clamp(0.0, 1.0),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

/// The word a dragged card is heading for.
class _Heading extends StatelessWidget {
  const _Heading({required this.known, required this.sure});

  final bool known;

  /// 0 at rest, 1 once letting go would count.
  final double sure;

  @override
  Widget build(BuildContext context) {
    final p = context.colors;
    final settled = sure >= 1;
    final fill = known ? p.goodText : p.ink;
    return ExcludeSemantics(
      child: Opacity(
        opacity: Curves.easeOut.transform(sure),
        child: Transform.rotate(
          angle: known ? -.12 : .12,
          child: AnimatedScale(
            scale: settled ? 1.12 : lerpDouble(.7, .94, sure)!,
            duration: context.motion(Motion.base),
            curve: Motion.pop,
            child: DecoratedBox(
              decoration: BoxDecoration(
                color: fill,
                borderRadius: BorderRadius.circular(Corners.control),
              ),
              child: Padding(
                padding: const EdgeInsets.fromLTRB(11, 8, 14, 8),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(
                      known ? Symbols.check_rounded : Symbols.replay_rounded,
                      size: 24,
                      weight: 700,
                      color: p.canvas,
                    ),
                    const SizedBox(width: 6),
                    Text(
                      known ? 'I know it' : 'Again',
                      textScaler: TextScaler.noScaling,
                      style: context.type.heading.copyWith(
                        color: p.canvas,
                        fontSize: 21,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
