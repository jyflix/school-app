import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../../../core/core.dart';
import 'map_ink.dart';
import 'route_shape.dart';
import 'town.dart';

/// Paints everything on the map that stands still: water, park, streets, houses,
/// trees and the empty road. It is drawn once and then only moved.
class TownPainter extends CustomPainter {
  TownPainter({
    required this.town,
    required this.zoom,
    required this.palette,
    required this.roads,
    required this.reach,
  });

  final Town town;
  final MapZoom zoom;
  final Palette palette;

  /// The roads to draw wide, each with the colour it wears, if it has its own.
  final List<({RouteShape shape, Color? color})> roads;

  /// The part of the town that can come into view. The rest is left out.
  final Rect reach;

  @override
  void paint(Canvas canvas, Size size) {
    final ink = MapInk.of(palette);
    final s = zoom.scale;
    canvas
      ..drawRect(Offset.zero & size, Paint()..color = ink.land)
      ..save()
      ..scale(s)
      ..translate(-Town.land.left, -Town.land.top);
    _ground(canvas, ink, s);
    _water(canvas, ink, s);
    canvas.restore();
    _roads(canvas, ink);
  }

  void _ground(Canvas canvas, MapInk ink, double s) {
    final fill = Paint();
    canvas.drawPath(Town.park, fill..color = ink.park);
    final street = Paint()
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round
      ..strokeWidth = math.max(9, 3.2 / s)
      ..color = ink.street;
    final lines = Path();
    for (final way in town.streets) {
      if (!reach.contains(way.first) && !reach.contains(way.last)) continue;
      lines.addPath(lineThrough(way), Offset.zero);
    }
    canvas.drawPath(lines, street);
    _field(canvas, ink, s);
    _railway(canvas, ink, s);
    for (final h in town.houses) {
      if (!reach.contains(h.at)) continue;
      _house(canvas, h.at, h.size, h.dark ? ink.houseDark : ink.house);
    }
    for (final t in town.trees) {
      if (!reach.contains(t.at)) continue;
      canvas
        ..drawCircle(t.at, t.radius, fill..color = ink.tree)
        ..drawCircle(
          t.at.translate(-t.radius * .22, -t.radius * .26),
          t.radius * .58,
          fill..color = ink.treeTop,
        );
    }
  }

