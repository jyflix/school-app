import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

/// How someone stands at one moment.
@immutable
class Pose {
  const Pose({
    this.look = Offset.zero,
    this.blink = 0,
    this.raise = 0,
    this.act = 1,
  });

  /// Where they look, from -1 to 1 each way. Zero is at whoever holds the phone.
  final Offset look;
  final double blink;

  /// How far their arm is up, or whatever they show when they are picked. On
  /// its way it swings a little past 1.
  final double raise;

  /// How far they are with the rest of what they do, from 0 to 1. At either end
  /// they stand still.
  final double act;

  bool get isUp => raise > .01;

  /// From a small smile to a wide one.
  double get joy => raise.clamp(0.0, 1.0);

  /// To and fro, less and less.
  double wave([int times = 3]) =>
      math.sin(act * math.pi * 2 * times) * (1 - act);

  /// How much is done of the part of [act] from [from] to [to].
  double part(double from, double to) =>
      ((act - from) / (to - from)).clamp(0.0, 1.0);

  /// Up and down once in that part.
  double hop(double from, double to) => math.sin(part(from, to) * math.pi);
}

/// The colours somebody wears, all from the colour of their role.
typedef Wear = ({Color cloth, Color deep, Color pale});

/// Draws the parts that everybody is made of: flat shapes without outlines, a
/// round head like a sun over shoulders like a hill.
///
/// All sizes are in hundredths of the room one person has. (0, 0) is where they
/// come out from behind the hill, and up is negative.
class FigurePen {
  FigurePen(this.canvas, this.pose, {this.portrait = false});

  final Canvas canvas;
  final Pose pose;

  /// Whether to draw only them, without what they hold and who is with them.
  final bool portrait;

  static const ink = Color(0xFF23202B);
  static const paper = Color(0xFFF8F5ED);
  static const coral = Color(0xFFE77A5B);
  static const wood = Color(0xFF6B4630);
  static const steel = Color(0xFFDFE5EE);
  static const iron = Color(0xFF2B2E3A);
  static const _blush = Color(0xFF3A1410);

  /// How far their arm is up. For a portrait it stays down.
  double get raise => portrait ? 0 : pose.raise;

  // A canvas copies a paint when it draws, so all shapes can share these two.
  static final _fill = Paint();
  static final _line = Paint()
    ..style = PaintingStyle.stroke
    ..strokeJoin = StrokeJoin.round;

  /// Draw with it at once: the next call changes it.
  Paint fill(Color color) => _fill..color = color;

  /// Draw with it at once: the next call changes it.
  Paint line(Color color, double width, {bool round = true}) => _line
    ..color = color
    ..strokeWidth = width
    ..strokeCap = round ? StrokeCap.round : StrokeCap.butt;

  /// Shapes that never change, by the sizes they are made from.
  static final _shapes = <Object, Path>{};
  static final _shades = <(Color, double), Color>{};

  static Color _shade(Color color, double by) =>
      _shades[(color, by)] ??= Color.lerp(color, _blush, by)!;

  void shape(Path path, Color color) => canvas.drawPath(path, fill(color));

  void circle(double x, double y, double r, Color color) =>
      canvas.drawCircle(Offset(x, y), r, fill(color));

  void box(
    double left,
    double top,
    double right,
    double bottom,
    Color color, [
    double corner = 0,
  ]) => canvas.drawRRect(
    RRect.fromLTRBR(left, top, right, bottom, Radius.circular(corner)),
    fill(color),
  );

  /// Shoulders [top] high and everything under them, down behind the hill.
  static Path shoulders({double half = 33, double top = -34}) =>
      _shapes[('shoulders', half, top)] ??= Path()
        ..moveTo(-half, 80)
        ..lineTo(-half, top + 22)
        ..cubicTo(-half, top + 8, -half + 10, top + 4, -half + 18, top + 1)
        ..quadraticBezierTo(0, top + 7.75 - half * .375, half - 18, top + 1)
        ..cubicTo(half - 10, top + 4, half, top + 8, half, top + 22)
        ..lineTo(half, 80)
        ..close();

