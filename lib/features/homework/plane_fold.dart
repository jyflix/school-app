import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:material_ui/material_ui.dart';

import 'paper_look.dart';

/// How far along each fold is, from 0 (flat) to 1 (done).
@immutable
class PlaneFold {
  const PlaneFold({
    this.tuck = 0,
    this.corners = 0,
    this.edges = 0,
    this.half = 0,
    this.wings = 0,
    this.lean = 0,
  });

  /// A finished plane.
  static const done = PlaneFold(
    tuck: 1,
    corners: 1,
    edges: 1,
    half: 1,
    wings: 1,
  );

  /// The foot of a long page goes up behind it.
  final double tuck;

  /// Both top corners come in to the middle.
  final double corners;

  /// The slanted edges come in to the middle again.
  final double edges;

  /// The two halves close like a book.
  final double half;

  /// The wings open out from the body.
  final double wings;

  /// Seen a little from one side, -1 to 1, as it banks.
  final double lean;
}

/// Folds a sheet of paper into a dart.
///
/// Every crease is a straight line. Paper turning about a crease, seen from
/// straight above, is squashed towards it, so each piece is one flat polygon
/// that still shares its edges with its neighbours. Whatever is on the page is
/// squashed the same way, which is why the writing folds away with the paper.
class PlaneFolder {
  PlaneFolder({
    required this.size,
    required this.look,
    this.page,
    this.pageHeight,
  });

  /// The sheet once a long foot is tucked away: at most [tallest] widths high.
  final Size size;
  final PaperLook look;

  /// A picture of the page. Plain paper without one.
  final ui.Image? page;

  /// How high the whole page is before the foot is tucked.
  final double? pageHeight;

  static const tallest = 1.32;
  static const _tan = .41421356; // tan 22.5 degrees

  double get _w => size.width;
  double get _h => size.height;
  double get _c => size.width / 2;

  /// Where the second crease meets the side of the sheet.
  double get _side => _c / _tan;

  /// How deep the body is at the tail.
  double get _keel => _c * .3;

  late final Paint _ink = Paint()..filterQuality = FilterQuality.medium;

  void paint(Canvas canvas, PlaneFold fold) {
    if (fold.half <= 0 && fold.wings <= 0) {
      _flat(canvas, fold);
    } else {
      _body(canvas, fold);
    }
  }

  // Flat on the table ---------------------------------------------------------

  void _flat(Canvas canvas, PlaneFold fold) {
    _foot(canvas, fold.tuck);
    final top = fold.edges > 0
        ? _side
        : fold.corners > 0
        ? _c
        : 0.0;
    _face(canvas, [
      if (top == 0) Offset.zero else Offset(0, top),
      Offset(_c, 0),
      if (top == 0) Offset(_w, 0) else Offset(_w, top),
      Offset(_w, _h),
      Offset(0, _h),
    ]);
    // A long page has no cut edge here, only a crease.
    if (fold.tuck > 0) _edge(canvas, Offset(0, _h), Offset(_w, _h));
    if (fold.corners <= 0) return;
    for (final right in [false, true]) {
      _corner(canvas, fold, right: right);
    }
  }

  /// The part of a long page that hangs below, going up behind.
  void _foot(Canvas canvas, double tuck) {
    final extra = (pageHeight ?? _h) - _h;
    if (extra <= 0) return;
    final angle = tuck * math.pi;
    final reach = extra * math.cos(angle);
    // Past upright it is hidden behind the page.
    if (reach <= 0) return;
    canvas
      ..save()
      ..translate(0, _h)
      ..scale(1, reach / extra)
      ..translate(0, -_h);
    final whole = [
      Offset(0, _h - 1),
      Offset(_w, _h - 1),
      Offset(_w, _h + extra),
      Offset(0, _h + extra),
    ];
    _face(canvas, whole, dim: math.sin(angle) * .3);
    canvas.restore();
  }

