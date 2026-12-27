import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../../core/core.dart';
import '../../data/data.dart';
import 'crowd_motion.dart';
import 'crowd_plan.dart';

/// The hour of the day that goes with each role, which is where the sky goes
/// when they are picked: noon for the principal, the last run home for the
/// driver.
extension RoleHour on Role {
  double get hour => switch (this) {
    Role.student => .085,
    Role.frontDesk => .115,
    Role.teacher => .22,
    Role.admin => .5,
    Role.accountant => .64,
    Role.librarian => .715,
    Role.parent => .78,
    Role.driver => .87,
  };
}

/// The colours of the land that a crowd stands on.
@immutable
class Land {
  const Land({required this.colors, required this.dark});

  factory Land.of(List<Role> roles, Brightness brightness) => Land(
    colors: [for (final role in roles) Palette.of(role, brightness).hill],
    dark: brightness == Brightness.dark,
  );

  /// One for each person.
  final List<Color> colors;
  final bool dark;

  /// Nobody's colour yet: blue at night, and warmer once the sun is about to
  /// come up.
  static const _night = Color(0xFF333D6E);
  static const _dawn = Color(0xFF51487A);
  static const _nightInTheDark = Color(0xFF222948);
  static const _dawnInTheDark = Color(0xFF383158);

  /// A hill of [person], or of nobody yet with the [glow] of the morning from 0
  /// to 1. Hills nearer by are deeper, by so much [tone]. Before the sun is up
  /// it takes more of it to tell them apart.
  Color at(int? person, double tone, {double glow = 1}) {
    if (person != null) return _deeper(colors[person], tone);
    final rest = dark
        ? Color.lerp(_nightInTheDark, _dawnInTheDark, glow)!
        : Color.lerp(_night, _dawn, glow)!;
    return _deeper(rest, tone * 1.5);
  }

  static Color _deeper(Color color, double tone) =>
      Color.lerp(color, const Color(0xFF0B0D14), tone)!;

  /// Fills [hill], with the floods that are running over it. [shift] is for one
  /// that is painted in a scene of its own.
  void paint(
    Canvas canvas,
    Path hill,
    CrowdMotion motion, {
    required double tone,
    required double glow,
    required double reach,
    Offset shift = Offset.zero,
  }) {
    canvas.drawPath(hill, Paint()..color = at(motion.land, tone, glow: glow));
    if (motion.floods.isEmpty) return;
    canvas
      ..save()
      ..clipPath(hill);
    for (final flood in motion.floods) {
      final radius = reach * Curves.easeOutQuad.transform(flood.t);
      final color = at(flood.person, tone);
      canvas
        ..drawCircle(
          flood.from + shift,
          radius + 26 * (1 - flood.t),
          Paint()..color = Color.lerp(color, Colors.white, .26)!,
        )
        ..drawCircle(flood.from + shift, radius, Paint()..color = color);
    }
    canvas.restore();
  }

  @override
  bool operator ==(Object other) =>
      other is Land &&
      other.dark == dark &&
      other.colors.length == colors.length &&
      other.colors.indexed.every((c) => colors[c.$1] == c.$2);

  @override
  int get hashCode => Object.hash(dark, Object.hashAll(colors));
}

/// People looking out from behind hills with their names on the land. Tap one:
/// the sun comes up behind them, and the rest look round.
///
/// It paints no sky, so that something else can be between the two.
class Crowd extends StatelessWidget {
  const Crowd({
    super.key,
    required this.roles,
    required this.plan,
    required this.motion,
    required this.land,
    this.glow = kAlwaysCompleteAnimation,
    required this.sun,
    required this.onPick,
    this.picked,
    this.ready = true,
    this.once = false,
  });

  final List<Role> roles;
  final CrowdPlan plan;
  final CrowdMotion motion;
  final Land land;

  /// How far the morning has come before anybody is picked.
  final Animation<double> glow;

  /// The colour of the sun by now.
  final Color Function() sun;
  final void Function(BuildContext context, int person) onPick;
  final int? picked;

  /// Whether anybody can be tapped yet.
  final bool ready;

  /// Whether the one who is picked cannot be tapped again.
  final bool once;

