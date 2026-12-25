import 'dart:math' as math;

import 'package:material_symbols_icons/symbols.dart';
import 'package:material_ui/material_ui.dart';

import '../motion/motion.dart';
import '../motion/pressable.dart';
import '../motion/resize.dart';
import '../motion/swap_block.dart';
import '../theme/theme.dart';

/// A named set of values, one per label on the x axis. Null leaves a gap.
@immutable
class ChartSeries {
  const ChartSeries(this.name, this.values, {this.color});

  final String name;
  final List<double?> values;

  /// Defaults to the palette's series colour for this position. Set it when a
  /// thing has its own colour, so filtering never repaints what is left.
  final Color? color;
}

/// Wraps a chart with its title, legend, and a table of the same numbers.
class ChartFrame extends StatefulWidget {
  const ChartFrame({
    super.key,
    required this.title,
    this.subtitle,
    required this.labels,
    required this.series,
    required this.format,
    required this.child,
  });

  final String title;
  final String? subtitle;
  final List<String> labels;
  final List<ChartSeries> series;
  final String Function(double) format;
  final Widget child;

  @override
  State<ChartFrame> createState() => _ChartFrameState();
}

class _ChartFrameState extends State<ChartFrame> {
  bool _table = false;

  @override
  Widget build(BuildContext context) {
    final type = context.type;
    final p = context.colors;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(widget.title, style: type.heading),
                  if (widget.subtitle != null)
                    Text(widget.subtitle!, style: type.small),
                ],
              ),
            ),
            Pressable(
              onTap: () => setState(() => _table = !_table),
              label: _table ? 'Show as a chart' : 'Show as a table',
              radius: 22,
              child: SizedBox.square(
                dimension: 44,
                child: Icon(
                  _table
                      ? Symbols.show_chart_rounded
                      : Symbols.table_rows_rounded,
                  size: 20,
                  color: p.inkFaint,
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 10),
        SwapBlock(
          value: _table,
          child: _table
              ? _table_(context)
              : Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    if (widget.series.length > 1) ...[
                      ChartLegend([
                        for (final (i, s) in widget.series.indexed)
                          (s.name, seriesColor(context, s, i)),
                      ]),
                      const SizedBox(height: 12),
                    ],
                    widget.child,
                  ],
                ),
        ),
      ],
    );
  }

  Widget _table_(BuildContext context) {
    final type = context.type;
    final p = context.colors;
    Widget cell(String text, {bool head = false, bool first = false}) =>
        Padding(
          padding: const EdgeInsets.symmetric(vertical: 8),
          child: Text(
            text,
            textAlign: first ? TextAlign.start : TextAlign.end,
            style: head
                ? type.caption
                : first
                ? type.small
                : type.number.copyWith(fontSize: 15),
          ),
        );
    return Table(
      border: TableBorder(horizontalInside: BorderSide(color: p.line)),
      defaultVerticalAlignment: TableCellVerticalAlignment.middle,
      children: [
        TableRow(
          children: [
            cell('', head: true, first: true),
            for (final s in widget.series) cell(s.name, head: true),
          ],
        ),
        for (final (i, label) in widget.labels.indexed)
          TableRow(
            children: [
              cell(label, first: true),
              for (final s in widget.series)
                cell(
                  s.values[i] == null ? 'No data' : widget.format(s.values[i]!),
                ),
            ],
          ),
      ],
    );
  }
}

Color seriesColor(BuildContext context, ChartSeries s, int index) =>
    s.color ?? context.colors.series[index];

class ChartLegend extends StatelessWidget {
  const ChartLegend(this.items, {super.key});

  final List<(String, Color)> items;

  @override
  Widget build(BuildContext context) => Wrap(
    spacing: 16,
    runSpacing: 6,
    children: [
      for (final (name, color) in items)
        Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 10,
              height: 10,
              decoration: BoxDecoration(
                color: color,
                borderRadius: BorderRadius.circular(3),
              ),
            ),
            const SizedBox(width: 6),
            Flexible(
              child: Text(
                name,
                style: context.type.caption.copyWith(
                  color: context.colors.inkSoft,
                ),
              ),
            ),
          ],
        ),
    ],
  );
}

