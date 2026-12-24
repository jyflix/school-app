import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../../core/core.dart';
import 'paper_look.dart';

/// A small pile of paper, as high as there are sheets in it, up to six.
class PaperPile extends StatelessWidget {
  const PaperPile(
    this.count, {
    super.key,
    this.size = 44,
    this.turned = false,
  });

  final int count;
  final double size;

  /// Face down, the way finished work is put aside.
  final bool turned;

  @override
  Widget build(BuildContext context) => CustomPaint(
    size: Size.square(size),
    painter: _PilePainter(
      count: count,
      turned: turned,
      look: PaperLook.of(context),
      place: context.colors.inkFaint.withValues(alpha: .5),
    ),
  );
}

/// How one sheet lies in a pile. No two line up, and none of them move when
/// another is put on top.
({double angle, Offset shift}) lieOf(int index) {
  final turn = ((index * 7 + 3) % 11) / 11 - .5;
  final slip = ((index * 5 + 1) % 7) / 7 - .5;
  return (angle: turn * .2, shift: Offset(slip * .1, turn * .05));
}

/// Paper is a little taller than it is wide.
const _shape = 1.28;
const _most = 6;

/// Where the top sheet lies in a pile of [count] that fills [box].
({Rect rect, double angle}) topOfPile(Rect box, int count) =>
    _sheetIn(box, count, math.min(count, _most) - 1);

({Rect rect, double angle}) _sheetIn(Rect box, int count, int level) {
  final sheets = math.min(count, _most);
  final h = box.height * .8, w = h / _shape;
  final lie = lieOf(count - sheets + level);
  // Each sheet sits a hair higher than the one under it.
  final rise = (level - (sheets - 1) / 2) * box.height * .03;
  return (
    rect: Rect.fromCenter(
      center: box.center + Offset(lie.shift.dx * w, lie.shift.dy * h - rise),
      width: w,
      height: h,
    ),
    angle: lie.angle,
  );
}

class _PilePainter extends CustomPainter {
  const _PilePainter({
    required this.count,
    required this.turned,
    required this.look,
    required this.place,
  });

  final int count;
  final bool turned;
  final PaperLook look;

  /// Marks the spot before there is a pile.
  final Color place;

  @override
  void paint(Canvas canvas, Size size) {
    final box = Offset.zero & size;
    final edge = Paint()
      ..color = look.edge
      ..style = PaintingStyle.stroke
      ..strokeWidth = math.max(1, size.height * .02);
    final sheets = math.min(count, _most);
    if (sheets == 0) {
      final h = size.height * .8;
      canvas.drawRRect(
        RRect.fromRectAndRadius(
          Rect.fromCenter(center: box.center, width: h / _shape, height: h),
          const Radius.circular(3),
        ),
        edge..color = place,
      );
      return;
    }
    for (var i = 0; i < sheets; i++) {
      final (:rect, :angle) = _sheetIn(box, count, i);
      final sheet = Rect.fromCenter(
        center: Offset.zero,
        width: rect.width,
        height: rect.height,
      );
      canvas
        ..save()
        ..translate(rect.center.dx, rect.center.dy)
        ..rotate(angle)
        ..drawRect(sheet, Paint()..color = turned ? look.back : look.face);
      if (!turned && i == sheets - 1) _writing(canvas, sheet);
      canvas
        ..drawRect(sheet, edge)
        ..restore();
    }
  }

  /// Enough lines to tell which side is up.
  void _writing(Canvas canvas, Rect sheet) {
    final line = Paint()
      ..color = look.faint.withValues(alpha: .6)
      ..strokeWidth = math.max(1, sheet.height * .036)
      ..strokeCap = StrokeCap.round;
    for (final (n, reach) in const [.62, .66, .46].indexed) {
      final y = sheet.top + sheet.height * (.26 + n * .2);
      canvas.drawLine(
        Offset(sheet.left + sheet.width * .18, y),
        Offset(sheet.left + sheet.width * (.18 + reach), y),
        line,
      );
    }
  }

  @override
  bool shouldRepaint(_PilePainter old) =>
      old.count != count || old.look != look || old.turned != turned;
}

/// A pile that gives a little when a sheet lands on it.
class LandingPile extends StatelessWidget {
  const LandingPile(this.count, {super.key, required this.size});

  final int count;
  final double size;

  @override
  Widget build(BuildContext context) => TweenAnimationBuilder<double>(
    key: ValueKey(count),
    tween: Tween(begin: count == 0 ? 1 : 1.09, end: 1),
    duration: context.motion(Motion.slow),
    curve: Motion.enter,
    builder: (context, scale, child) =>
        Transform.scale(scale: scale, child: child),
    child: PaperPile(count, size: size, turned: true),
  );
}
