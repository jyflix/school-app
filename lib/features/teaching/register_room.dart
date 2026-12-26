import 'package:material_ui/material_ui.dart';

import '../../core/core.dart';
import '../../data/data.dart';
import 'helpers.dart';
import 'register_seat.dart';
import 'register_sheet.dart';

/// The wave that ticks a class from the front of the room to the back.
///
/// It spreads from where the teacher stands, so the middle of each row goes
/// first.
/// The seats and the crest on the floor both read their place from here, which
/// is what keeps them together.
abstract final class SeatWave {
  /// How far the sides run behind the middle, as a share of the room.
  static const _lag = .16;

  /// The share of the run in which the crest crosses the room. The rest is for
  /// the back row to settle.
  static const _crossing = .62;

  static Duration duration(int rows) =>
      Duration(milliseconds: 560 + rows * 130);

  /// How deep the crest is at [t], 0 at the front and 1 at the back, for a
  /// place [side] of the middle. The seats are between -1 and 1, and on a wide
  /// screen the floor goes on past them.
  static double crest(double t, double side) {
    final far = side.abs();
    // Straight on past the seats. A curve would fall too far behind.
    final behind = far <= 1 ? far * far : 2 * far - 1;
    return t / _crossing * (1 + _lag) - behind * _lag;
  }

  /// How far one seat is through its hop.
  static double hop(double t, {required double depth, required double side}) {
    final arrives = (depth + side * side * _lag) / (1 + _lag) * _crossing;
    return ((t - arrives) / (1 - _crossing)).clamp(0.0, 1.0);
  }
}

/// The class at their desks, in pairs either side of an aisle.
class RegisterRoom extends StatelessWidget {
  const RegisterRoom({
    super.key,
    required this.sheet,
    required this.wave,
    required this.rippling,
    required this.onTap,
    required this.onHold,
  });

  final RegisterSheet sheet;
  final Animation<double> wave;

  /// The students the wave is ticking.
  final Set<String> rippling;
  final ValueChanged<Student> onTap;
  final ValueChanged<Student> onHold;

  static const _aisle = 20.0;
  static const _gap = 8.0;
  static const _rowGap = 10.0;

  static int columns(double width) => width >= 520 ? 6 : 4;

  static int rows(int students, double width) =>
      (students / columns(width)).ceil();

  /// Whether first names fit on the desks. Where they do not, rows are better.
  static bool fits(double width, double textScale) {
    final across = columns(width);
    final gaps = _gap * across / 2 + _aisle * (across / 2 - 1);
    return textScale <= RegisterSeat.maxTextScale &&
        (width - gaps) / across / textScale >= 56;
  }

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, box) {
      final students = sheet.students;
      final across = columns(box.maxWidth);
      final deep = rows(students.length, box.maxWidth);
      final names = firstNames(students);
      return CustomPaint(
        painter: _CrestPainter(
          wave,
          on: rippling.isNotEmpty,
          front: context.colors.accent,
          over: PageFrame.margin(context),
        ),
        child: Column(
          children: [
            for (var r = 0; r < deep; r++)
              Reveal(
                order: r + 2,
                child: Padding(
                  padding: const EdgeInsets.only(bottom: _rowGap),
                  child: Row(
                    children: [
                      for (var c = 0; c < across; c++) ...[
                        if (c > 0) SizedBox(width: c.isEven ? _aisle : _gap),
                        Expanded(
                          child: r * across + c < students.length
                              ? _seat(
                                  students[r * across + c],
                                  names,
                                  depth: (r + .5) / deep,
                                  side: (c + .5) / across * 2 - 1,
                                )
                              : const SizedBox.shrink(),
                        ),
                      ],
                    ],
                  ),
                ),
              ),
          ],
        ),
      );
    },
  );

  Widget _seat(
    Student s,
    Map<String, String> names, {
    required double depth,
    required double side,
  }) {
    Widget seat(double? hop) => RegisterSeat(
      key: ValueKey(s.id),
      student: s,
      name: names[s.id]!,
      mark: sheet.marks[s.id]!,
      ticked: sheet.isTicked(s.id),
      note: sheet.noteFor(s.id),
      hop: hop,
      onTap: () => onTap(s),
      onHold: () => onHold(s),
    );
    if (!rippling.contains(s.id)) return seat(null);
    return AnimatedBuilder(
      animation: wave,
      builder: (context, _) =>
          seat(SeatWave.hop(wave.value, depth: depth, side: side)),
    );
  }
}

/// The wave itself, rolling over the floor under the desks.
class _CrestPainter extends CustomPainter {
  const _CrestPainter(
    this.wave, {
    required this.on,
    required this.front,
    required this.over,
  }) : super(repaint: wave);

  final Animation<double> wave;
  final bool on;
  final Color front;

  /// The floor on each side of the seats, out to the edge of the screen.
  final double over;

  @override
  void paint(Canvas canvas, Size size) {
    if (!on || wave.value == 0 || wave.value == 1) return;
    final half = size.width / 2;
    final reach = 1 + over / half;
    List<Offset> line(double behind) => [
      for (var i = -20; i <= 20; i++)
        Offset(
          half + i / 20 * reach * half,
          (SeatWave.crest(wave.value, i / 20 * reach) - behind) * size.height,
        ),
    ];
    // It may still be on its way into the far corners when the run is over.
    final ink = ((1 - wave.value) / .12).clamp(0.0, 1.0);
    // The floor goes on below the last row, so it sinks in there.
    final sink = Rect.fromLTRB(0, size.height - 44, 1, size.height + 4);
    Paint wash(double alpha) {
      final color = front.withValues(alpha: alpha * ink);
      return Paint()
        ..shader = LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [color, color.withValues(alpha: 0)],
        ).createShader(sink);
    }

    Path band(double from, double to) =>
        Path()..addPolygon([...line(from), ...line(to).reversed], true);
    canvas
      ..save()
      ..clipRect(Rect.fromLTRB(-over, -8, size.width + over, size.height + 4))
      ..drawPath(band(0, .34), wash(.1))
      ..drawPath(band(0, .16), wash(.13))
      ..drawPath(band(0, .04), wash(.3))
      ..restore();
  }

  @override
  bool shouldRepaint(_CrestPainter old) =>
      old.on != on || old.front != front || old.over != over;
}
