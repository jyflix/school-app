import 'dart:math' as math;

import 'package:material_symbols_icons/symbols.dart';
import 'package:material_ui/material_ui.dart';

import '../../data/models/json.dart';
import '../motion/motion.dart';
import '../sky/sky_colors.dart';
import '../sky/sky_painter.dart';
import '../theme/theme.dart';
import '../utils/format.dart';
import 'buttons.dart';
import 'calendar.dart';
import 'feedback.dart';
import 'fit_text.dart';

// Days ------------------------------------------------------------------------

/// Asks for a day, on the calendar the rest of the app uses. Null when closed.
Future<DateTime?> pickDay(
  BuildContext context, {
  required String title,
  required DateTime value,
  DateTime? first,
  DateTime? last,
  bool schoolDaysOnly = false,
}) => showSheet<DateTime>(
  context,
  title: title,
  builder: (context) => _DayPicker(
    value: value,
    first: first,
    last: last,
    schoolDaysOnly: schoolDaysOnly,
  ),
);

class _DayPicker extends StatefulWidget {
  const _DayPicker({
    required this.value,
    required this.first,
    required this.last,
    required this.schoolDaysOnly,
  });

  final DateTime value;
  final DateTime? first;
  final DateTime? last;
  final bool schoolDaysOnly;

  @override
  State<_DayPicker> createState() => _DayPickerState();
}

class _DayPickerState extends State<_DayPicker> {
  late DateTime _month = widget.value;

  bool _open(DateTime day) {
    final first = widget.first, last = widget.last;
    if (first != null && daysBetween(first, day) < 0) return false;
    if (last != null && daysBetween(last, day) > 0) return false;
    return !widget.schoolDaysOnly || day.weekday <= DateTime.friday;
  }

  @override
  Widget build(BuildContext context) {
    final now = context.fmt.now;
    // Tall enough for the longest month, so the arrows stay under the finger.
    return ConstrainedBox(
      constraints: const BoxConstraints(minHeight: 354),
      child: MonthGrid(
        month: _month,
        first: widget.first,
        last: widget.last,
        onMonth: (m) => setState(() => _month = m),
        day: (context, day) {
          final open = _open(day);
          return Opacity(
            opacity: open ? 1 : .42,
            child: MonthDay(
              day,
              today: sameDay(day, now),
              selected: sameDay(day, widget.value),
              quiet: !open,
              label: open ? null : 'not possible',
              onTap: open ? () => Navigator.pop(context, day) : null,
            ),
          );
        },
      ),
    );
  }
}

// Times -----------------------------------------------------------------------

/// Asks for a time, by moving the sun through a day. Given and returned in
/// minutes after midnight. Null when closed.
Future<int?> pickTime(
  BuildContext context, {
  required String title,
  required int value,
}) => showSheet<int>(
  context,
  title: title,
  builder: (context) => _TimePicker(value),
);

class _TimePicker extends StatefulWidget {
  const _TimePicker(this.value);

  final int value;

  @override
  State<_TimePicker> createState() => _TimePickerState();
}