/// Rounds an axis to friendly steps that cover [low] to [high]. A chart of
/// things that are counted takes [whole] steps: there is no half a student.
({double low, double high, double step}) niceAxis(
  double low,
  double high, {
  int ticks = 4,
  bool whole = false,
}) {
  if (high <= low) high = low + 1;
  final rough = (high - low) / ticks;
  final power = math.pow(10, (math.log(rough) / math.ln10).floor()).toDouble();
  final step =
      [
        for (final unit in const [1, 2, 2.5, 5, 10, 20]) unit * power,
      ].firstWhere(
        (s) => s >= rough * .999 && (!whole || s % 1 == 0),
        orElse: () => 1,
      );
  return (
    low: (low / step).floorToDouble() * step,
    high: (high / step).ceilToDouble() * step,
    step: step,
  );
}

/// Shared touch handling, axis layout and tooltip for the two plotted charts.
class _Plot extends StatefulWidget {
  const _Plot({
    required this.labels,
    required this.series,
    required this.format,
    required this.axisFormat,
    required this.height,
    required this.low,
    required this.high,
    required this.kind,
    required this.animated,
    this.highlight,
  });

  final List<String> labels;
  final List<ChartSeries> series;
  final String Function(double) format;
  final String Function(double) axisFormat;
  final double height;
  final double? low;
  final double? high;
  final _Kind kind;
  final bool animated;
  final int? highlight;

  @override
  State<_Plot> createState() => _PlotState();
}

enum _Kind { bars, lines, area }

class _PlotState extends State<_Plot> {
  int? _picked;

  void _pick(double x, double left, double width) {
    final n = widget.labels.length;
    final i = widget.kind == _Kind.bars
        ? ((x - left) / (width / n)).floor()
        : ((x - left) / (width / math.max(1, n - 1))).round();
    final next = i.clamp(0, n - 1);
    if (next == _picked) return;
    Haptic.tick(context);
    setState(() => _picked = next);
  }

