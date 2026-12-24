import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

/// Simple flat shapes to draw food with, and the crockery it comes in. Works in
/// a space 100 wide and 80 high, with the table at 78.
class DishPen {
  DishPen(this.canvas);

  final Canvas canvas;

  static const steam = Color(0xFFA9BACD);
  static const _china = Color(0xFFC9D6E4);
  static const _glass = Color(0xFFB9D7EA);

  final _fill = Paint();
  final _line = Paint()
    ..style = PaintingStyle.stroke
    ..strokeCap = StrokeCap.round
    ..strokeJoin = StrokeJoin.round;

  void shape(Path path, Color color) =>
      canvas.drawPath(path, _fill..color = color);

  void stroke(Path path, Color color, double width) => canvas.drawPath(
    path,
    _line
      ..color = color
      ..strokeWidth = width,
  );

  /// Draws something around [x], [y] with the paper turned under the pen.
  void turned(double x, double y, double turn, VoidCallback draw) {
    canvas
      ..save()
      ..translate(x, y)
      ..rotate(turn);
    draw();
    canvas.restore();
  }

  void oval(
    double x,
    double y,
    double w,
    double h,
    Color color, {
    double turn = 0,
  }) => turned(
    x,
    y,
    turn,
    () => canvas.drawOval(
      Rect.fromCenter(center: Offset.zero, width: w, height: h),
      _fill..color = color,
    ),
  );

  void box(
    double x,
    double y,
    double w,
    double h,
    Color color, {
    required double r,
    double turn = 0,
  }) => turned(
    x,
    y,
    turn,
    () => canvas.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromCenter(center: Offset.zero, width: w, height: h),
        Radius.circular(r),
      ),
      _fill..color = color,
    ),
  );

  void stick(
    double x1,
    double y1,
    double x2,
    double y2,
    Color color, {
    double width = 3,
  }) => stroke(
    Path()
      ..moveTo(x1, y1)
      ..lineTo(x2, y2),
    color,
    width,
  );

  /// Half an oval standing on [base].
  void dome(double x, double base, double w, double h, Color color) => shape(
    Path()
      ..moveTo(x - w, base)
      ..arcToPoint(Offset(x + w, base), radius: Radius.elliptical(w, h))
      ..close(),
    color,
  );

  /// Food piled up in a [bowl], as high as [top].
  void mound(Color color, {required double top}) =>
      dome(50, 46, 35, 46 - top, color);

  /// Pasta or noodles lying over a mound.
  void strands(Color color) {
    Path arch(double x, double y, double w, double h) => Path()
      ..addArc(
        Rect.fromCenter(center: Offset(x, y), width: w, height: h),
        math.pi,
        math.pi,
      );
    for (final (x, w) in const [(30.0, 13.0), (52.0, 17.0), (71.0, 12.0)]) {
      stroke(arch(x, 45, w * 1.5, 22), color, 2.2);
      stroke(arch(x + 6, 46, w, 12), color, 2.2);
    }
  }

  void bowl(Color color) {
    shape(
      Path()
        ..moveTo(12, 44)
        ..lineTo(88, 44)
        ..cubicTo(87, 62, 74, 74, 62, 76)
        ..lineTo(38, 76)
        ..cubicTo(26, 74, 13, 62, 12, 44),
      color,
    );
    // The side turned away from the light.
    shape(
      Path()
        ..moveTo(74, 44)
        ..lineTo(88, 44)
        ..cubicTo(87, 62, 74, 74, 62, 76)
        ..lineTo(54, 76)
        ..cubicTo(68, 70, 75, 58, 74, 44),
      _darker(color, .16),
    );
    box(50, 44, 82, 6, _lighter(color, .28), r: 3);
    box(50, 76, 28, 4, _darker(color, .22), r: 2);
  }

  void plate() {
    shape(
      Path()
        ..moveTo(6, 65)
        ..lineTo(94, 65)
        ..quadraticBezierTo(84, 76, 70, 76)
        ..lineTo(30, 76)
        ..quadraticBezierTo(16, 76, 6, 65),
      _china,
    );
    box(50, 65.5, 92, 5, _lighter(_china, .45), r: 2.5);
    box(50, 76, 36, 4, steam, r: 2);
  }

  /// A glass with [drink] in it, up to [level].
  void tumbler(Color drink, {required double level}) {
    Path glass(double top, double inset) {
      double left(double y) => 27 + (y - 16) * .1 + inset;
      return Path()
        ..moveTo(left(top), top)
        ..lineTo(100 - left(top), top)
        ..lineTo(100 - left(78), 78 - inset)
        ..lineTo(left(78), 78 - inset)
        ..close();
    }

    shape(glass(16, 0), _glass.withValues(alpha: .55));
    shape(glass(level, 3), drink);
    stick(34, 24, 37, 68, Colors.white.withValues(alpha: .6));
  }

  /// A paper cup.
  void cup(Color color) {
    shape(
      Path()
        ..moveTo(26, 38)
        ..lineTo(74, 38)
        ..lineTo(66, 78)
        ..lineTo(34, 78)
        ..close(),
      color,
    );
    box(50, 39, 54, 7, _lighter(color, .35), r: 3.5);
    for (final side in const [-10, 0, 10]) {
      stick(
        50 + side * 1.15,
        47,
        50 + side * .9,
        73,
        _darker(color, .14),
        width: 2,
      );
    }
  }

  static Color _darker(Color color, double by) =>
      Color.lerp(color, Colors.black, by)!;

  static Color _lighter(Color color, double by) =>
      Color.lerp(color, Colors.white, by)!;
}
