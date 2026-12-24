import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../../core/core.dart';
import '../../data/data.dart';
import 'helpers.dart';
import 'register_sheet.dart';

/// One student at their desk, seen from above and facing the board.
///
/// Every mark changes more than a colour: a late student's desk stands askew,
/// an absent one leaves an empty place, and all but "present" say the word.
class RegisterSeat extends StatelessWidget {
  const RegisterSeat({
    super.key,
    required this.student,
    required this.name,
    required this.mark,
    required this.ticked,
    required this.onTap,
    required this.onHold,
    this.note,
    this.hop,
  });

  final Student student;

  /// The name on the desk, short enough to fit.
  final String name;
  final AttendanceMark mark;

  /// Whether a present student wears their tick yet.
  final bool ticked;
  final VoidCallback onTap;
  final VoidCallback onHold;

  /// When they came in, or where they have gone.
  final SeatNote? note;

  /// How far this seat is through the wave, 0 to 1. Null when none is passing.
  final double? hop;

  static const _desk = 34.0;
  static const _avatar = 42.0;

  /// Desk text stops growing here. Past it, the rows take over.
  static const maxTextScale = 1.3;

  static double height(BuildContext context) =>
      84 + (_textScale(context) - 1) * 24;

  static double _textScale(BuildContext context) =>
      MediaQuery.textScalerOf(context).scale(1).clamp(1, maxTextScale);

