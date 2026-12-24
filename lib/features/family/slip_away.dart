import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../../core/core.dart';
import 'letter_paper.dart';

/// Takes a signed letter off the page: the ink dries, the letter is picked up,
/// folds in three, and drops away.
class SlipAway extends StatelessWidget {
  const SlipAway({
    super.key,
    required this.animation,
    required this.from,
    required this.to,
    required this.letter,
  });

  /// Runs once from 0 to 1 over [duration].
  final Animation<double> animation;

  /// Where the letter lay on the page.
  final Rect from;

  /// Whoever it goes to, written on the outside once it is folded.
  final String to;

  /// Builds the letter with its ink dry by some amount.
  final Widget Function(double dry) letter;

  static const duration = Duration(milliseconds: 2900);

  /// When the letter starts to fall, and the page may show the answer.
  static const dropsAt = .8;

  static double _part(double t, double from, double to) =>
      ((t - from) / (to - from)).clamp(0.0, 1.0);

  @override
  Widget build(BuildContext context) {
    final media = MediaQuery.of(context);
    final size = media.size;
    final room = Size(
      size.width - 72,
      (size.height - media.padding.vertical - 56) * .7,
    );
    final fit = math.min(
      1.0,
      math.min(room.width / from.width, room.height / from.height),
    );
    final centre = Offset(size.width / 2, size.height * .5);
    // The bar at the top of the page covers a letter that has scrolled up.
    final bar = media.padding.top + 56;

    // It floats above the page, so it needs its own ground for text styles.
    return IgnorePointer(
      child: Material(
        type: MaterialType.transparency,
        child: ExcludeSemantics(
          child: AnimatedBuilder(
            animation: animation,
            builder: (context, _) {
              final t = animation.value;
              final dry = Curves.easeInOut.transform(_part(t, .03, .3));
              final lift = Motion.move.transform(_part(t, .29, .47));
              final up = Motion.move.transform(_part(t, .46, .61));
              final down = Motion.move.transform(_part(t, .57, .73));
              final drop = Motion.exit.transform(_part(t, dropsAt - .02, 1));
              final at = Offset.lerp(from.center, centre, lift)!;
              final scale = 1 + (fit - 1) * lift;
              return ClipRect(
                clipper: _Below(bar * (1 - lift)),
                child: Stack(
                  children: [
                    Positioned(
                      left: at.dx - from.width / 2,
                      top: at.dy - from.height / 2,
                      width: from.width,
                      height: from.height,
                      child: Transform.translate(
                        offset: Offset(
                          0,
                          // A small lift before the fall.
                          drop * size.height * .85 -
                              math.sin(_part(t, .7, .84) * math.pi) * 14,
                        ),
                        child: Transform.rotate(
                          angle: drop * .22,
                          child: Transform.scale(
                            scale: scale,
                            child: up == 0
                                ? letter(dry)
                                : _Folding(
                                    up: up,
                                    down: down,
                                    to: to,
                                    child: letter(1),
                                  ),
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              );
            },
          ),
        ),
      ),
    );
  }
}

class _Below extends CustomClipper<Rect> {
  const _Below(this.top);

  final double top;

  @override
  Rect getClip(Size size) => Rect.fromLTRB(0, top, size.width, size.height);

  @override
  bool shouldReclip(_Below old) => old.top != top;
}

/// A sheet folding in three: the foot comes up, then the head comes down.
class _Folding extends StatelessWidget {
  const _Folding({
    required this.up,
    required this.down,
    required this.to,
    required this.child,
  });

  final double up;
  final double down;
  final String to;
  final Widget child;

  /// One third of the letter, which is laid out whole behind each opening.
  Widget _third(int index, double full) => ClipRect(
    child: OverflowBox(
      alignment: Alignment(0, index - 1.0),
      minHeight: full,
      maxHeight: full,
      child: child,
    ),
  );

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, box) {
      final h = box.maxHeight / 3;
      // Each fold covers a square edge with a round one, so the middle third
      // rounds off as they close over it.
      const round = Corners.tile;
      return Stack(
        clipBehavior: Clip.none,
        children: [
          Positioned(
            top: h,
            left: 0,
            right: 0,
            height: h,
            child: ClipRRect(
              borderRadius: BorderRadius.vertical(
                top: Radius.circular(round * down),
                bottom: Radius.circular(round * up),
              ),
              child: _third(1, box.maxHeight),
            ),
          ),
          Positioned(
            top: h * 2,
            left: 0,
            right: 0,
            height: h,
            child: _Flap(
              -up * math.pi,
              hinge: Alignment.topCenter,
              child: _third(2, box.maxHeight),
            ),
          ),
          Positioned(
            top: 0,
            left: 0,
            right: 0,
            height: h,
            child: _Flap(
              down * math.pi,
              hinge: Alignment.bottomCenter,
              outside: Text(
                to,
                textScaler: TextScaler.noScaling,
                style: context.type.pen.copyWith(
                  color: context.colors.ink,
                  fontSize: 30,
                ),
              ),
              child: _third(0, box.maxHeight),
            ),
          ),
        ],
      );
    },
  );
}

/// One third of the sheet, turning on its fold. Past upright, its back shows.
class _Flap extends StatelessWidget {
  const _Flap(
    this.angle, {
    required this.hinge,
    required this.child,
    this.outside,
  });

  final double angle;
  final Alignment hinge;
  final Widget child;

  /// Written on the back.
  final Widget? outside;

  @override
  Widget build(BuildContext context) {
    final p = context.colors;
    final turned = angle.abs() > math.pi / 2;
    // The side turned from the light is a little darker.
    final shade = math.sin(angle.abs()) * (p.isDark ? .22 : .1);
    return Transform(
      alignment: hinge,
      transform: Matrix4.identity()
        ..setEntry(3, 2, .0011)
        ..rotateX(angle),
      child: Stack(
        fit: StackFit.expand,
        children: [
          if (turned)
            Transform.flip(
              flipY: true,
              child: LetterPaper(
                striped: false,
                padding: EdgeInsets.zero,
                child: Center(child: outside),
              ),
            )
          else
            child,
          Positioned.fill(
            child: ColoredBox(color: Colors.black.withValues(alpha: shade)),
          ),
        ],
      ),
    );
  }
}
