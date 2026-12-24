import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../../core/core.dart';
import '../../data/data.dart';
import 'helpers.dart';

/// A class as faces to choose from, with the merit points each one has.
class MeritGrid extends StatelessWidget {
  const MeritGrid({
    super.key,
    required this.students,
    required this.points,
    required this.chosen,
    required this.caught,
    required this.faceKey,
    required this.onTap,
  });

  final List<Student> students;
  final int Function(String studentId) points;
  final Set<String> chosen;

  /// How many stars have landed on each student so far.
  final Map<String, int> caught;

  /// Finds a student's place on screen, for a star to aim at.
  final GlobalKey Function(String studentId) faceKey;
  final ValueChanged<Student> onTap;

  /// The middle of the face in the space given to one student.
  static Offset faceIn(Rect place) =>
      Offset(place.center.dx, place.top + _Face._gap + _Face._size / 2);

  @override
  Widget build(BuildContext context) {
    final names = firstNames(students);
    final tile = MediaQuery.textScalerOf(context).scale(66);
    return LayoutBuilder(
      builder: (context, box) {
        final across = (box.maxWidth / tile).floor().clamp(3, 8);
        return Wrap(
          runSpacing: 6,
          children: [
            for (final s in students)
              SizedBox(
                key: faceKey(s.id),
                width: box.maxWidth / across,
                child: _Face(
                  s,
                  name: names[s.id]!,
                  points: points(s.id),
                  chosen: chosen.contains(s.id),
                  caught: caught[s.id] ?? 0,
                  onTap: () => onTap(s),
                ),
              ),
          ],
        );
      },
    );
  }
}

class _Face extends StatelessWidget {
  const _Face(
    this.student, {
    required this.name,
    required this.points,
    required this.chosen,
    required this.caught,
    required this.onTap,
  });

  static const _gap = 6.0;
  static const _size = 62.0;

  final Student student;
  final String name;
  final int points;
  final bool chosen;
  final int caught;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final p = context.colors;
    final type = context.type;
    return Pressable(
      onTap: onTap,
      selected: chosen,
      dip: .92,
      label: '${student.name}, ${Fmt.count(points, 'point')}',
      excludeChildSemantics: true,
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: _gap),
        child: Column(
          children: [
            _Catch(
              caught,
              color: student.house.color,
              child: SizedBox.square(
                dimension: _size,
                child: Stack(
                  alignment: Alignment.center,
                  children: [
                    AnimatedContainer(
                      duration: context.motion(Motion.base),
                      curve: chosen ? Motion.pop : Motion.exit,
                      width: chosen ? _size : 50,
                      height: chosen ? _size : 50,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        border: Border.all(color: p.accent, width: 3),
                      ),
                    ),
                    Avatar(student, size: 52),
                    PositionedDirectional(
                      end: 0,
                      bottom: 0,
                      child: AnimatedScale(
                        scale: chosen ? 1 : 0,
                        duration: context.motion(Motion.base),
                        curve: chosen ? Motion.pop : Motion.exit,
                        child: Container(
                          width: 23,
                          height: 23,
                          decoration: BoxDecoration(
                            color: p.accent,
                            shape: BoxShape.circle,
                            border: Border.all(color: p.canvas, width: 2.5),
                          ),
                          child: Icon(
                            Symbols.check_rounded,
                            size: 14,
                            weight: 800,
                            color: p.onAccent,
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 4),
            Text(
              name,
              textAlign: TextAlign.center,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: type.caption.copyWith(
                color: p.ink,
                fontWeight: chosen ? FontWeight.w700 : FontWeight.w500,
              ),
            ),
            // Hollow until there is something to count.
            Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                points == 0
                    ? Icon(Symbols.star_rounded, size: 15, color: p.inkFaint)
                    : MeritStar(color: student.house.color, size: 15),
                if (points != 0) ...[
                  const SizedBox(width: 2),
                  Odometer('$points', style: type.caption),
                ],
              ],
            ),
          ],
        ),
      ),
    );
  }
}

/// A flat star in a house's colour.
class MeritStar extends StatelessWidget {
  const MeritStar({
    super.key,
    required this.color,
    this.size = 26,
    this.cutOut = false,
  });

  final Color color;
  final double size;

  /// Adds a paper edge, so it reads on top of anything it flies over.
  final bool cutOut;

  @override
  Widget build(BuildContext context) {
    final star = Icon(Symbols.star_rounded, fill: 1, size: size, color: color);
    if (!cutOut) return star;
    return Stack(
      alignment: Alignment.center,
      children: [
        Icon(
          Symbols.star_rounded,
          fill: 1,
          weight: 700,
          size: size * 1.34,
          color: context.colors.raised,
        ),
        star,
      ],
    );
  }
}

/// Gives a little under each star that lands, and lets a ring run out from it.
class _Catch extends StatefulWidget {
  const _Catch(this.count, {required this.color, required this.child});

  final int count;
  final Color color;
  final Widget child;

  @override
  State<_Catch> createState() => _CatchState();
}

class _CatchState extends State<_Catch> with SingleTickerProviderStateMixin {
  late final _controller = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 460),
    value: 1,
  );

  @override
  void didUpdateWidget(_Catch old) {
    super.didUpdateWidget(old);
    if (widget.count > old.count && !context.calm) _controller.forward(from: 0);
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AnimatedBuilder(
    animation: _controller,
    child: widget.child,
    builder: (context, child) {
      final t = _controller.value;
      // Dips on contact, springs past its size, then settles.
      final give = math.sin(t * math.pi * 2.4) * (1 - t) * (1 - t);
      return CustomPaint(
        foregroundPainter: t == 1 ? null : _RingPainter(t, widget.color),
        child: Transform.scale(scale: 1 - give * .2, child: child),
      );
    },
  );
}

class _RingPainter extends CustomPainter {
  const _RingPainter(this.t, this.color);

  final double t;
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final out = Motion.enter.transform(t);
    canvas.drawCircle(
      size.center(Offset.zero),
      size.width / 2 + out * 16,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 5 * (1 - t)
        ..color = color.withValues(alpha: 1 - t),
    );
  }

  @override
  bool shouldRepaint(_RingPainter old) => old.t != t || old.color != color;
}