  void _house(Canvas canvas, Offset at, Size size, Color color) => canvas
    ..save()
    ..translate(at.dx, at.dy)
    ..rotate(Town.slant)
    ..drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromCenter(
          center: Offset.zero,
          width: size.width,
          height: size.height,
        ),
        const Radius.circular(5),
      ),
      Paint()..color = color,
    )
    ..restore();

  void _railway(Canvas canvas, MapInk ink, double s) {
    final line = lineThrough(Town.railway);
    final track = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = math.max(9, 3.4 / s)
      ..color = ink.houseDark;
    canvas.drawPath(line, track);
    final sleepers = Path();
    for (final metric in line.computeMetrics()) {
      for (var d = 0.0; d < metric.length; d += 26) {
        sleepers.addPath(metric.extractPath(d, d + 13), Offset.zero);
      }
    }
    canvas.drawPath(
      sleepers,
      track
        ..strokeWidth = math.max(4.6, 1.6 / s)
        ..color = ink.street,
    );
    _house(canvas, Town.station.at, Town.station.size, ink.houseDark);
  }

  /// The school's playing field, with its white lines.
  void _field(Canvas canvas, MapInk ink, double s) {
    final box = Rect.fromCenter(
      center: Offset.zero,
      width: Town.field.size.width,
      height: Town.field.size.height,
    );
    final line = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.1 / s
      ..color = ink.street;
    canvas
      ..save()
      ..translate(Town.field.at.dx, Town.field.at.dy)
      ..rotate(Town.slant)
      ..drawRRect(
        RRect.fromRectAndRadius(box, const Radius.circular(10)),
        Paint()..color = ink.park,
      )
      ..drawRect(box.deflate(11), line)
      ..drawLine(Offset(0, box.top + 11), Offset(0, box.bottom - 11), line)
      ..drawCircle(Offset.zero, 14, line)
      ..restore();
  }

  void _water(Canvas canvas, MapInk ink, double s) {
    final edge = Paint()
      ..style = PaintingStyle.stroke
      ..strokeJoin = StrokeJoin.round
      ..strokeCap = StrokeCap.round
      ..strokeWidth = 24
      ..color = ink.shallows;
    final bed = lineThrough(Town.river);
    canvas
      ..drawPath(Town.sea, edge)
      ..drawPath(Town.lake, edge)
      ..drawPath(bed, edge..strokeWidth = 40);
    final deep = Paint()..color = ink.water;
    canvas
      ..drawPath(Town.sea, deep)
      ..drawPath(Town.lake, deep)
      ..drawPath(
        bed,
        edge
          ..strokeWidth = 25
          ..color = ink.water,
      )
      // The jetty, on its posts.
      ..drawLine(
        Town.pier.first,
        Town.pier.last,
        Paint()
          ..strokeWidth = 15
          ..color = ink.houseDark,
      );
    // The lighthouse on its rock, straight from above.
    for (final (radius, color) in [
      (31.0, ink.shallows),
      (22.0, ink.houseDark),
      (14.0, ink.street),
      (6.0, ink.road),
    ]) {
      canvas.drawCircle(Town.lighthouse, radius, Paint()..color = color);
    }
    for (final b in Town.boats) {
      _boat(canvas, ink, b.at, b.size, b.angle);
    }
  }

  void _boat(Canvas canvas, MapInk ink, Offset at, double size, double angle) {
    canvas
      ..save()
      ..translate(at.dx, at.dy)
      ..rotate(angle)
      ..scale(size)
      ..drawPath(
        Path()
          ..moveTo(-22, -9)
          ..quadraticBezierTo(8, -13, 26, 0)
          ..quadraticBezierTo(8, 13, -22, 9)
          ..close(),
        Paint()..color = ink.street,
      )
      ..drawPath(
        Path()
          ..moveTo(12, 0)
          ..lineTo(-13, -4)
          ..lineTo(-7, 12)
          ..close(),
        Paint()..color = ink.treeTop,
      )
      ..restore();
  }

  void _roads(Canvas canvas, MapInk ink) {
    final wide = Paint()
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;
    final main = {for (final r in roads) r.shape};
    // Other routes' roads are ordinary streets here, only a little wider.
    for (final r in town.roads) {
      if (main.any((m) => _sameRoad(m, r))) continue;
      canvas.drawPath(
        lineThrough([for (final p in r.points) zoom.place(p)]),
        wide
          ..strokeWidth = zoom.road * .62
          ..color = ink.street,
      );
    }
    final paths = [
      for (final r in roads)
        lineThrough([for (final p in r.shape.points) zoom.place(p)]),
    ];
    for (final path in paths) {
      canvas.drawPath(
        path,
        wide
          ..strokeWidth = zoom.kerb
          ..color = ink.kerb,
      );
    }
    for (final (i, path) in paths.indexed) {
      canvas.drawPath(
        path,
        wide
          ..strokeWidth = zoom.road
          ..color = roads[i].color ?? ink.road,
      );
      _dashes(canvas, roads[i].shape, ink.line);
    }
  }

  static bool _sameRoad(RouteShape a, RouteShape b) =>
      a.points.length == b.points.length &&
      ((a.points.first == b.points.first && a.points.last == b.points.last) ||
          (a.points.first == b.points.last && a.points.last == b.points.first));

  void _dashes(Canvas canvas, RouteShape shape, Color color) {
    final dash = 7 / zoom.scale, gap = 7.5 / zoom.scale;
    final path = Path();
    // Always counted from the school, so the dashes lie the same way on the
    // morning and the afternoon run.
    for (var d = gap; d + dash < shape.length; d += dash + gap) {
      final a = zoom.place(shape.at(d)), b = zoom.place(shape.at(d + dash));
      path
        ..moveTo(a.dx, a.dy)
        ..lineTo(b.dx, b.dy);
    }
    canvas.drawPath(
      path,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = math.max(1.4, zoom.road * .105)
        ..color = color,
    );
  }

  @override
  bool shouldRepaint(TownPainter old) =>
      old.town != town ||
      old.zoom != zoom ||
      old.palette != palette ||
      old.reach != reach ||
      old.roads.length != roads.length ||
      [
        for (final (i, r) in roads.indexed)
          r.shape != old.roads[i].shape || r.color != old.roads[i].color,
      ].contains(true);
}