class _TimePickerState extends State<_TimePicker>
    with SingleTickerProviderStateMixin {
  static const _step = 5;

  late int _minute = widget.value.clamp(TimeSky.from, TimeSky.to);

  /// The minute the sun is at. It rises to its place, then follows [_minute].
  late final _sun = AnimationController(
    vsync: this,
    lowerBound: TimeSky.from.toDouble(),
    upperBound: TimeSky.to.toDouble(),
  );

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_sun.isDismissed) _follow(const Duration(milliseconds: 900));
  }

  @override
  void dispose() {
    _sun.dispose();
    super.dispose();
  }

  void _follow(Duration time) {
    if (context.calm) {
      _sun.value = _minute.toDouble();
    } else {
      _sun.animateTo(_minute.toDouble(), duration: time, curve: Motion.enter);
    }
  }

  void _set(num minute, {bool dragging = false}) {
    final next = ((minute / _step).round() * _step).clamp(
      TimeSky.from,
      TimeSky.to,
    );
    if (dragging) _sun.value = minute.toDouble();
    if (next == _minute) return;
    if (next ~/ 15 != _minute ~/ 15) Haptic.tick(context);
    setState(() => _minute = next);
    if (!dragging) _follow(Motion.base);
  }

  @override
  Widget build(BuildContext context) {
    final p = context.colors;
    final fmt = context.fmt;
    Widget nudge(IconData icon, String label, int by) => RoundButton(
      icon: icon,
      label: label,
      background: p.surface,
      onTap: _minute + by < TimeSky.from || _minute + by > TimeSky.to
          ? null
          : () => _set(_minute + by),
    );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            nudge(Symbols.remove_rounded, 'Five minutes earlier', -_step),
            Expanded(
              child: Center(
                child: FitText(
                  fmt.minute(_minute),
                  smallest: .5,
                  style: context.type.figure,
                ),
              ),
            ),
            nudge(Symbols.add_rounded, 'Five minutes later', _step),
          ],
        ),
        const SizedBox(height: 14),
        Semantics(
          slider: true,
          label: 'Time',
          value: fmt.minute(_minute),
          increasedValue: fmt.minute(math.min(_minute + _step, TimeSky.to)),
          decreasedValue: fmt.minute(math.max(_minute - _step, TimeSky.from)),
          onIncrease: () => _set(_minute + _step),
          onDecrease: () => _set(_minute - _step),
          child: SizedBox(
            height: 196,
            child: LayoutBuilder(
              builder: (context, box) {
                num at(Offset o) => TimeSky.minuteAt(o.dx, box.maxWidth);
                return GestureDetector(
                  behavior: HitTestBehavior.opaque,
                  onTapUp: (d) => _set(at(d.localPosition)),
                  onHorizontalDragStart: (d) =>
                      _set(at(d.localPosition), dragging: true),
                  onHorizontalDragUpdate: (d) =>
                      _set(at(d.localPosition), dragging: true),
                  onHorizontalDragEnd: (_) => _follow(Motion.quick),
                  child: TimeSky(_sun),
                );
              },
            ),
          ),
        ),
        const SizedBox(height: 18),
        AppButton(
          'Choose ${fmt.minute(_minute)}',
          wide: true,
          onPressed: () => Navigator.pop(context, _minute),
        ),
      ],
    );
  }
}

/// A day from early morning to late evening, with the sun, or later the moon,
/// at one minute of it. The hour marks are the same distance apart everywhere,
/// so the sun moves evenly under a finger.
class TimeSky extends StatelessWidget {
  const TimeSky(this.minute, {super.key});

  final Animation<double> minute;

  static const from = 7 * 60;
  static const to = 21 * 60;
  static const _side = 34.0;

  /// Where a minute lies across a scene [width] wide.
  static double xOf(num minute, double width) =>
      _side + (minute - from) / (to - from) * (width - _side * 2);

  /// The minute under a finger.
  static double minuteAt(double x, double width) =>
      (from + (x - _side) / (width - _side * 2) * (to - from)).clamp(
        from.toDouble(),
        to.toDouble(),
      );

  @override
  Widget build(BuildContext context) {
    final p = context.colors;
    final fmt = context.fmt;
    return ClipRRect(
      borderRadius: BorderRadius.circular(Corners.panel),
      child: CustomPaint(
        size: Size.infinite,
        painter: _TimeSkyPainter(
          minute,
          hill: p.hill,
          hillShade: p.hillShade,
          dark: p.isDark,
          label: context.type.caption.copyWith(
            color: Colors.white,
            fontWeight: FontWeight.w600,
          ),
          hours: [
            for (final h in const [8, 12, 16, 20])
              (
                h * 60,
                h == 12 ? 'Noon' : fmt.minute(h * 60).replaceAll(':00', ''),
              ),
          ],
        ),
      ),
    );
  }
}

class _TimeSkyPainter extends CustomPainter {
  _TimeSkyPainter(
    this.minute, {
    required this.hill,
    required this.hillShade,
    required this.dark,
    required this.label,
    required this.hours,
  }) : super(repaint: minute);

  final Animation<double> minute;
  final Color hill;
  final Color hillShade;
  final bool dark;
  final TextStyle label;
  final List<(int, String)> hours;

  static const _sunrise = 6 * 60 + 20;
  static const _sunset = 19 * 60;
  static const _ground = 48.0;

  static double _skyAt(double minute) =>
      (minute - _sunrise) / (_sunset - _sunrise);