  void body(Color color, {double half = 33, double top = -34}) =>
      shape(shoulders(half: half, top: top), color);

  void neck(Color skin, {double from = -48, double to = -29}) =>
      box(-6.5, from, 6.5, to, _shade(skin, .17), 6.5);

  /// A round neckline with a [band] along it that ends at the shoulders, which
  /// are those of [body].
  void neckline(
    Color band,
    Color skin, {
    double half = 33,
    double top = -34,
    double wide = 12,
    double thick = 3.4,
  }) {
    Path scoop(double inside) =>
        _shapes[('scoop', half, top, wide, inside)] ??= Path.combine(
          PathOperation.intersect,
          shoulders(half: half, top: top),
          Path()..addOval(
            Rect.fromCenter(
              center: Offset(0, top - 2),
              width: (wide - inside) * 2,
              height: (wide * .87 - inside) * 2,
            ),
          ),
        );
    shape(scoop(0), band);
    shape(scoop(thick), _shade(skin, .17));
  }

  /// The open front of a shirt, and a tie on it unless there is no [tie].
  void collar({Color shirt = paper, Color? tie, double depth = -5}) {
    shape(
      _shapes[('collar', depth)] ??= Path()
        ..moveTo(-11, -39)
        ..lineTo(0, depth)
        ..lineTo(11, -39)
        ..close(),
      shirt,
    );
    if (tie == null) return;
    shape(
      _shapes[('tie', depth)] ??= Path()
        ..moveTo(-3.6, -33)
        ..lineTo(3.6, -33)
        ..lineTo(4.6, -15)
        ..lineTo(0, depth - 3)
        ..lineTo(-4.6, -15)
        ..close(),
      tie,
    );
  }

  void lapels(Color color) => shape(_lapels, color);

  static final _lapels = Path()
    ..addPolygon(const [
      Offset(-10, -41),
      Offset(-19, -32),
      Offset(-13, -21),
      Offset(0, -3),
    ], true)
    ..addPolygon(const [
      Offset(10, -41),
      Offset(19, -32),
      Offset(13, -21),
      Offset(0, -3),
    ], true);

  void head(Color skin, {double y = -62, double r = 19, bool ears = true}) {
    if (ears) {
      final shade = _shade(skin, .13);
      circle(-r + .5, y + 2, r * .22, shade);
      circle(r - .5, y + 2, r * .22, shade);
    }
    canvas.drawOval(
      Rect.fromCenter(center: Offset(0, y), width: r * 2, height: r * 2.1),
      fill(skin),
    );
  }

  /// How far the face has turned. A cap or glasses go along with it.
  Offset turned([double r = 19]) =>
      Offset(pose.look.dx * .24 * r, pose.look.dy * .17 * r);

  /// A beard from ear to ear, or stubble in a [color] close to the skin. The
  /// mouth goes on top.
  void beard(Color color) {
    final x = turned().dx * .4;
    shape(x == 0 ? _beard : _beardAt(x), color);
  }

  static final _beard = _beardAt(0);

  static Path _beardAt(double x) => Path()
    ..moveTo(-19, -61)
    ..quadraticBezierTo(-17.5, -40.5, x, -40.5)
    ..quadraticBezierTo(17.5, -40.5, 19, -61)
    ..quadraticBezierTo(14 + x, -53, 8 + x, -55.5)
    ..quadraticBezierTo(x, -58, x - 8, -55.5)
    ..quadraticBezierTo(x - 14, -53, -19, -61)
    ..close();

