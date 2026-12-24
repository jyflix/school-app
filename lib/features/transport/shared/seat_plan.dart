import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../../../core/core.dart';
import '../map/bus_above.dart';

/// A bus with its roof off, seen from above, filled from the front with as many
/// people as are in it.
class SeatPlan extends StatelessWidget {
  const SeatPlan({
    super.key,
    required this.seats,
    required this.taken,
    this.color,
    this.walk = kAlwaysDismissedAnimation,
  });

  final int seats;
  final int taken;

  /// Of a taken seat. The sun's by default, since somebody is in it now.
  final Color? color;

  /// Lights the seats up one row after another, as somebody walks down the
  /// aisle.
  final Animation<double> walk;

  @override
  Widget build(BuildContext context) => ConstrainedBox(
    constraints: const BoxConstraints(maxWidth: 420),
    child: SizedBox(
      height: 92,
      width: double.infinity,
      child: TweenAnimationBuilder(
        tween: Tween(end: taken.toDouble()),
        duration: context.motion(Motion.scene),
        curve: Motion.move,
        builder: (context, sat, _) => CustomPaint(
          painter: _SeatsPainter(
            walk: walk,
            palette: context.colors,
            seats: seats,
            taken: sat,
            color: color ?? context.colors.sun,
          ),
        ),
      ),
    ),
  );
}

class _SeatsPainter extends CustomPainter {
  _SeatsPainter({
    required this.walk,
    required this.palette,
    required this.seats,
    required this.taken,
    required this.color,
  }) : super(repaint: walk);

  final Animation<double> walk;
  final Palette palette;
  final int seats;

  final double taken;
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final p = palette;
    final paint = Paint();
    final body = RRect.fromRectAndRadius(
      Offset.zero & size,
      const Radius.circular(20),
    );
    final wall = p.isDark ? p.inkFaint : p.inkSoft;
    // Wheels and mirrors poke out past the walls.
    for (final x in [size.width * .18, size.width * .74]) {
      for (final y in [-1.0, size.height + 1]) {
        canvas.drawRRect(
          RRect.fromRectAndRadius(
            Rect.fromCenter(center: Offset(x, y), width: 38, height: 9),
            const Radius.circular(3),
          ),
          paint..color = busRubber,
        );
      }
    }
    canvas
      ..drawRRect(body, paint..color = wall)
      ..drawRRect(body.deflate(3), paint..color = p.canvas);
    // The windscreen and the driver's seat, at the right-hand end.
    canvas.drawRRect(
      RRect.fromLTRBR(
        size.width - 13,
        13,
        size.width - 7,
        size.height - 13,
        const Radius.circular(3),
      ),
      paint..color = busGlass.withValues(alpha: p.isDark ? .9 : .75),
    );
    _seat(
      canvas,
      Rect.fromCenter(
        center: Offset(size.width - 34, size.height * .28),
        width: 17,
        height: 17,
      ),
      p.inkFaint,
    );

    final rows = (seats / 4).ceil();
    const left = 14.0;
    final right = size.width - 58;
    final pitch = (right - left) / rows;
    final side = math.min(pitch - 5, (size.height - 6 - 18) / 4 - 3);
    final lit = walk.value * (rows + 1);
    final aisle = size.height / 2;
    // The torch going down the aisle.
    if (walk.value > 0 && walk.value < 1) {
      final x = right - walk.value * (right - left);
      canvas.drawCircle(
        Offset(x, aisle),
        24,
        paint..color = p.accent.withValues(alpha: .18),
      );
      canvas.drawCircle(Offset(x, aisle), 5.5, paint..color = p.accent);
    }
    var n = 0;
    for (var row = 0; row < rows; row++) {
      final x = right - pitch * (row + .5);
      for (final (i, y) in [
        aisle - 7 - side * 1.5 - 3,
        aisle - 7 - side * .5,
        aisle + 7 + side * .5,
        aisle + 7 + side * 1.5 + 3,
      ].indexed) {
        if (row * 4 + i >= seats) continue;
        final on = (lit - row).clamp(0.0, 1.0);
        final box = Rect.fromCenter(
          center: Offset(x, y),
          width: side,
          height: side,
        ).inflate(math.sin(on * math.pi) * 2);
        final sat = (taken - n++).clamp(0.0, 1.0);
        final empty = Color.lerp(p.tint(p.ink, .14), p.accent, on)!;
        _seat(canvas, box, Color.lerp(empty, color, sat)!);
      }
    }
  }

  /// A seat seen from above, its back towards the back of the bus.
  void _seat(Canvas canvas, Rect box, Color color) {
    final paint = Paint()..color = color;
    canvas
      ..drawRRect(
        RRect.fromRectAndRadius(box, Radius.circular(box.width * .28)),
        paint,
      )
      ..drawRRect(
        RRect.fromLTRBR(
          box.left,
          box.top,
          box.left + box.width * .3,
          box.bottom,
          Radius.circular(box.width * .15),
        ),
        paint..color = Color.lerp(color, palette.ink, .22)!,
      );
  }

  @override
  bool shouldRepaint(_SeatsPainter old) =>
      old.taken != taken ||
      old.seats != seats ||
      old.color != color ||
      old.palette != palette;
}
