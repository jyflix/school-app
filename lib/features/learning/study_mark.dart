import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../../core/core.dart';

/// The three kinds of thing there are to study from.
enum StudyKind { quiz, cards, note }

/// Ink that reads on a solid subject colour.
Color onSubject(Color fill) =>
    fill.computeLuminance() > .34 ? const Color(0xFF14171F) : Colors.white;

/// A quiz paper, a fan of cards or a page of notes, drawn in its subject's
/// colour so lists show what each thing is before it is read.
class StudyMark extends StatelessWidget {
  const StudyMark(
    this.kind,
    this.subjectId, {
    super.key,
    this.size = 46,
    this.onHill = false,
    this.quiet = false,
  });

  final StudyKind kind;
  final String subjectId;
  final double size;

  /// Drawn on white paper, to stand out against the hill.
  final bool onHill;

  /// For something that is already finished.
  final bool quiet;

  @override
  Widget build(BuildContext context) {
    final p = context.colors;
    final look = SubjectLook.of(subjectId);
    final fill = onHill
        ? const Color(0xFFFDFCF8)
        : quiet
        ? p.tint(look.color, .16)
        : look.color;
    final ink = onHill || quiet ? look.color : onSubject(look.color);
    return ExcludeSemantics(
      child: SizedBox.square(
        dimension: size,
        child: kind == StudyKind.cards
            ? _Fan(look.icon, fill: fill, ink: ink, solid: !onHill)
            : CustomPaint(
                painter: _SheetPainter(
                  kind: kind,
                  paper: fill,
                  ink: ink,
                  line: onHill
                      ? const Color(0xFFC9CEDB)
                      : ink.withValues(alpha: quiet ? .5 : .62),
                ),
              ),
      ),
    );
  }
}

/// Three cards held in a fan, the subject on the front one.
class _Fan extends StatelessWidget {
  const _Fan(
    this.icon, {
    required this.fill,
    required this.ink,
    required this.solid,
  });

  final IconData icon;
  final Color fill;
  final Color ink;
  final bool solid;

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, box) {
      final s = box.biggest.shortestSide;
      Widget card(double angle, double strength, [Widget? face]) =>
          Transform.rotate(
            angle: angle,
            alignment: const Alignment(0, 1.5),
            child: Container(
              width: s * .56,
              height: s * .76,
              alignment: Alignment.center,
              decoration: BoxDecoration(
                color: solid
                    ? fill.withValues(alpha: strength)
                    : Color.lerp(const Color(0xFFB9C2DA), fill, strength),
                borderRadius: BorderRadius.circular(s * .12),
              ),
              child: face,
            ),
          );
      return Stack(
        alignment: Alignment.center,
        children: [
          card(-.3, solid ? .38 : 0),
          card(-.09, solid ? .62 : .5),
          card(.13, 1, Icon(icon, size: s * .36, color: ink, fill: 1)),
        ],
      );
    },
  );
}

class _SheetPainter extends CustomPainter {
  const _SheetPainter({
    required this.kind,
    required this.paper,
    required this.ink,
    required this.line,
  });

  final StudyKind kind;
  final Color paper;

  /// Headings, circles and ticks.
  final Color ink;

  /// Lines of writing.
  final Color line;

  @override
  void paint(Canvas canvas, Size size) {
    final s = size.shortestSide;
    final w = s * .74;
    final h = s * .94;
    canvas
      ..save()
      ..translate((size.width - w) / 2, (size.height - h) / 2);
    kind == StudyKind.quiz ? _quiz(canvas, w, h) : _note(canvas, w, h);
    canvas.restore();
  }

  Paint _stroke(Color color, double width) => Paint()
    ..color = color
    ..style = PaintingStyle.stroke
    ..strokeWidth = width
    ..strokeCap = StrokeCap.round
    ..strokeJoin = StrokeJoin.round;

