import 'dart:math' as math;
import 'dart:ui' show lerpDouble;

import 'package:material_ui/material_ui.dart';

import '../../core/core.dart';
import '../../data/data.dart';
import 'road_shape.dart';
import 'road_unit.dart';

/// A course as a winding road seen from above. The part already taught is
/// filled in, and the sun sits where the class has got to.
class SyllabusRoad extends StatefulWidget {
  const SyllabusRoad({
    super.key,
    required this.units,
    required this.finish,
    this.onTopic,
  });

  final List<SyllabusUnit> units;

  /// What waits at the end of the road.
  final Widget finish;

  /// Set for the teacher, who moves the class on by ticking topics.
  final void Function(SyllabusUnit unit, int topic)? onTopic;

  @override
  State<SyllabusRoad> createState() => SyllabusRoadState();
}

class SyllabusRoadState extends State<SyllabusRoad>
    with SingleTickerProviderStateMixin {
  /// The part of the road between where the sun was and where it is going.
  late final _travel = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1500),
  );
  final _board = GlobalKey();
  final _keys = <UnitKeys>[];
  final _finish = GlobalKey();

  /// Null at first, for the start of the road.
  Place? _from;
  late Place _place = placeIn(widget.units);
  late final _open = <String>{
    if (_place.unit < widget.units.length) widget.units[_place.unit].id,
  };
  bool _started = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_started) return;
    _started = true;
    context.calm ? _travel.value = 1 : _travel.forward();
  }

  @override
  void didUpdateWidget(SyllabusRoad oldWidget) {
    super.didUpdateWidget(oldWidget);
    final place = placeIn(widget.units);
    if (place == _place) return;
    _from = _place;
    final left = _place.unit;
    _place = place;
    // The class has moved to another unit, so that is the one to have open.
    if (place.unit != left) {
      if (left < widget.units.length) _open.remove(widget.units[left].id);
      if (place.unit < widget.units.length) {
        _open.add(widget.units[place.unit].id);
      }
    }
    _travel.duration = Duration(milliseconds: place.unit == left ? 620 : 1300);
    context.calm ? _travel.value = 1 : _travel.forward(from: 0);
  }

  @override
  void dispose() {
    _travel.dispose();
    super.dispose();
  }

  /// Scrolls so that the unit the class is on can be seen.
  void showPlace() {
    final i = math.min(_place.unit, widget.units.length - 1);
    final marker = _keys[i].marker.currentContext;
    if (marker == null) return;
    Scrollable.ensureVisible(
      marker,
      alignment: .2,
      duration: context.motion(Motion.scene),
      curve: Motion.move,
    );
  }

  @override
  Widget build(BuildContext context) {
    final units = widget.units;
    while (_keys.length < units.length) {
      _keys.add(UnitKeys(units[_keys.length].topics.length));
    }
    final p = context.colors;
    return CustomPaint(
      key: _board,
      painter: _RoadPainter(
        travel: _travel,
        board: _board,
        keys: _keys.take(units.length).toList(),
        finish: _finish,
        units: units,
        from: _from,
        to: _place,
        colors: p,
        numberStyle: context.type.number,
        flag: Symbols.flag_rounded,
      ),
      // The words beside the road do not need painting again as it fills.
      child: RepaintBoundary(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const SizedBox(height: 34),
            for (final (i, unit) in units.indexed) ...[
              RoadUnit(
                unit,
                keys: _keys[i],
                number: i + 1,
                left: i.isEven,
                open: _open.contains(unit.id),
                current: i == _place.unit,
                onToggle: () => setState(
                  () => _open.contains(unit.id)
                      ? _open.remove(unit.id)
                      : _open.add(unit.id),
                ),
                onTopic: widget.onTopic == null
                    ? null
                    : (topic) => widget.onTopic!(unit, topic),
              ),
              const SizedBox(height: 74),
            ],
            RoadSide(
              left: units.length.isEven,
              markerKey: _finish,
              child: widget.finish,
            ),
          ],
        ),
      ),
    );
  }
}

class _RoadPainter extends CustomPainter {
  _RoadPainter({
    required this.travel,
    required this.board,
    required this.keys,
    required this.finish,
    required this.units,
    required this.from,
    required this.to,
    required this.colors,
    required this.numberStyle,
    required this.flag,
  }) : super(repaint: travel);

  final Animation<double> travel;
  final GlobalKey board;
  final List<UnitKeys> keys;
  final GlobalKey finish;
  final List<SyllabusUnit> units;
  final Place? from;
  final Place to;
  final Palette colors;
  final TextStyle numberStyle;
  final IconData flag;

  static const _width = 30.0;

  /// How much road it takes for a marker to light up as the colour reaches it.
  static const _waking = 34.0;