  @override
  void paint(Canvas canvas, Size size) {
    final now = minute.value;
    final sky = SkyColors.at(_skyAt(now), dark: dark);
    final horizon = size.height - _ground;
    Offset at(double m) {
      final share = (m - TimeSky.from) / (TimeSky.to - TimeSky.from);
      return Offset(
        TimeSky.xOf(m, size.width),
        horizon - 24 - math.sin(math.pi * share) * (horizon - 62),
      );
    }

    final light = at(now);
    final scale = SkyPainter.scaleOf(size);
    final fill = Paint()..isAntiAlias = true;
    canvas.drawColor(sky.bands.last, BlendMode.src);
    for (var i = SkyPainter.rings.length - 1; i >= 0; i--) {
      canvas.drawCircle(
        light,
        scale * SkyPainter.rings[i],
        fill..color = sky.bands[i],
      );
    }
    _stars(canvas, size, sky);
    _track(canvas, sky, at, now);
    _light(canvas, light, sky);
    _hill(canvas, size, light);
  }

  void _stars(Canvas canvas, Size size, SkyColors sky) {
    if (sky.night == 0) return;
    final paint = Paint()
      ..color = Colors.white.withValues(alpha: sky.night * .7);
    for (var i = 0; i < 26; i++) {
      final x = (i * .618034 + .13) % 1 * size.width;
      final y = (i * .754877 + .07) % 1 * (size.height - _ground);
      canvas.drawCircle(Offset(x, y), i % 5 == 0 ? 1.6 : 1, paint);
    }
  }

  void _track(
    Canvas canvas,
    SkyColors sky,
    Offset Function(double) at,
    double now,
  ) {
    final dot = Paint();
    for (var m = TimeSky.from; m <= TimeSky.to; m += 30) {
      final hour = m % 60 == 0;
      dot.color = sky.ink.withValues(alpha: m <= now ? .6 : .26);
      canvas.drawCircle(at(m.toDouble()), hour ? 2.6 : 1.5, dot);
    }
  }

  void _light(Canvas canvas, Offset at, SkyColors sky) {
    final paint = Paint();
    if (sky.night < 1) canvas.drawCircle(at, 21, paint..color = sky.sun);
    if (sky.night == 0) return;
    canvas.drawCircle(
      at,
      19,
      paint..color = const Color(0xFFF6F1DC).withValues(alpha: sky.night),
    );
    paint.color = const Color(0xFFDCD5B8).withValues(alpha: sky.night);
    canvas
      ..drawCircle(at + const Offset(-6, -4), 4.2, paint)
      ..drawCircle(at + const Offset(6, 2), 2.9, paint)
      ..drawCircle(at + const Offset(-1.5, 8.5), 2.3, paint);
  }

  /// The hill, with the hours on it and a sundial whose shadow follows along.
  void _hill(Canvas canvas, Size size, Offset light) {
    final w = size.width;
    final top = size.height - _ground;
    final front = Path()
      ..moveTo(0, top + 9)
      ..quadraticBezierTo(w / 2, top - 9, w, top + 9)
      ..lineTo(w, size.height)
      ..lineTo(0, size.height)
      ..close();
    canvas.drawPath(front, Paint()..color = hill);
    final foot = Offset(w / 2, top + 1);
    final lean = (light.dx - foot.dx) / (w / 2);
    canvas
      ..save()
      ..clipPath(front)
      ..drawPath(
        Path()
          ..moveTo(foot.dx - 9, foot.dy)
          ..lineTo(foot.dx + 9, foot.dy)
          ..lineTo(foot.dx - lean * w * .5, size.height - 6)
          ..close(),
        Paint()..color = hillShade,
      )
      ..restore()
      ..drawPath(
        Path()
          ..moveTo(foot.dx - 9, foot.dy)
          ..lineTo(foot.dx + 9, foot.dy)
          ..lineTo(foot.dx + 9, foot.dy - 16)
          ..close(),
        Paint()..color = Colors.white,
      );
    for (final (minute, text) in hours) {
      final words = TextPainter(
        text: TextSpan(text: text, style: label),
        textDirection: TextDirection.ltr,
      )..layout();
      words
        ..paint(
          canvas,
          Offset(
            TimeSky.xOf(minute, w) - words.width / 2,
            size.height - words.height - 9,
          ),
        )
        ..dispose();
    }
  }

  @override
  bool shouldRepaint(_TimeSkyPainter old) =>
      old.minute != minute || old.hill != hill || old.dark != dark;
}