  /// Three questions, the middle one answered.
  void _quiz(Canvas canvas, double w, double h) {
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromLTWH(0, 0, w, h),
        Radius.circular(w * .15),
      ),
      Paint()..color = paper,
    );
    canvas.drawLine(
      Offset(w * .2, h * .19),
      Offset(w * .62, h * .19),
      _stroke(ink, h * .07),
    );
    for (var i = 0; i < 3; i++) {
      final y = h * (.42 + i * .195);
      final at = Offset(w * .25, y);
      final r = w * .088;
      final answered = i == 1;
      canvas
        ..drawCircle(
          at,
          r,
          answered ? (Paint()..color = ink) : _stroke(ink, w * .045),
        )
        ..drawLine(
          Offset(w * .46, y),
          Offset(w * (i == 2 ? .7 : .8), y),
          _stroke(line, h * .05),
        );
      if (!answered) continue;
      canvas.drawPath(
        Path()
          ..moveTo(at.dx - r * .42, at.dy + r * .06)
          ..lineTo(at.dx - r * .08, at.dy + r * .4)
          ..lineTo(at.dx + r * .46, at.dy - r * .32),
        _stroke(paper, w * .04),
      );
    }
  }

  /// A ruled page with a turned corner.
  void _note(Canvas canvas, double w, double h) {
    final r = Radius.circular(w * .15);
    final fold = w * .3;
    canvas
      ..drawPath(
        Path()
          ..moveTo(w * .15, 0)
          ..lineTo(w - fold, 0)
          ..lineTo(w, fold)
          ..lineTo(w, h - w * .15)
          ..arcToPoint(Offset(w - w * .15, h), radius: r)
          ..lineTo(w * .15, h)
          ..arcToPoint(Offset(0, h - w * .15), radius: r)
          ..lineTo(0, w * .15)
          ..arcToPoint(Offset(w * .15, 0), radius: r)
          ..close(),
        Paint()..color = paper,
      )
      ..drawPath(
        Path()
          ..moveTo(w - fold, 0)
          ..lineTo(w - fold, fold - w * .08)
          ..arcToPoint(
            Offset(w - fold + w * .08, fold),
            radius: Radius.circular(w * .08),
            clockwise: false,
          )
          ..lineTo(w, fold)
          ..close(),
        Paint()..color = Color.lerp(paper, ink, .34)!,
      )
      ..drawLine(
        Offset(w * .2, h * .24),
        Offset(w * .5, h * .24),
        _stroke(ink, h * .07),
      );
    const ends = [.8, .72, .8, .52];
    for (final (i, end) in ends.indexed) {
      final y = h * (.44 + i * .142);
      canvas.drawLine(
        Offset(w * .2, y),
        Offset(w * end, y),
        _stroke(line, h * .046),
      );
    }
  }

  @override
  bool shouldRepaint(_SheetPainter old) =>
      old.kind != kind ||
      old.paper != paper ||
      old.ink != ink ||
      old.line != line;
}

/// One circle per question, like the bubbles on an answer sheet.
///
/// Give [results] to fill them in: a tick for right, a cross for wrong.
class AnswerDots extends StatelessWidget {
  const AnswerDots({
    super.key,
    required this.count,
    this.results = const [],
    this.size = 28,
    this.alignment = WrapAlignment.start,
  });

  final int count;
  final List<bool> results;
  final double size;
  final WrapAlignment alignment;

  @override
  Widget build(BuildContext context) {
    final right = results.where((r) => r).length;
    return Semantics(
      label: results.isEmpty
          ? Fmt.count(count, 'question')
          : '$right of $count right',
      excludeSemantics: true,
      child: Wrap(
        alignment: alignment,
        spacing: size * .26,
        runSpacing: size * .26,
        children: [
          for (var i = 0; i < count; i++)
            AnswerDot(
              number: i + 1,
              right: i < results.length ? results[i] : null,
              size: size,
            ),
        ],
      ),
    );
  }
}

/// A numbered circle that fills in once its question is answered.
class AnswerDot extends StatelessWidget {
  const AnswerDot({
    super.key,
    required this.number,
    required this.right,
    this.size = 28,
    this.animated = false,
  });

  final int number;

  /// Null until the question is answered.
  final bool? right;
  final double size;

  /// Turns over like a coin when [right] arrives.
  final bool animated;

  @override
  Widget build(BuildContext context) {
    final p = context.colors;
    final empty = Container(
      width: size,
      height: size,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        border: Border.all(
          color: p.inkFaint.withValues(alpha: .55),
          width: math.max(1.4, size * .055),
        ),
      ),
      child: Text(
        '$number',
        textScaler: TextScaler.noScaling,
        style: context.type.number.copyWith(
          fontSize: size * .46,
          height: 1.1,
          color: p.inkFaint,
        ),
      ),
    );
    final good = right ?? false;
    final filled = Container(
      width: size,
      height: size,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        color: good ? p.goodText : null,
        border: good
            ? null
            : Border.all(color: p.badText, width: math.max(1.4, size * .06)),
      ),
      child: Icon(
        good ? Symbols.check_rounded : Symbols.close_rounded,
        size: size * .68,
        weight: 700,
        color: good ? p.canvas : p.badText,
      ),
    );
    if (!animated) return right == null ? empty : filled;
    return Flip(
      flipped: right != null,
      duration: const Duration(milliseconds: 380),
      front: empty,
      back: filled,
    );
  }
}