  @override
  Widget build(BuildContext context) => MouseRegion(
    opaque: false,
    onExit: (_) => motion.watch(null),
    child: Listener(
      behavior: HitTestBehavior.translucent,
      onPointerDown: (e) => motion.watch(e.localPosition, down: true),
      onPointerMove: (e) => motion.watch(e.localPosition),
      onPointerHover: (e) => motion.watch(e.localPosition),
      onPointerUp: (_) => motion.watch(null),
      onPointerCancel: (_) => motion.watch(null),
      child: Stack(
        children: [
          Positioned.fill(
            child: IgnorePointer(
              child: RepaintBoundary(
                child: CustomPaint(
                  painter: _CrowdPainter(
                    roles: roles,
                    plan: plan,
                    motion: motion,
                    land: land,
                    glow: glow,
                    sun: sun,
                  ),
                ),
              ),
            ),
          ),
          Positioned.fill(
            // Nor does a keyboard get to anybody who is not there yet.
            child: ExcludeFocus(
              excluding: !ready,
              child: IgnorePointer(
                ignoring: !ready,
                child: Stack(
                  children: [
                    for (final (i, role) in roles.indexed)
                      Positioned.fromRect(
                        rect: plan.spots[i].cell,
                        child: FadeTransition(
                          opacity: Animation.fromValueListenable(
                            motion.people[i].shown,
                          ),
                          child: _name(role, i),
                        ),
                      ),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    ),
  );

  Widget _name(Role role, int i) {
    final spot = plan.spots[i];
    final beside = plan.fit.beside;
    return Builder(
      builder: (context) => Pressable(
        onTap: once && i == picked ? null : () => onPick(context, i),
        selected: i == picked,
        label: role.label,
        excludeChildSemantics: true,
        dip: 1,
        radius: beside ? Corners.tile : Corners.panel,
        ring: Colors.white,
        child: Padding(
          padding: EdgeInsets.only(
            top: spot.name.dy - spot.cell.top,
            left: beside ? spot.name.dx - spot.cell.left : 0,
          ),
          child: OverflowBox(
            alignment: beside ? Alignment.topLeft : Alignment.topCenter,
            minWidth: 0,
            minHeight: 0,
            maxWidth: double.infinity,
            maxHeight: double.infinity,
            child: _Name(
              role.label,
              style: plan.fit.nameStyle,
              badge: i == picked,
              color: land.colors[i],
            ),
          ),
        ),
      ),
    );
  }
}

/// A name on a hill. Whoever is picked wears theirs on a white badge, in the
/// [color] of the land.
class _Name extends StatelessWidget {
  const _Name(
    this.name, {
    required this.style,
    required this.badge,
    required this.color,
  });

  final String name;
  final TextStyle style;
  final bool badge;
  final Color color;

  @override
  Widget build(BuildContext context) => TweenAnimationBuilder(
    tween: Tween<double>(end: badge ? 1 : 0),
    duration: context.motion(badge ? Motion.base : Motion.quick),
    curve: badge ? Motion.pop : Motion.move,
    builder: (context, t, _) => Stack(
      clipBehavior: Clip.none,
      children: [
        if (t > 0)
          Positioned.fill(
            left: -6,
            right: -6,
            top: -3,
            bottom: -3,
            child: Transform.scale(
              scale: .5 + .5 * t,
              child: DecoratedBox(
                decoration: BoxDecoration(
                  color: Colors.white.withValues(alpha: math.min(1, t * 1.6)),
                  borderRadius: BorderRadius.circular(99),
                ),
              ),
            ),
          ),
        Text(
          name,
          maxLines: 1,
          textScaler: TextScaler.noScaling,
          style: style.copyWith(
            color: Color.lerp(Colors.white, color, t.clamp(0, 1)),
          ),
        ),
      ],
    ),
  );
}

class _CrowdPainter extends CustomPainter {
  _CrowdPainter({
    required this.roles,
    required this.plan,
    required this.motion,
    required this.land,
    required this.glow,
    required this.sun,
  }) : super(repaint: Listenable.merge([motion, motion.blinks, glow]));

  final List<Role> roles;
  final CrowdPlan plan;
  final CrowdMotion motion;
  final Land land;
  final Animation<double> glow;
  final Color Function() sun;

  @override
  void paint(Canvas canvas, Size size) {
    final reach = size.bottomRight(Offset.zero).distance;
    final picked = motion.picked;
    for (final (h, hill) in plan.hills.indexed) {
      for (final at in motion.sunsBehind(h)) {
        canvas.drawCircle(
          at,
          CrowdPlan.sunSize * plan.unit,
          Paint()..color = sun(),
        );
      }
      for (final i in plan.behind(h)) {
        if (i != picked) _person(canvas, i);
      }
      // Whoever is picked may stick out an elbow.
      if (picked != null && plan.spots[picked].hill == h) {
        _person(canvas, picked);
      }
      land.paint(
        canvas,
        // On past the edge, for when all of it goes up.
        hill.path(size.height + reach),
        motion,
        tone: plan.tone(h),
        glow: glow.value,
        reach: reach,
      );
    }
  }

  void _person(Canvas canvas, int i) {
    final mover = motion.people[i];
    if (mover.isHidden) return;
    final feet = plan.spots[i].feet;
    canvas
      ..save()
      ..translate(feet.dx, feet.dy - mover.lift.value * plan.unit)
      ..rotate(mover.lean.value * math.pi / 180)
      ..scale(plan.unit);
    drawFigure(canvas, roles[i], mover.pose);
    canvas.restore();
  }

  @override
  bool shouldRepaint(_CrowdPainter old) =>
      old.plan != plan || old.land != land || old.motion != motion;
}