  @override
  Widget build(BuildContext context) {
    final p = context.colors;
    final type = context.type;
    final values = [
      for (final s in widget.series)
        for (final v in s.values) ?v,
    ];
    final top = values.fold<double>(0, math.max);
    final bottom = values.isEmpty ? 0.0 : values.reduce(math.min);
    final axis = niceAxis(
      widget.low ?? (widget.kind == _Kind.bars ? math.min(0, bottom) : bottom),
      widget.high ?? top,
      whole: values.every((v) => v % 1 == 0),
    );
    final scaler = MediaQuery.textScalerOf(context).clamp(maxScaleFactor: 1.4);
    final axisStyle = type.caption.copyWith(fontSize: 12, height: 1.2);
    var gutter = 0.0;
    for (var v = axis.low; v <= axis.high + axis.step * .01; v += axis.step) {
      final painter = TextPainter(
        text: TextSpan(text: widget.axisFormat(v), style: axisStyle),
        textDirection: TextDirection.ltr,
        textScaler: scaler,
      )..layout();
      gutter = math.max(gutter, painter.width);
      painter.dispose();
    }
    gutter += 10;
    final colors = [
      for (final (i, s) in widget.series.indexed) seriesColor(context, s, i),
    ];
    final summary = [
      for (final (i, label) in widget.labels.indexed)
        '$label: ${[for (final s in widget.series)
          if (s.values[i] case final double v) widget.series.length > 1 ? '${s.name} ${widget.format(v)}' : widget.format(v)].join(', ')}',
    ].join('. ');

    return Semantics(
      label: 'Chart. $summary',
      child: ExcludeSemantics(
        child: LayoutBuilder(
          builder: (context, box) {
            final width = box.maxWidth;
            final plot = width - gutter;
            return SizedBox(
              height: widget.height,
              child: GestureDetector(
                behavior: HitTestBehavior.opaque,
                onTapDown: (d) => _pick(d.localPosition.dx, gutter, plot),
                onHorizontalDragUpdate: (d) =>
                    _pick(d.localPosition.dx, gutter, plot),
                child: TapRegion(
                  onTapOutside: (_) {
                    if (_picked != null) setState(() => _picked = null);
                  },
                  child: TweenAnimationBuilder<double>(
                    tween: Tween(begin: 0, end: 1),
                    duration: context.motion(
                      widget.animated
                          ? const Duration(milliseconds: 900)
                          : Duration.zero,
                    ),
                    builder: (context, grow, _) => Stack(
                      clipBehavior: Clip.none,
                      children: [
                        Positioned.fill(
                          child: CustomPaint(
                            painter: _PlotPainter(
                              labels: widget.labels,
                              series: widget.series,
                              colors: colors,
                              axis: axis,
                              axisFormat: widget.axisFormat,
                              axisStyle: axisStyle,
                              scaler: scaler,
                              grid: p.grid,
                              baseline: p.inkFaint.withValues(alpha: .5),
                              paper: p.canvas,
                              ink: p.ink,
                              gutter: gutter,
                              kind: widget.kind,
                              grow: grow,
                              picked: _picked,
                              highlight: widget.highlight,
                            ),
                          ),
                        ),
                        if (_picked != null)
                          _tooltip(
                            context,
                            _picked!,
                            colors,
                            gutter,
                            plot,
                            width,
                          ),
                      ],
                    ),
                  ),
                ),
              ),
            );
          },
        ),
      ),
    );
  }

  Widget _tooltip(
    BuildContext context,
    int i,
    List<Color> colors,
    double gutter,
    double plot,
    double width,
  ) {
    final p = context.colors;
    final type = context.type;
    final n = widget.labels.length;
    final x =
        gutter +
        (widget.kind == _Kind.bars
            ? plot / n * (i + .5)
            : n == 1
            ? plot / 2
            : plot / (n - 1) * i);
    return Positioned(
      top: -10,
      left: 0,
      right: 0,
      child: IgnorePointer(
        child: Align(
          alignment: Alignment((x / width).clamp(0, 1) * 2 - 1, -1),
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
            decoration: BoxDecoration(
              color: p.ink,
              borderRadius: BorderRadius.circular(12),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  widget.labels[i],
                  style: type.caption.copyWith(
                    color: p.canvas.withValues(alpha: .8),
                  ),
                ),
                for (final (n, s) in widget.series.indexed)
                  Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      if (widget.series.length > 1) ...[
                        Container(
                          width: 8,
                          height: 8,
                          decoration: BoxDecoration(
                            color: colors[n],
                            borderRadius: BorderRadius.circular(2),
                          ),
                        ),
                        const SizedBox(width: 6),
                        Text(
                          '${s.name} ',
                          style: type.caption.copyWith(color: p.canvas),
                        ),
                      ],
                      Text(
                        s.values[i] == null
                            ? 'No data'
                            : widget.format(s.values[i]!),
                        style: type.number.copyWith(
                          color: p.canvas,
                          fontSize: 15,
                        ),
                      ),
                    ],
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _PlotPainter extends CustomPainter {
  const _PlotPainter({
    required this.labels,
    required this.series,
    required this.colors,
    required this.axis,
    required this.axisFormat,
    required this.axisStyle,
    required this.scaler,
    required this.grid,
    required this.baseline,
    required this.paper,
    required this.ink,
    required this.gutter,
    required this.kind,
    required this.grow,
    required this.picked,
    required this.highlight,
  });

  final List<String> labels;
  final List<ChartSeries> series;
  final List<Color> colors;
  final ({double low, double high, double step}) axis;
  final String Function(double) axisFormat;
  final TextStyle axisStyle;
  final TextScaler scaler;
  final Color grid;
  final Color baseline;
  final Color paper;
  final Color ink;
  final double gutter;
  final _Kind kind;
  final double grow;
  final int? picked;
  final int? highlight;

  TextPainter _text(String text) => TextPainter(
    text: TextSpan(text: text, style: axisStyle),
    textDirection: TextDirection.ltr,
    textScaler: scaler,
    maxLines: 1,
    ellipsis: '…',
  );

  @override
  void paint(Canvas canvas, Size size) {
    final labelHeight = scaler.scale(12) * 1.2 + 10;
    final area = Rect.fromLTRB(
      gutter,
      8,
      size.width,
      size.height - labelHeight,
    );
    double y(double v) =>
        area.bottom - (v - axis.low) / (axis.high - axis.low) * area.height;

    final hair = Paint()..strokeWidth = 1;
    for (var v = axis.low; v <= axis.high + axis.step * .01; v += axis.step) {
      final dy = y(v).roundToDouble() + .5;
      canvas.drawLine(
        Offset(area.left, dy),
        Offset(area.right, dy),
        hair..color = v == axis.low ? baseline : grid,
      );
      final t = _text(axisFormat(v))..layout();
      t.paint(canvas, Offset(area.left - 10 - t.width, dy - t.height / 2));
      t.dispose();
    }

    kind == _Kind.bars ? _bars(canvas, area, y) : _lines(canvas, area, y);
    _labels(canvas, area, size);
  }

  void _labels(Canvas canvas, Rect area, Size size) {
    final n = labels.length;
    final slot = area.width / n;
    // Skip labels rather than let them collide, always keeping the last.
    var widest = 0.0;
    for (final l in labels) {
      final t = _text(l)..layout();
      widest = math.max(widest, t.width);
      t.dispose();
    }
    final every = math.max(1, ((widest + 10) / slot).ceil());
    for (var i = 0; i < n; i++) {
      if ((n - 1 - i) % every != 0) continue;
      final x = kind == _Kind.bars
          ? area.left + slot * (i + .5)
          : n == 1
          ? area.center.dx
          : area.left + area.width / (n - 1) * i;
      final t = _text(labels[i])..layout(maxWidth: every * slot + 20);
      t.paint(
        canvas,
        Offset(
          (x - t.width / 2).clamp(0, size.width - t.width),
          area.bottom + 8,
        ),
      );
      t.dispose();
    }
  }

  void _bars(Canvas canvas, Rect area, double Function(double) y) {
    final n = labels.length;
    final slot = area.width / n;
    final k = series.length;
    final width = math.min(24.0, (slot * .68 - 2 * (k - 1)) / k);
    final group = width * k + 2 * (k - 1);
    final zero = y(math.max(0, axis.low));
    for (var i = 0; i < n; i++) {
      final start = i / n * .45;
      final t = Motion.enter.transform(((grow - start) / .55).clamp(0, 1));
      final dim =
          picked != null && picked != i ||
          (picked == null && highlight != null && highlight != i);
      for (var s = 0; s < k; s++) {
        final v = series[s].values[i];
        if (v == null) continue;
        final left = area.left + slot * (i + .5) - group / 2 + s * (width + 2);
        final top = zero + (y(v) - zero) * t;
        final rect = Rect.fromLTRB(
          left,
          math.min(top, zero),
          left + width,
          math.max(top, zero),
        );
        if (rect.height < .5) continue;
        final r = Radius.circular(math.min(4, width / 2));
        canvas.drawRRect(
          v >= 0
              ? RRect.fromRectAndCorners(rect, topLeft: r, topRight: r)
              : RRect.fromRectAndCorners(rect, bottomLeft: r, bottomRight: r),
          Paint()..color = colors[s].withValues(alpha: dim ? .38 : 1),
        );
      }
    }
  }

  void _lines(Canvas canvas, Rect area, double Function(double) y) {
    final n = labels.length;
    double x(int i) =>
        n == 1 ? area.center.dx : area.left + area.width / (n - 1) * i;

    if (picked case final i?) {
      canvas.drawLine(
        Offset(x(i), area.top),
        Offset(x(i), area.bottom),
        Paint()
          ..color = ink.withValues(alpha: .35)
          ..strokeWidth = 1,
      );
    }
    for (final (s, line) in series.indexed) {
      final path = Path();
      Offset? last;
      Offset? first;
      for (var i = 0; i < n; i++) {
        final v = line.values[i];
        if (v == null) continue;
        final o = Offset(x(i), y(v));
        last == null ? path.moveTo(o.dx, o.dy) : path.lineTo(o.dx, o.dy);
        first ??= o;
        last = o;
      }
      if (last == null) continue;
      final shown = Path();
      final t = Motion.move.transform(grow);
      for (final m in path.computeMetrics()) {
        shown.addPath(m.extractPath(0, m.length * t), Offset.zero);
      }
      if (kind == _Kind.area && n > 1) {
        final fill = Path.from(path)
          ..lineTo(last.dx, area.bottom)
          ..lineTo(first!.dx, area.bottom)
          ..close();
        canvas
          ..save()
          ..clipRect(
            Rect.fromLTRB(
              area.left,
              0,
              area.left + area.width * t,
              area.bottom,
            ),
          )
          ..drawPath(fill, Paint()..color = colors[s].withValues(alpha: .1))
          ..restore();
      }
      canvas.drawPath(
        shown,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2.4
          ..strokeCap = StrokeCap.round
          ..strokeJoin = StrokeJoin.round
          ..color = colors[s],
      );
      for (var i = 0; i < n; i++) {
        final v = line.values[i];
        if (v == null) continue;
        final end =
            i == n - 1 || line.values.skip(i + 1).every((v) => v == null);
        if (picked != i && !(end && picked == null) && n > 8) continue;
        final arrive = n == 1 ? 0.0 : i / (n - 1);
        if (t < arrive) continue;
        final r = picked == i || end ? 5.5 : 4.0;
        canvas
          ..drawCircle(Offset(x(i), y(v)), r + 2, Paint()..color = paper)
          ..drawCircle(Offset(x(i), y(v)), r, Paint()..color = colors[s]);
      }
    }
  }

  @override
  bool shouldRepaint(_PlotPainter old) =>
      old.grow != grow ||
      old.picked != picked ||
      old.highlight != highlight ||
      old.series != series ||
      old.labels != labels ||
      old.grid != grid ||
      old.axis != axis ||
      old.gutter != gutter;
}

/// Compares amounts side by side. Up to two series.
class BarChart extends StatelessWidget {
  const BarChart({
    super.key,
    required this.labels,
    required this.series,
    required this.format,
    this.axisFormat,
    this.height = 200,
    this.low,
    this.high,
    this.highlight,
    this.animated = true,
  });

  final List<String> labels;
  final List<ChartSeries> series;

  /// How values read in tooltips.
  final String Function(double) format;

  /// Shorter version for the axis. Defaults to [format].
  final String Function(double)? axisFormat;
  final double height;
  final double? low;
  final double? high;

  /// Keeps one bar at full strength and quietens the rest.
  final int? highlight;
  final bool animated;

  @override
  Widget build(BuildContext context) => _Plot(
    labels: labels,
    series: series,
    format: format,
    axisFormat: axisFormat ?? format,
    height: height,
    low: low,
    high: high,
    kind: _Kind.bars,
    animated: animated,
    highlight: highlight,
  );
}

/// Shows change over time. [area] adds a light wash under a single line.
class LineChart extends StatelessWidget {
  const LineChart({
    super.key,
    required this.labels,
    required this.series,
    required this.format,
    this.axisFormat,
    this.height = 200,
    this.low,
    this.high,
    this.area = false,
    this.animated = true,
  });

  final List<String> labels;
  final List<ChartSeries> series;
  final String Function(double) format;
  final String Function(double)? axisFormat;
  final double height;
  final double? low;
  final double? high;
  final bool area;
  final bool animated;

  @override
  Widget build(BuildContext context) => _Plot(
    labels: labels,
    series: series,
    format: format,
    axisFormat: axisFormat ?? format,
    height: height,
    low: low,
    high: high,
    kind: area && series.length == 1 ? _Kind.area : _Kind.lines,
    animated: animated,
  );
}

/// One bar per row, longest first: for ranking named things. When the numbers
/// change, the rows slide to their new places.
class RankedBars extends StatelessWidget {
  const RankedBars({
    super.key,
    required this.items,
    required this.format,
    this.max,
    this.color,
    this.onTap,
  });

  /// A name and its value, in the order to show them.
  final List<(String, double)> items;
  final String Function(double) format;
  final double? max;

  /// One colour for every bar; the names already say which is which.
  final Color? color;
  final void Function(int index)? onTap;

  @override
  Widget build(BuildContext context) {
    final p = context.colors;
    final type = context.type;
    final top = max ?? items.fold<double>(0, (m, i) => math.max(m, i.$2));
    final met = <String, int>{};
    return Resize(
      child: Column(
        children: [
          for (final (i, (name, value)) in items.indexed)
            _InPlace(
              i,
              // Two rows may well have the same name.
              key: ValueKey((
                name,
                met.update(name, (n) => n + 1, ifAbsent: () => 0),
              )),
              child: _tap(
                i,
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 7),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Row(
                        children: [
                          Expanded(
                            child: Text(
                              name,
                              style: type.small.copyWith(color: p.ink),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                          const SizedBox(width: 12),
                          Text(
                            format(value),
                            style: type.number.copyWith(fontSize: 15.5),
                          ),
                        ],
                      ),
                      const SizedBox(height: 5),
                      TweenAnimationBuilder<double>(
                        tween: Tween(begin: 0, end: top == 0 ? 0 : value / top),
                        duration: context.motion(
                          Motion.scene + Motion.stagger * math.min(i, 8),
                        ),
                        curve: Motion.enter,
                        builder: (context, v, _) => Align(
                          alignment: AlignmentDirectional.centerStart,
                          child: FractionallySizedBox(
                            widthFactor: v.clamp(.004, 1),
                            child: Container(
                              height: 10,
                              decoration: BoxDecoration(
                                color: color ?? p.series.first,
                                borderRadius:
                                    const BorderRadiusDirectional.horizontal(
                                      end: Radius.circular(4),
                                    ),
                              ),
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }

  Widget _tap(int i, Widget child) => onTap == null
      ? MergeSemantics(child: child)
      : Pressable(onTap: () => onTap!(i), dip: .985, child: child);
}

/// A row that slides to its new [place] when the order changes, thinner on the
/// way, where others pass it. All rows are equally tall, so the distance is a
/// number of rows.
class _InPlace extends StatefulWidget {
  const _InPlace(this.place, {super.key, required this.child});

  final int place;
  final Widget child;

  @override
  State<_InPlace> createState() => _InPlaceState();
}

class _InPlaceState extends State<_InPlace>
    with SingleTickerProviderStateMixin {
  late final _t = AnimationController(
    vsync: this,
    duration: Motion.slow,
    value: 1,
  );

  /// How many rows from its place it sets off.
  double _away = 0;

  double get _left => _away * (1 - Motion.move.transform(_t.value));

  @override
  void didUpdateWidget(_InPlace old) {
    super.didUpdateWidget(old);
    if (old.place == widget.place || context.calm) return;
    _away = _left + old.place - widget.place;
    _t.forward(from: 0);
  }

  @override
  void dispose() {
    _t.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AnimatedBuilder(
    animation: _t,
    child: widget.child,
    builder: (context, row) => FractionalTranslation(
      translation: Offset(0, _left),
      child: Opacity(
        opacity: _away == 0 ? 1 : 1 - .65 * math.sin(math.pi * _t.value),
        child: row,
      ),
    ),
  );
}

/// Parts of one whole, as a single divided bar with its key below.
class ShareBar extends StatelessWidget {
  const ShareBar({
    super.key,
    required this.parts,
    required this.format,
    this.height = 22,
  });

  final List<({String name, double value, Color color, IconData? icon})> parts;
  final String Function(double) format;
  final double height;

  @override
  Widget build(BuildContext context) {
    final p = context.colors;
    final type = context.type;
    final total = parts.fold<double>(0, (s, x) => s + x.value);
    final shown = parts.where((x) => x.value > 0).toList();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        ExcludeSemantics(
          child: TweenAnimationBuilder<double>(
            tween: Tween(begin: 0, end: 1),
            duration: context.motion(Motion.scene),
            curve: Motion.enter,
            builder: (context, t, _) => CustomPaint(
              size: Size(double.infinity, height),
              painter: _SharePainter([
                for (final x in shown) (x.value / total, x.color),
              ], t),
            ),
          ),
        ),
        const SizedBox(height: 10),
        for (final x in parts)
          MergeSemantics(
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 5),
              child: Row(
                children: [
                  if (x.icon != null)
                    Icon(x.icon, size: 18, fill: 1, color: x.color)
                  else
                    Container(
                      width: 11,
                      height: 11,
                      decoration: BoxDecoration(
                        color: x.color,
                        borderRadius: BorderRadius.circular(3),
                      ),
                    ),
                  const SizedBox(width: 9),
                  Expanded(
                    child: Text(
                      x.name,
                      style: type.small.copyWith(color: p.ink),
                    ),
                  ),
                  Text(
                    format(x.value),
                    style: type.number.copyWith(fontSize: 15.5),
                  ),
                  if (total > 0)
                    SizedBox(
                      width: 52,
                      child: Text(
                        '${(x.value / total * 100).round()}%',
                        textAlign: TextAlign.end,
                        style: type.caption,
                      ),
                    ),
                ],
              ),
            ),
          ),
      ],
    );
  }
}

class _SharePainter extends CustomPainter {
  const _SharePainter(this.parts, this.t);

  final List<(double, Color)> parts;
  final double t;

  static const _gap = 2.0;

  @override
  void paint(Canvas canvas, Size size) {
    if (parts.isEmpty) return;
    final room = size.width - _gap * (parts.length - 1);
    canvas.clipRRect(
      RRect.fromRectAndRadius(
        Rect.fromLTWH(0, 0, size.width * t, size.height),
        const Radius.circular(4),
      ),
    );
    var x = 0.0;
    for (final (share, color) in parts) {
      final w = room * share;
      canvas.drawRect(
        Rect.fromLTWH(x, 0, w, size.height),
        Paint()..color = color,
      );
      x += w + _gap;
    }
  }

  @override
  bool shouldRepaint(_SharePainter old) => old.t != t || old.parts != parts;
}

/// A line with no axes, for a trend beside a number.
class Sparkline extends StatelessWidget {
  const Sparkline(
    this.values, {
    super.key,
    this.color,
    this.width = 72,
    this.height = 28,
  });

  final List<double> values;
  final Color? color;
  final double width;
  final double height;

  @override
  Widget build(BuildContext context) => ExcludeSemantics(
    child: TweenAnimationBuilder<double>(
      tween: Tween(begin: 0, end: 1),
      duration: context.motion(Motion.scene),
      curve: Motion.move,
      builder: (context, t, _) => CustomPaint(
        size: Size(width, height),
        painter: _SparkPainter(values, color ?? context.colors.accent, t),
      ),
    ),
  );
}

class _SparkPainter extends CustomPainter {
  const _SparkPainter(this.values, this.color, this.t);

  final List<double> values;
  final Color color;
  final double t;

  @override
  void paint(Canvas canvas, Size size) {
    if (values.length < 2) return;
    final low = values.reduce(math.min);
    final span = math.max(1e-6, values.reduce(math.max) - low);
    final path = Path();
    late Offset at;
    for (final (i, v) in values.indexed) {
      at = Offset(
        4 + (size.width - 8) / (values.length - 1) * i,
        size.height - 4 - (v - low) / span * (size.height - 8),
      );
      i == 0 ? path.moveTo(at.dx, at.dy) : path.lineTo(at.dx, at.dy);
    }
    final m = path.computeMetrics().first;
    canvas.drawPath(
      m.extractPath(0, m.length * t),
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2
        ..strokeCap = StrokeCap.round
        ..strokeJoin = StrokeJoin.round
        ..color = color,
    );
    if (t == 1) canvas.drawCircle(at, 4, Paint()..color = color);
  }

  @override
  bool shouldRepaint(_SparkPainter old) =>
      old.t != t || old.values != values || old.color != color;
}