  @override
  Widget build(BuildContext context) {
    final p = context.colors;
    final duration = context.motion(Motion.slow);
    final desk = _desk + (_textScale(context) - 1) * 24;
    final present = mark == AttendanceMark.present;
    final gone = note?.gone ?? false;
    final here = (present || mark == AttendanceMark.late) && !gone;
    final fill = switch (mark) {
      AttendanceMark.present => p.raised,
      AttendanceMark.late => p.tint(p.warn, .24),
      AttendanceMark.absent => p.tint(p.bad, .1),
      AttendanceMark.excused => p.raised.withValues(alpha: .4),
    };
    final t = hop ?? 1;
    // Up and down once as the wave passes.
    final lift = math.sin(t * math.pi) * 9;
    final pop = Motion.pop.transform(((t - .25) / .75).clamp(0, 1));

    return Pressable(
      onTap: onTap,
      onLongPress: onHold,
      label: [
        student.name,
        markWord(mark).toLowerCase(),
        ?note?.full,
        if (present && !ticked) 'not ticked yet',
      ].join(', '),
      excludeChildSemantics: true,
      dip: .93,
      radius: 12,
      child: Transform.translate(
        offset: Offset(0, -lift),
        child: AnimatedRotation(
          turns: mark == AttendanceMark.late ? -.018 : 0,
          duration: duration,
          curve: Motion.pop,
          child: SizedBox(
            height: height(context),
            child: Stack(
              alignment: Alignment.topCenter,
              clipBehavior: Clip.none,
              children: [
                Positioned(
                  left: 0,
                  right: 0,
                  top: 0,
                  height: desk,
                  child: AnimatedContainer(
                    duration: duration,
                    curve: Motion.enter,
                    padding: const EdgeInsets.fromLTRB(3, 0, 3, 6),
                    alignment: Alignment.center,
                    decoration: BoxDecoration(
                      color: fill,
                      borderRadius: BorderRadius.circular(9),
                      border: Border.all(
                        color: mark == AttendanceMark.late ? p.warn : p.line,
                        width: 1.2,
                      ),
                    ),
                    // A name cut short could be anyone, so a long one shrinks.
                    child: FittedBox(
                      fit: BoxFit.scaleDown,
                      child: Text(
                        name,
                        textScaler: TextScaler.linear(_textScale(context)),
                        style: context.type.label.copyWith(
                          fontSize: 13.5,
                          height: 1.1,
                          color: here ? p.ink : p.inkFaint,
                        ),
                      ),
                    ),
                  ),
                ),
                Positioned(
                  top: desk - 8,
                  child: _Chair(
                    empty: !here,
                    late: mark == AttendanceMark.late,
                    child: Avatar(student, size: _avatar),
                  ),
                ),
                Positioned(
                  // A tick sits on the shoulder and a word under the chin, so
                  // neither covers the initials.
                  top: desk - 8 + _avatar - (present && note == null ? 18 : 9),
                  child: Transform.translate(
                    offset: Offset(present && note == null ? 16 : 0, 0),
                    child: Transform.scale(
                      scale: hop == null ? 1 : pop,
                      child: MarkBadge(
                        present && !ticked && note == null ? null : mark,
                        words: note?.short,
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// The student in their chair, or the empty chair pushed under the desk.
class _Chair extends StatelessWidget {
  const _Chair({required this.empty, required this.late, required this.child});

  final bool empty;
  final bool late;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final p = context.colors;
    final duration = context.motion(Motion.slow);
    return AnimatedSlide(
      duration: duration,
      curve: Motion.enter,
      // Someone who has just come in is not quite sitting yet.
      offset: late ? const Offset(.12, .06) : Offset.zero,
      child: CustomPaint(
        painter: _ChairPainter(p.isDark ? p.inkFaint : p.hillShade, empty),
        child: AnimatedScale(
          duration: duration,
          curve: Motion.enter,
          scale: empty ? .86 : 1,
          child: AnimatedOpacity(
            duration: duration,
            opacity: empty ? .26 : 1,
            child: child,
          ),
        ),
      ),
    );
  }
}

class _ChairPainter extends CustomPainter {
  const _ChairPainter(this.color, this.empty);

  final Color color;
  final bool empty;

  @override
  void paint(Canvas canvas, Size size) {
    final rect = (Offset.zero & size).inflate(3.4);
    canvas.drawArc(
      rect,
      math.pi * .14,
      math.pi * .72,
      false,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 3
        ..strokeCap = StrokeCap.round
        ..color = color.withValues(alpha: empty ? .22 : .5),
    );
  }

  @override
  bool shouldRepaint(_ChairPainter old) =>
      old.color != color || old.empty != empty;
}

/// The small sign for a mark: a tick for present, a word for the rest. It pops
/// in whenever the mark changes. Null shows nothing.
class MarkBadge extends StatelessWidget {
  const MarkBadge(this.mark, {super.key, this.words});

  final AttendanceMark? mark;

  /// Says more than the mark alone, such as `Late 9:02`.
  final String? words;

  @override
  Widget build(BuildContext context) => AnimatedSwitcher(
    duration: context.motion(Motion.slow),
    reverseDuration: context.motion(Motion.quick),
    switchInCurve: Motion.pop,
    switchOutCurve: Motion.exit,
    transitionBuilder: (child, animation) =>
        ScaleTransition(scale: animation, child: child),
    child: KeyedSubtree(key: ValueKey((mark, words)), child: _sign(context)),
  );

  Widget _sign(BuildContext context) {
    final p = context.colors;
    final mark = this.mark;
    if (mark == null) return const SizedBox(width: 22, height: 22);
    final tick = mark == AttendanceMark.present && words == null;
    final (fill, ink) = mark == AttendanceMark.present && !tick
        ? (p.ink, p.canvas)
        : markColors(mark, p);
    return Container(
      height: 22,
      width: tick ? 22 : null,
      alignment: tick ? Alignment.center : null,
      padding: tick
          ? null
          : EdgeInsetsDirectional.fromSTEB(words == null ? 5 : 7, 0, 7, 0),
      decoration: BoxDecoration(
        color: fill,
        borderRadius: BorderRadius.circular(99),
        border: Border.all(
          color: p.surface,
          width: 2,
          strokeAlign: BorderSide.strokeAlignOutside,
        ),
      ),
      child: tick
          ? Icon(Symbols.check_rounded, size: 16, weight: 800, color: ink)
          : Row(
              mainAxisSize: MainAxisSize.min,
              spacing: 3,
              children: [
                if (words == null)
                  Icon(mark.icon, size: 14, fill: 1, color: ink),
                Text(
                  words ?? mark.label,
                  textScaler: TextScaler.noScaling,
                  style: context.type.label.copyWith(
                    fontSize: 12,
                    height: 1,
                    color: ink,
                  ),
                ),
              ],
            ),
    );
  }
}