  /// Eyes and a mouth. They slide over the head, which looks like it turning.
  void face(
    Color skin, {
    double y = -62,
    double r = 19,
    Color? lips,
    Color? inside,
    Color? teeth,
    double blushing = .1,
  }) {
    final at = Offset(0, y) + turned(r);
    final joy = pose.joy;
    canvas
      ..save()
      ..translate(at.dx, at.dy)
      ..scale(r / 19);
    if (blushing > 0) {
      // The cheek on the far side is seen less.
      final aside = 3.2 * pose.look.dx;
      final red = const Color(0xFFD9533B).withValues(alpha: blushing);
      canvas
        ..drawOval(
          Rect.fromLTRB(-13.6 - math.min(0, aside), 4.8, -7.2, 9.2),
          fill(red),
        )
        ..drawOval(
          Rect.fromLTRB(7.2, 4.8, 13.6 - math.max(0, aside), 9.2),
          fill(red),
        );
    }
    final open = math.max(1.2, 5.3 * (1 - pose.blink)) / 2;
    canvas
      ..drawOval(Rect.fromLTRB(-8.95, 1.2 - open, -4.65, 1.2 + open), fill(ink))
      ..drawOval(Rect.fromLTRB(4.65, 1.2 - open, 8.95, 1.2 + open), fill(ink));
    final color = lips ?? _shade(skin, .66);
    final mouth = switch (joy) {
      0 => _smile,
      1 => _laugh,
      _ => _mouth(joy),
    };
    if (joy > .05) shape(mouth, inside ?? color);
    canvas.drawPath(mouth, line(color, 1.9));
    if (teeth != null && joy > .05) {
      shape(joy == 1 ? _bright : _teeth(joy), teeth);
    }
    canvas.restore();
  }

  static final _smile = _mouth(0);
  static final _laugh = _mouth(1);

  static Path _mouth(double joy) {
    final half = 4.8 + 1.4 * joy;
    final path = Path()
      ..moveTo(-half, 8.6)
      ..quadraticBezierTo(0, 13 + 7 * joy, half, 8.6);
    if (joy <= .05) return path;
    return path
      ..quadraticBezierTo(0, 13 - 3.4 * joy, -half, 8.6)
      ..close();
  }

  static final _bright = _teeth(1);

  /// The upper teeth. They follow the upper edge of the mouth, and show more
  /// the further it is open.
  static Path _teeth(double joy) {
    final half = 4.2 + joy;
    return Path()
      ..moveTo(-half, 8.9)
      ..quadraticBezierTo(0, 13.2 - 3.4 * joy, half, 8.9)
      ..quadraticBezierTo(0, 13.2 + 1.2 * joy, -half, 8.9)
      ..close();
  }

  /// Round curls, each at (x, y) with a radius, and the same on the other side.
  static Path curls(List<(double, double, double)> right) {
    final path = Path();
    for (final (x, y, r) in right) {
      for (final side in x == 0 ? const [1] : const [-1, 1]) {
        path.addOval(Rect.fromCircle(center: Offset(x * side, y), radius: r));
      }
    }
    return path;
  }

  /// Hair over the top of the head, down to a [fringe] that runs from left to
  /// right. It is [thick] at the crown.
  void hairline(
    Color color, {
    double y = -62,
    double r = 19,
    required List<Offset> fringe,
    double thick = 2.4,
  }) => shape(
    _shapes[('hairline', y, r, fringe, thick)] ??= _hairline(
      y,
      r,
      fringe,
      thick,
    ),
    color,
  );

  static Path _hairline(double y, double r, List<Offset> fringe, double thick) {
    final top = Rect.fromCenter(
      center: Offset(0, y),
      width: r * 2 + 1.4,
      height: (r * 1.05 + thick) * 2,
    );
    // Where the outline of the head is as high as an end of the fringe.
    double turn(Offset end) =>
        math.asin(((end.dy - y) / (top.height / 2)).clamp(-1.0, 1.0));
    final from = math.pi - turn(fringe.first);
    final to = math.pi * 2 + turn(fringe.last);
    final path = Path()..addArc(top, from, to - from);
    // A soft curve through every point of the fringe, back to the left.
    var last = fringe.last;
    for (final next in fringe.reversed.skip(1)) {
      final mid = Offset.lerp(last, next, .5)!;
      path.quadraticBezierTo(last.dx, last.dy, mid.dx, mid.dy);
      last = next;
    }
    return path..close();
  }