  List<LaidStop> _laidOut() {
    final here = board.currentContext!.findRenderObject()!;
    Rect rect(GlobalKey key) {
      final box = key.currentContext!.findRenderObject()! as RenderBox;
      return MatrixUtils.transformRect(
        box.getTransformTo(here),
        Offset.zero & box.size,
      );
    }

    return [
      for (final k in keys)
        (
          at: rect(k.marker).center,
          bottom: rect(k.block).bottom,
          topics: [for (final t in k.topics) rect(t).center.dy],
        ),
      (at: rect(finish).center, bottom: rect(finish).bottom, topics: const []),
    ];
  }

  @override
  void paint(Canvas canvas, Size size) {
    final road = RoadShape(_laidOut());
    final t = Motion.move.transform(travel.value);
    final head = lerpDouble(
      from == null ? 0 : road.lengthAt(from!),
      road.lengthAt(to),
      t,
    )!;
    final metric = road.metric;

    final pen = Paint()
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round
      ..strokeWidth = _width;
    final ahead = colors.tint(colors.accent, colors.isDark ? .12 : .16);
    canvas
      ..drawPath(metric.extractPath(0, metric.length), pen..color = ahead)
      ..drawPath(metric.extractPath(0, head), pen..color = colors.accent);
    _line(canvas, road, head);

    for (var i = 0; i <= units.length; i++) {
      final lit = ((head - road.stopAt(i) + _waking * .5) / _waking).clamp(
        0.0,
        1.0,
      );
      _marker(canvas, road.stops[i].at, i, lit, ahead);
    }
    _sun(canvas, metric.getTangentForOffset(head)!.position);
  }

  /// The dashes down the middle.
  void _line(Canvas canvas, RoadShape road, double head) {
    const dash = 9.0;
    const gap = 13.0;
    final pen = Paint()
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round
      ..strokeWidth = 2.4;
    for (var at = 8.0; at < road.metric.length - dash; at += dash + gap) {
      canvas.drawPath(
        road.metric.extractPath(at, at + dash),
        pen
          ..color = at < head
              ? colors.onAccent.withValues(alpha: .62)
              : colors.canvas,
      );
    }
  }

  void _marker(Canvas canvas, Offset at, int i, double lit, Color ahead) {
    const r = RoadShape.marker;
    final last = i == units.length;
    final done = !last && units[i].status == UnitStatus.done;
    // Each marker gives a small jump as the colour gets to it.
    final jump = 1 + math.sin(lit * math.pi) * .16;
    canvas
      ..save()
      ..translate(at.dx, at.dy)
      ..scale(jump)
      ..drawCircle(Offset.zero, r + 4, Paint()..color = colors.canvas)
      ..drawCircle(
        Offset.zero,
        r,
        Paint()
          ..color = Color.lerp(colors.canvas, colors.accent, done ? lit : 0)!,
      )
      ..drawCircle(
        Offset.zero,
        r - 1.5,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 3
          ..color = Color.lerp(ahead, colors.accent, lit)!,
      );
    if (done && lit > .5) {
      _tick(canvas, (lit - .5) * 2);
    } else if (last) {
      _glyph(
        canvas,
        String.fromCharCode(flag.codePoint),
        TextStyle(
          fontFamily: flag.fontFamily,
          package: flag.fontPackage,
          fontSize: 27,
          fontVariations: const [FontVariation('FILL', 1)],
          color: Color.lerp(colors.inkFaint, colors.accent, lit),
        ),
      );
    } else {
      _glyph(
        canvas,
        '${i + 1}',
        numberStyle.copyWith(
          fontSize: 21,
          height: 1,
          color: Color.lerp(
            colors.inkFaint,
            done
                ? colors.onAccent
                : colors.isDark
                ? colors.ink
                : colors.accent,
            lit,
          ),
        ),
      );
    }
    canvas.restore();
  }

  void _tick(Canvas canvas, double t) {
    final path = Path()
      ..moveTo(-10, .6)
      ..lineTo(-2.8, 7.6)
      ..lineTo(10.6, -7.4);
    final metric = path.computeMetrics().first;
    canvas.drawPath(
      metric.extractPath(0, metric.length * t),
      Paint()
        ..color = colors.onAccent
        ..style = PaintingStyle.stroke
        ..strokeWidth = 4
        ..strokeCap = StrokeCap.round
        ..strokeJoin = StrokeJoin.round,
    );
  }

  void _glyph(Canvas canvas, String text, TextStyle style) {
    final painter = TextPainter(
      text: TextSpan(text: text, style: style),
      textDirection: TextDirection.ltr,
    )..layout();
    painter
      ..paint(canvas, Offset(-painter.width / 2, -painter.height / 2))
      ..dispose();
  }

  void _sun(Canvas canvas, Offset at) => canvas
    ..drawCircle(at, 27, Paint()..color = colors.sun.withValues(alpha: .3))
    ..drawCircle(at, 20, Paint()..color = colors.canvas)
    ..drawCircle(at, 15.5, Paint()..color = colors.sun);

  @override
  bool shouldRepaint(_RoadPainter old) => true;
}