  void _corner(Canvas canvas, PlaneFold fold, {required bool right}) {
    Offset m(double x, double y) => Offset(right ? _w - x : x, y);
    final light = right ? look.shade : look.back;

    // First fold: the corner of the sheet, about the line from the middle of
    // the top edge down to the side.
    final first = _Crease(m(_c, 0), m(0, _c), m(0, 0), fold.corners);
    if (first.angle < math.pi) {
      final corner = [m(0, 0), m(_c, 0), m(0, _c)];
      first.showsFace
          ? _turned(canvas, first, corner)
          : _plain(
              canvas,
              [for (final o in corner) first.of(o)],
              light,
              dim: first.shadow,
            );
      return;
    }

    // Second fold: half of that again, together with the paper under it.
    final cut = _c * (1 - _tan);
    _plain(canvas, [m(_c, 0), m(cut, _c), m(_c, _c)], light);
    if (fold.edges <= 0) {
      _plain(canvas, [m(_c, 0), m(0, _c), m(cut, _c)], light);
      _edge(canvas, m(0, _c), m(_c, _c));
      _edge(canvas, m(_c, 0), m(_c, _c));
      return;
    }
    final second = _Crease(m(_c, 0), m(0, _side), m(0, _c), fold.edges);
    final sheet = [m(_c, 0), m(0, _c), m(0, _side)];
    if (second.showsFace) {
      _turned(canvas, second, sheet);
      _plain(
        canvas,
        [
          for (final o in [m(_c, 0), m(0, _c), m(cut, _c)]) second.of(o),
        ],
        light,
        dim: second.shadow,
      );
    } else {
      _plain(
        canvas,
        [for (final o in sheet) second.of(o)],
        right ? look.deep : look.shade,
        dim: second.shadow * .6,
      );
    }
  }

  /// A piece of the page still showing its written side while it turns.
  void _turned(Canvas canvas, _Crease crease, List<Offset> piece) {
    canvas
      ..save()
      ..transform(crease.matrix);
    _face(canvas, piece, dim: crease.shadow);
    canvas.restore();
  }

  /// Part of the written side, cut out along [shape].
  void _face(Canvas canvas, List<Offset> shape, {double dim = 0}) {
    final path = Path()..addPolygon(shape, true);
    // The same shape underneath, a hair larger, closes the seam that smooth
    // edges would leave between two pieces.
    _seal(canvas, path, look.face);
    canvas.drawPath(path, Paint()..color = look.face);
    if (page case final page?) {
      canvas
        ..save()
        ..clipPath(path)
        ..drawImageRect(
          page,
          Offset.zero & Size(page.width.toDouble(), page.height.toDouble()),
          Rect.fromLTWH(0, 0, _w, pageHeight ?? _h),
          _ink,
        )
        ..restore();
    }
    if (dim > 0) _shadow(canvas, path, dim);
  }

  void _plain(
    Canvas canvas,
    List<Offset> shape,
    Color color, {
    double dim = 0,
  }) {
    final path = Path()..addPolygon(shape, true);
    _seal(canvas, path, color);
    canvas.drawPath(path, Paint()..color = color);
    if (dim > 0) _shadow(canvas, path, dim);
    canvas.drawPath(
      path,
      Paint()
        ..color = look.edge
        ..style = PaintingStyle.stroke
        ..strokeJoin = StrokeJoin.round
        ..strokeWidth = _w * .0032,
    );
  }

  void _seal(Canvas canvas, Path path, Color color) => canvas.drawPath(
    path,
    Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = .8,
  );

  void _shadow(Canvas canvas, Path path, double amount) => canvas.drawPath(
    path,
    Paint()..color = look.shadow.withValues(alpha: amount * .36),
  );

  void _edge(Canvas canvas, Offset a, Offset b) => canvas.drawLine(
    a,
    b,
    Paint()
      ..color = look.edge
      ..strokeWidth = _w * .0032,
  );

  // Off the table -------------------------------------------------------------

