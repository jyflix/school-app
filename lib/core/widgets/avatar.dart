import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../../data/hash.dart';
import '../../data/models/people.dart';
import '../../data/seed/seed_people.dart';
import '../figures/figure.dart';
import '../figures/figures.dart';
import '../motion/effects.dart';
import '../theme/theme.dart';

/// A person's picture: their own little sunrise, always the same for them, with
/// their initials on top. Those you meet on the first screen have a face.
class Avatar extends StatelessWidget {
  const Avatar(this.person, {super.key, this.size = 44, this.live = false});

  /// Null draws an empty place, for someone who has left.
  final Person? person;
  final double size;

  /// Adds the sun dot, for someone who is in a lesson or on a bus right now.
  final bool live;

  static const _scenes = <(Color sky, Color hill)>[
    (Color(0xFFBFE3FF), Color(0xFF6FB1F0)),
    (Color(0xFFFFD9C7), Color(0xFFF59B7C)),
    (Color(0xFFCDEFD9), Color(0xFF6CC79A)),
    (Color(0xFFE3D8FF), Color(0xFFAD97F2)),
    (Color(0xFFFFE1EC), Color(0xFFF08DB4)),
    (Color(0xFFCFF0F0), Color(0xFF62BFC4)),
    (Color(0xFFFFEFC9), Color(0xFFEFB04A)),
    (Color(0xFFDDE3F0), Color(0xFF9AACCD)),
  ];

  /// Everybody on the first screen, and the small one there is Leo.
  static bool _hasFace(Person person) =>
      person.id == Cast.leo || Cast.demoFor[person.role] == person.id;

  @override
  Widget build(BuildContext context) {
    final person = this.person;
    final seed = person?.id ?? '?';
    final (sky, hill) = _scenes[stableHash(seed) % _scenes.length];
    final face = SizedBox.square(
      dimension: size,
      child: ClipOval(
        child: person != null && _hasFace(person)
            ? CustomPaint(painter: _FacePainter(person.role, person.id, sky))
            : CustomPaint(
                painter: _AvatarPainter(
                  sky: sky,
                  hill: hill,
                  sunAt: stableUnit('sun/$seed'),
                ),
                child: Center(
                  child: Text(
                    person?.initials ?? '?',
                    textScaler: TextScaler.noScaling,
                    maxLines: 1,
                    style: context.type.number.copyWith(
                      color: const Color(0xFF14171F),
                      fontSize: size * .37,
                      height: 1.1,
                    ),
                  ),
                ),
              ),
      ),
    );
    return ExcludeSemantics(
      child: live
          ? Stack(
              clipBehavior: Clip.none,
              children: [
                face,
                PositionedDirectional(
                  end: -1,
                  bottom: -1,
                  child: DecoratedBox(
                    decoration: BoxDecoration(
                      color: context.colors.canvas,
                      shape: BoxShape.circle,
                    ),
                    child: Padding(
                      padding: const EdgeInsets.all(2.5),
                      child: LiveDot(size: size * .22),
                    ),
                  ),
                ),
              ],
            )
          : face,
    );
  }
}

/// Head and shoulders of somebody on the first screen, in front of a sky.
class _FacePainter extends CustomPainter {
  const _FacePainter(this.role, this.id, this.sky);

  final Role role;
  final String id;
  final Color sky;

  @override
  void paint(Canvas canvas, Size size) {
    final s = size.shortestSide;
    canvas
      ..drawRect(Offset.zero & size, Paint()..color = sky)
      ..save()
      ..translate(s / 2, s * 1.17)
      ..scale(s / 88);
    if (id == Cast.leo) {
      drawSmallOne(canvas);
    } else {
      drawFigure(canvas, role, const Pose(), portrait: true);
    }
    canvas.restore();
  }

  @override
  bool shouldRepaint(_FacePainter old) => old.id != id || old.sky != sky;
}

class _AvatarPainter extends CustomPainter {
  const _AvatarPainter({
    required this.sky,
    required this.hill,
    required this.sunAt,
  });

  final Color sky;
  final Color hill;
  final double sunAt;

  @override
  void paint(Canvas canvas, Size size) {
    final s = size.shortestSide;
    final angle = math.pi * (.12 + sunAt * .76);
    final sun = Offset(
      s / 2 - math.cos(angle) * s * .33,
      s * .66 - math.sin(angle) * s * .42,
    );
    final paint = Paint()..color = sky;
    canvas.drawRect(Offset.zero & size, paint);
    canvas.drawCircle(
      sun,
      s * .34,
      paint..color = Color.lerp(sky, Colors.white, .55)!,
    );
    canvas.drawCircle(sun, s * .17, paint..color = const Color(0xFFFFC93C));
    canvas.drawPath(
      Path()
        ..moveTo(0, s * .74)
        ..quadraticBezierTo(s * .5, s * .5, s, s * .74)
        ..lineTo(s, s)
        ..lineTo(0, s)
        ..close(),
      paint..color = hill,
    );
  }

  @override
  bool shouldRepaint(_AvatarPainter old) =>
      old.sky != sky || old.hill != hill || old.sunAt != sunAt;
}

/// A few overlapping avatars, then how many more.
class AvatarStack extends StatelessWidget {
  const AvatarStack(this.people, {super.key, this.size = 32, this.max = 4});

  final List<Person> people;
  final double size;
  final int max;

  @override
  Widget build(BuildContext context) {
    final p = context.colors;
    final shown = people.take(max).toList();
    final more = people.length - shown.length;
    final step = size * .7;
    final count = shown.length + (more > 0 ? 1 : 0);
    if (count == 0) return const SizedBox.shrink();
    return Semantics(
      label: '${people.length} people',
      child: SizedBox(
        width: size + step * (count - 1),
        height: size,
        child: Stack(
          children: [
            for (final (i, person) in shown.indexed)
              PositionedDirectional(
                start: step * i,
                child: _ring(p, Avatar(person, size: size - 4)),
              ),
            if (more > 0)
              PositionedDirectional(
                start: step * shown.length,
                child: _ring(
                  p,
                  Container(
                    width: size - 4,
                    height: size - 4,
                    alignment: Alignment.center,
                    decoration: BoxDecoration(
                      color: p.wash,
                      shape: BoxShape.circle,
                    ),
                    child: Text(
                      '+$more',
                      textScaler: TextScaler.noScaling,
                      style: context.type.number.copyWith(fontSize: size * .33),
                    ),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }

  Widget _ring(Palette p, Widget child) => DecoratedBox(
    decoration: BoxDecoration(color: p.canvas, shape: BoxShape.circle),
    child: Padding(padding: const EdgeInsets.all(2), child: child),
  );
}