  /// An arm from [shoulder] to [hand], bent if there is an [elbow]. Between the
  /// hand and the sleeve is a bit of [wrist], and maybe the [cuff] of a shirt.
  /// A forearm [folded] in front of a body in the same colour is darker than it.
  /// The hand is round, and shows its palm the further it is [open].
  void arm(
    Offset shoulder,
    Offset hand, {
    Offset? elbow,
    required Color sleeve,
    required Color skin,
    Color? cuff,
    double wrist = 3,
    double folded = 0,
    double open = 0,
    double width = 12,
  }) {
    final bend = elbow ?? Offset.lerp(shoulder, hand, .5)!;
    final way = hand - bend;
    final long = way.distance;
    Offset before(double gap) => bend + way * math.max(0, 1 - gap / long);
    canvas
      ..drawLine(shoulder, bend, line(sleeve, width))
      ..drawLine(bend, hand, line(skin, width * .74));
    if (cuff != null) {
      canvas.drawLine(
        bend,
        before(width * .5 + wrist * .4),
        line(cuff, width * .9, round: false),
      );
    }
    final fore = folded > 0
        ? Color.lerp(sleeve, _shade(sleeve, .13), math.min(1, folded))!
        : sleeve;
    canvas
      ..drawLine(
        bend,
        before(width * .5 + wrist * (width / 12) + (cuff == null ? 0 : .6)),
        line(fore, width, round: false),
      )
      ..drawCircle(bend, width / 2, fill(fore))
      ..drawCircle(hand, width * (.54 - .07 * open), fill(skin));
    if (open == 0) return;
    // As long as it is shut, the fingers are inside the round hand.
    final size = width / 12 * (.5 + .5 * open);
    canvas
      ..save()
      ..translate(hand.dx, hand.dy)
      ..rotate(math.atan2(way.dx, -way.dy))
      // The thumb is on the side of the head.
      ..scale(shoulder.dx < 0 ? size : -size, size);
    for (final tip in const [
      Offset(-5.3, -6.9),
      Offset(-1.9, -8.7),
      Offset(1.8, -8.9),
      Offset(5.3, -7.4),
    ]) {
      canvas.drawLine(Offset(tip.dx * .72, 0), tip, line(skin, 3.4));
    }
    canvas
      ..drawLine(const Offset(1.6, 1.8), const Offset(8, -2.1), line(skin, 3.7))
      ..restore();
  }

  /// How far an empty hand has opened on its way up.
  double get open => ((raise - .35) / .5).clamp(0.0, 1.0);

  /// An arm that is up when it leans [out] by so many degrees and is [long]. It
  /// gets there bent and close to the body, so that nobody is hit in the face.
  /// Returns where the hand is.
  Offset raiseArm(
    Offset shoulder, {
    required double out,
    required double long,
    required Color sleeve,
    required Color skin,
    double width = 12,
  }) {
    final side = shoulder.dx < 0 ? -1 : 1;
    final angle = out * math.pi / 180;
    final up = Offset(math.sin(angle) * side, -math.cos(angle)) * long;
    final low = Offset(side * .5, 2.2) * width;
    // A swing too far would make it longer than it is.
    final t = math.min(1.0, raise);
    final hand = shoulder + Offset.lerp(low, up, t)!;
    // Bent a little towards the head, or there would be a gap at the chin.
    final bend = up * .5 - Offset(side * width * .2, 0);
    arm(
      shoulder,
      hand,
      elbow: shoulder + Offset.lerp(low * .7, bend, t)!,
      sleeve: sleeve,
      skin: skin,
      open: open,
      width: width,
    );
    return hand;
  }

  /// Where something is by now that goes from [down] to [up] with the arm. It
  /// swings out towards [by] on the way, and a swing too far goes on upwards.
  Offset swing(Offset down, Offset by, Offset up, [double? raised]) {
    final t = raised ?? raise;
    return down * ((1 - t) * (1 - t)) + by * (2 * t * (1 - t)) + up * (t * t);
  }
}
