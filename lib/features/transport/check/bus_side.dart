import 'dart:math' as math;

import 'package:flutter/foundation.dart' show listEquals;
import 'package:material_ui/material_ui.dart';

import '../../../core/core.dart';
import '../map/bus_above.dart';
import 'check_items.dart';

/// The bus from the side. It starts as a pale sketch, and each part is painted
/// in once it has been checked: null is not looked at yet, true is fine, false is
/// a problem.
class BusSide extends StatefulWidget {
  const BusSide({super.key, required this.marks, this.away = 0});

  final Map<String, bool?> marks;

  /// Rolls the bus out of the picture, 0 to 1.
  final double away;

  /// The drawing is laid out on this and scaled to fit.
  static const size = Size(350, 200);

  @override
  State<BusSide> createState() => _BusSideState();
}

class _BusSideState extends State<BusSide> with SingleTickerProviderStateMixin {
  late final _paintIn = AnimationController(
    vsync: this,
    duration: Motion.scene,
    value: 1,
  );
  late var _from = _levels;

  /// How far painted in each part is, in walking order.
  List<double> get _levels => [
    for (final item in CheckItem.walk) widget.marks[item.name] == null ? 0 : 1,
  ];

  List<double> _now(List<double> to) {
    final t = Motion.enter.transform(_paintIn.value);
    return [
      for (final (i, target) in to.indexed) _from[i] + (target - _from[i]) * t,
    ];
  }

  @override
  void didUpdateWidget(BusSide old) {
    super.didUpdateWidget(old);
    final before = [
      for (final item in CheckItem.walk)
        old.marks[item.name] == null ? 0.0 : 1.0,
    ];
    final after = _levels;
    if ([for (var i = 0; i < after.length; i++) after[i] == before[i]]
        .contains(false)) {
      _from = _now(before);
      context.calm ? _paintIn.value = 1 : _paintIn.forward(from: 0);
    }
  }

  @override
  void dispose() {
    _paintIn.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AnimatedBuilder(
    animation: _paintIn,
    builder: (context, _) => CustomPaint(
      painter: _BusSidePainter(
        _now(_levels),
        [for (final item in CheckItem.walk) widget.marks[item.name] == false],
        widget.away,
        context.colors,
      ),
    ),
  );
}

class _BusSidePainter extends CustomPainter {
  const _BusSidePainter(this.levels, this.broken, this.away, this.p);

  final List<double> levels;
  final List<bool> broken;
  final double away;
  final Palette p;

  double _level(String name) =>
      levels[CheckItem.walk.indexWhere((i) => i.name == name)];

  /// A part's colour: pale until it is checked, its own once it is, red when
  /// something is wrong.
  Color _part(String name, Color own, {Color? pale}) {
    final bad = broken[CheckItem.walk.indexWhere((i) => i.name == name)];
    return Color.lerp(pale ?? _pale, bad ? p.bad : own, _level(name))!;
  }

  Color get _pale => Color.lerp(p.surface, p.ink, p.isDark ? .16 : .1)!;

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint();
    void box(double l, double t, double r, double b, double radius, Color c) =>
        canvas.drawRRect(
          RRect.fromLTRBR(l, t, r, b, Radius.circular(radius)),
          paint..color = c,
        );
    canvas
      ..save()
      ..scale(size.width / BusSide.size.width);
    // The road under it.
    box(0, 185, 350, 189, 2, _pale);
    canvas.translate(away * 420, 0);

    final done = levels.fold(0.0, (a, b) => a + b) / levels.length;
    final body = Color.lerp(
      p.raised,
      const Color(0xFFFBFCFE),
      p.isDark ? done : 1,
    )!;
    final edge = Color.lerp(
      _pale,
      p.isDark ? const Color(0xFFC6CBD6) : p.ink,
      .25 + done * .6,
    )!;
    final lights = _level('Lights and indicators');
    final glass = _part(
      'Mirrors and windows',
      p.isDark ? const Color(0xFF7FB2F0) : const Color(0xFFB7D6F7),
    );

    // The beam, once the lights are known to work.
    if (lights > 0 && !broken[0]) {
      canvas.drawPath(
        Path()
          ..moveTo(337, 126)
          ..lineTo(337 + 60 * lights, 110)
          ..lineTo(337 + 60 * lights, 160)
          ..lineTo(337, 140)
          ..close(),
        paint..color = busLamp.withValues(alpha: (p.isDark ? .3 : .8) * lights),
      );
    }
    // Shell.
    final shell = RRect.fromLTRBAndCorners(
      12,
      36,
      338,
      164,
      topLeft: const Radius.circular(20),
      topRight: const Radius.circular(30),
      bottomLeft: const Radius.circular(10),
      bottomRight: const Radius.circular(14),
    );
    canvas
      ..drawRRect(shell.inflate(2.4), paint..color = edge)
      ..drawRRect(shell, paint..color = body);
    box(60, 29, 130, 37, 4, edge);
    // The school's stripe grows along the side with every item.
    box(12, 101, 12 + 326, 108, 0, _pale);
    box(12, 101, 12 + 326 * done, 108, 0, p.accent);