  /// The plane from above and a little behind: two wings, with the body
  /// hanging between them.
  void _body(Canvas canvas, PlaneFold fold) {
    // First both halves close together, then the wings open out again.
    final closed = fold.half * 1.28;
    final body = closed + (1.2 - 1.28) * fold.wings;
    final wing = closed + (.2 - 1.28) * fold.wings;
    final roll = fold.lean * .5;
    final pitch = .5 * fold.half;

    /// Where a point of the folded sheet is on screen.
    Offset place(
      double u,
      double y, {
      required bool right,
      required bool keel,
    }) {
      final depth = _keel * y / _h;
      final along = keel ? u : depth;
      final out = keel ? 0.0 : u - depth;
      final x =
          (right ? 1 : -1) * (along * math.cos(body) + out * math.cos(wing));
      final z = along * math.sin(body) + out * math.sin(wing);
      final x2 = x * math.cos(roll) - z * math.sin(roll);
      final z2 = x * math.sin(roll) + z * math.cos(roll);
      return Offset(_c + x2, y * math.cos(pitch) - z2 * math.sin(pitch));
    }

    void panel({required bool right, required bool keel, required double dim}) {
      Offset sheet(double u, double y) => Offset(right ? _c + u : _c - u, y);
      final from = keel
          ? [sheet(0, 0), sheet(0, _h), sheet(_keel, _h)]
          : [sheet(0, 0), sheet(_keel, _h), sheet(_c, _h)];
      final to = keel
          ? [
              place(0, 0, right: right, keel: true),
              place(0, _h, right: right, keel: true),
              place(_keel, _h, right: right, keel: true),
            ]
          : [
              place(0, 0, right: right, keel: false),
              place(_keel, _h, right: right, keel: false),
              place(_c, _h, right: right, keel: false),
            ];
      final matrix = _affine(from, to);
      if (matrix == null) return;
      final shape = [...from, if (!keel) sheet(_c, _side)];
      final path = Path()..addPolygon(shape, true);
      canvas
        ..save()
        ..transform(matrix);
      _seal(canvas, path, look.back);
      canvas.clipPath(path);
      _flat(canvas, const PlaneFold(tuck: 1, corners: 1, edges: 1));
      if (dim > 0) _shadow(canvas, path, dim);
      canvas.restore();
      canvas.drawPath(
        Path()..addPolygon([for (final o in shape) _map(matrix, o)], true),
        Paint()
          // The new creases only show once the paper starts to bend.
          ..color = look.edge.withValues(alpha: math.min(1, fold.half * 5))
          ..style = PaintingStyle.stroke
          ..strokeJoin = StrokeJoin.round
          ..strokeWidth = _w * .0036,
      );
    }

    // The side that leans away is drawn first, so the near wing covers it.
    final nearRight = roll > 0;
    final turned = fold.half;
    panel(right: !nearRight, keel: false, dim: turned * .22);
    panel(right: !nearRight, keel: true, dim: turned * .85);
    panel(right: nearRight, keel: true, dim: turned * .6);
    panel(right: nearRight, keel: false, dim: 0);
  }
}

/// A fold about the line from [a] to [b]. [moving] is a point on the side that
/// turns over.
class _Crease {
  _Crease(this.a, Offset b, Offset moving, double done)
    : angle = done.clamp(0.0, 1.0) * math.pi {
    final along = (b - a) / (b - a).distance;
    final across = Offset(-along.dy, along.dx);
    final side = moving - a;
    normal = side.dx * across.dx + side.dy * across.dy < 0 ? -across : across;
  }

  final Offset a;
  final double angle;

  /// Points from the crease to the side that moves.
  late final Offset normal;

  bool get showsFace => angle < math.pi / 2;

  /// Darkest while it stands upright.
  double get shadow => math.sin(angle);

  double get _squash => math.cos(angle) - 1;

  Offset of(Offset p) {
    final d = p - a;
    final away = d.dx * normal.dx + d.dy * normal.dy;
    return p + normal * (away * _squash);
  }

  Float64List get matrix {
    final n = normal;
    final k = _squash;
    final shift = -(a.dx * n.dx + a.dy * n.dy) * k;
    return _matrix(
      1 + k * n.dx * n.dx,
      k * n.dx * n.dy,
      k * n.dx * n.dy,
      1 + k * n.dy * n.dy,
      shift * n.dx,
      shift * n.dy,
    );
  }
}

/// x' = ax + cy + e, y' = bx + dy + f.
Float64List _matrix(
  double a,
  double b,
  double c,
  double d,
  double e,
  double f,
) => Float64List.fromList([a, b, 0, 0, c, d, 0, 0, 0, 0, 1, 0, e, f, 0, 1]);

Offset _map(Float64List m, Offset p) => Offset(
  m[0] * p.dx + m[4] * p.dy + m[12],
  m[1] * p.dx + m[5] * p.dy + m[13],
);

/// The flat move that takes one triangle to another. Null when the first has no
/// area.
Float64List? _affine(List<Offset> from, List<Offset> to) {
  final u = from[1] - from[0];
  final v = from[2] - from[0];
  final area = u.dx * v.dy - u.dy * v.dx;
  if (area == 0) return null;
  final s = to[1] - to[0];
  final t = to[2] - to[0];
  final a = (s.dx * v.dy - t.dx * u.dy) / area;
  final c = (t.dx * u.dx - s.dx * v.dx) / area;
  final b = (s.dy * v.dy - t.dy * u.dy) / area;
  final d = (t.dy * u.dx - s.dy * v.dx) / area;
  return _matrix(
    a,
    b,
    c,
    d,
    to[0].dx - a * from[0].dx - c * from[0].dy,
    to[0].dy - b * from[0].dx - d * from[0].dy,
  );
}