    // Windows, with seats and belts behind three of them.
    const windows = [
      (56.0, 98.0),
      (106.0, 148.0),
      (156.0, 198.0),
      (206.0, 274.0),
    ];
    for (final (i, (l, r)) in windows.indexed) {
      box(l, 50, r, 92, 8, glass);
      if (i < 3) _seat(canvas, (l + r) / 2);
    }
    // Emergency exit at the back, passenger door at the front.
    final door = _part('Doors and emergency exit', p.accent);
    box(20, 50, 46, 156, 6, door);
    box(24, 55, 42, 92, 4, glass);
    box(287, 50, 321, 158, 7, door);
    box(291, 55, 302.5, 118, 4, glass);
    box(305.5, 55, 317, 118, 4, glass);
    // Windscreen and mirror.
    box(327, 50, 336, 104, 5, glass);
    box(336, 56, 341, 60, 2, _part('Mirrors and windows', busRubber));
    box(339, 52, 347, 78, 4, _part('Mirrors and windows', busRubber));
    // Lamps, front and back.
    box(329, 124, 339, 142, 4, _part('Lights and indicators', busLamp));
    box(11, 124, 18, 142, 3, _part('Lights and indicators', busTailLamp));
    box(
      322,
      147,
      338,
      153,
      3,
      _part('Lights and indicators', const Color(0xFFF08A24)),
    );
    _kit(canvas);
    _extinguisher(canvas);
    _wheel(canvas, 78, _part('Tyres and wheels', busRubber), null);
    // Red on this one would look like the brakes had failed.
    _wheel(
      canvas,
      258,
      Color.lerp(_pale, busRubber, _level('Tyres and wheels'))!,
      _part('Brakes', p.accent),
    );
    canvas.restore();
  }

  void _seat(Canvas canvas, double x) {
    const name = 'Seat belts';
    final seat = Paint()
      ..color = _part(name, p.isDark ? const Color(0xFF3A4660) : p.inkSoft);
    canvas
      ..drawRRect(
        RRect.fromLTRBR(x - 13, 62, x + 5, 92, const Radius.circular(5)),
        seat,
      )
      ..drawRRect(
        RRect.fromLTRBR(x - 13, 82, x + 13, 92, const Radius.circular(3)),
        seat,
      );
    final belt = _level(name);
    if (belt == 0) return;
    canvas.drawLine(
      Offset(x - 9, 65),
      Offset(x - 9 + 18 * belt, 65 + 22 * belt),
      Paint()
        ..strokeWidth = 3.4
        ..strokeCap = StrokeCap.round
        ..color = broken[CheckItem.walk.indexWhere((i) => i.name == name)]
            ? p.bad
            : p.accent,
    );
  }

  void _kit(Canvas canvas) {
    final paint = Paint()
      ..color = _part('First-aid kit', const Color(0xFF1E9E54));
    canvas.drawRRect(
      RRect.fromLTRBR(224, 113, 252, 134, const Radius.circular(4)),
      paint,
    );
    paint.color = const Color(0xFFFFFFFF);
    canvas
      ..drawRect(const Rect.fromLTRB(236, 116, 240, 131), paint)
      ..drawRect(const Rect.fromLTRB(230.5, 121.5, 245.5, 125.5), paint);
  }

  void _extinguisher(Canvas canvas) {
    final paint = Paint()
      ..color = _part('Fire extinguisher', const Color(0xFFD63A2F));
    canvas
      ..drawRRect(
        RRect.fromLTRBR(157, 118, 170, 148, const Radius.circular(5)),
        paint,
      )
      ..drawRRect(
        RRect.fromLTRBR(160, 112, 167, 119, const Radius.circular(2)),
        paint
          ..color = _part(
            'Fire extinguisher',
            p.isDark ? p.inkSoft : busRubber,
          ),
      )
      ..drawLine(
        const Offset(166, 114),
        const Offset(174, 125),
        paint
          ..strokeWidth = 2.6
          ..strokeCap = StrokeCap.round,
      );
  }

  void _wheel(Canvas canvas, double x, Color tyre, Color? disc) {
    final c = Offset(x, 162);
    final paint = Paint();
    canvas
      ..drawCircle(c, 30, paint..color = p.surface)
      ..drawCircle(c, 25, paint..color = tyre)
      ..drawCircle(c, 14.5, paint..color = disc ?? const Color(0xFFD5DAE3))
      ..drawCircle(c, 6, paint..color = p.surface);
    // Bolts turn as it drives away.
    for (var i = 0; i < 5; i++) {
      canvas.drawCircle(
        c + Offset.fromDirection(i * math.pi * .4 + away * 420 / 25, 10.2),
        1.7,
        paint..color = tyre,
      );
    }
  }

  @override
  bool shouldRepaint(_BusSidePainter old) =>
      old.away != away ||
      old.p != p ||
      !listEquals(old.levels, levels) ||
      !listEquals(old.broken, broken);
}
