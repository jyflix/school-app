import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../../core/core.dart';
import '../../data/data.dart';
import 'marking_tools.dart';
import 'paper_look.dart';
import 'paper_pile.dart';
import 'pen_moves.dart';
import 'sheet.dart';
import 'sheet_layout.dart';

/// A student's page under the red pen: somewhere to draw, the score so far and
/// room for a comment, laid out the way the student will see it.
class MarkingSheet extends StatefulWidget {
  const MarkingSheet({
    super.key,
    required this.work,
    required this.name,
    required this.points,
    required this.strokes,
    required this.onStrokes,
    required this.tool,
    required this.score,
    required this.refused,
    required this.comment,
    required this.commentFocus,
  });

  final Submission work;
  final String name;
  final int points;
  final List<PenStroke> strokes;
  final ValueChanged<List<PenStroke>> onStrokes;
  final MarkTool tool;

  /// Null until one is given.
  final double? score;

  /// Counts the times it was sent back without a score.
  final int refused;
  final TextEditingController comment;
  final FocusNode commentFocus;

  @override
  State<MarkingSheet> createState() => _MarkingSheetState();
}

class _MarkingSheetState extends State<MarkingSheet> {
  /// The tick that is being drawn just now.
  PenStroke? _fresh;

  void _stamp(Offset at, double width) {
    final tick = tickAt(at.dx / width, at.dy / width);
    Haptic.tap(context);
    if (!context.calm) setState(() => _fresh = tick);
    widget.onStrokes([...widget.strokes, tick]);
  }

  @override
  Widget build(BuildContext context) {
    final work = widget.work;
    final fresh = _fresh;
    final drawing = fresh != null && widget.strokes.lastOrNull == fresh;
    return Sheet(
      name: widget.name,
      date: context.fmt.shortDate(work.submittedAt!),
      foot: _Foot(
        score: widget.score,
        points: widget.points,
        refused: widget.refused,
        comment: widget.comment,
        focus: widget.commentFocus,
        hint: 'Write to ${widget.name.split(' ').first}',
      ),
      child: LayoutBuilder(
        builder: (context, box) {
          final width = box.maxWidth;
          final ink = 3.2 * Sheet.unit(width);
          return Stack(
            children: [
              GestureDetector(
                behavior: HitTestBehavior.opaque,
                excludeFromSemantics: true,
                onTapUp: widget.tool == MarkTool.tick
                    ? (d) => _stamp(d.localPosition, width)
                    : null,
                child: PenPad(
                  strokes: drawing
                      ? widget.strokes.sublist(0, widget.strokes.length - 1)
                      : widget.strokes,
                  onChanged: widget.onStrokes,
                  enabled: widget.tool == MarkTool.pen,
                  width: ink,
                  label: 'Red pen on the page',
                  child: SheetBuilder(
                    text: work.text,
                    photo: work.photo != null,
                    builder: (context, layout) => SheetPage(
                      layout,
                      photo: work.photo,
                      who: widget.name,
                    ),
                  ),
                ),
              ),
              if (drawing)
                Positioned.fill(
                  child: FreshStroke(
                    fresh,
                    key: ObjectKey(fresh),
                    width: ink,
                    onDone: () => setState(() => _fresh = null),
                  ),
                ),
            ],
          );
        },
      ),
    );
  }
}

/// Below the line at the bottom of the page, in the teacher's own hand.
class _Foot extends StatelessWidget {
  const _Foot({
    required this.score,
    required this.points,
    required this.refused,
    required this.comment,
    required this.focus,
    required this.hint,
  });

  final double? score;
  final int points;
  final int refused;
  final TextEditingController comment;
  final FocusNode focus;
  final String hint;

  @override
  Widget build(BuildContext context) {
    final p = context.colors;
    final look = PaperLook.of(context);
    final writing = context.type.pen.copyWith(fontSize: 21, height: 1.32);
    return LayoutBuilder(
      builder: (context, box) {
        final unit = Sheet.unit(box.maxWidth);
        return Container(
          decoration: BoxDecoration(
            border: Border(top: BorderSide(color: look.margin, width: 1.2)),
          ),
          padding: EdgeInsets.fromLTRB(
            SheetLayout.left * unit,
            14,
            SheetLayout.right * unit,
            16,
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Transform.translate(
                offset: const Offset(-2, 0),
                child: Shake(
                  trigger: refused,
                  child: _LiveScore(score: score, points: points),
                ),
              ),
              const SizedBox(height: 8),
              MediaQuery.withClampedTextScaling(
                maxScaleFactor: 1.6,
                child: TextField(
                  controller: comment,
                  focusNode: focus,
                  style: writing,
                  minLines: 2,
                  maxLines: null,
                  maxLength: 400,
                  keyboardType: TextInputType.text,
                  textInputAction: TextInputAction.done,
                  textCapitalization: TextCapitalization.sentences,
                  cursorColor: p.pen,
                  scrollPadding: const EdgeInsets.fromLTRB(20, 60, 20, 40),
                  decoration: InputDecoration(
                    hintText: hint,
                    hintStyle: writing.copyWith(
                      color: p.pen.withValues(alpha: .5),
                    ),
                    counterText: '',
                    isCollapsed: true,
                    filled: false,
                    contentPadding: EdgeInsets.zero,
                    border: InputBorder.none,
                    enabledBorder: InputBorder.none,
                    focusedBorder: InputBorder.none,
                  ),
                ),
              ),
            ],
          ),
        );
      },
    );
  }
}

/// The score as it will be written, with the ring closing once there is one.
class _LiveScore extends StatelessWidget {
  const _LiveScore({required this.score, required this.points});

  final double? score;
  final int points;

  @override
  Widget build(BuildContext context) {
    final p = context.colors;
    final given = score != null;
    final ink = given ? p.pen : p.pen.withValues(alpha: .5);
    return MediaQuery.withClampedTextScaling(
      maxScaleFactor: 1.3,
      child: Semantics(
        label: given
            ? '${Fmt.score(score!)} out of $points'
            : 'No score yet, out of $points',
        excludeSemantics: true,
        child: TweenAnimationBuilder<double>(
          tween: Tween(end: given ? 1 : 0),
          duration: context.motion(Motion.slow),
          curve: Curves.easeInOutSine,
          builder: (context, t, child) => CustomPaint(
            foregroundPainter: _RingPainter(t, p.pen),
            child: child,
          ),
          child: Padding(
            padding: const EdgeInsets.fromLTRB(16, 7, 16, 2),
            child: Text.rich(
              TextSpan(
                style: context.type.pen.copyWith(
                  fontSize: 42,
                  height: 1,
                  color: ink,
                ),
                children: [
                  // A gap to fill in, the way it is printed on a test.
                  TextSpan(text: given ? Fmt.score(score!) : '__'),
                  TextSpan(
                    text: '/$points',
                    style: const TextStyle(fontSize: 27),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _RingPainter extends CustomPainter {
  const _RingPainter(this.t, this.color);

  final double t;
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    if (t <= 0) return;
    final metric = ringPath(Offset.zero & size).computeMetrics().first;
    canvas.drawPath(
      metric.extractPath(0, metric.length * t),
      Paint()
        ..color = color
        ..style = PaintingStyle.stroke
        ..strokeWidth = 3.2
        ..strokeCap = StrokeCap.round
        ..strokeJoin = StrokeJoin.round,
    );
  }

  @override
  bool shouldRepaint(_RingPainter old) => old.t != t || old.color != color;
}

/// The pages still to come, under the one being marked. As that one leaves,
/// the next comes up from the stack and straightens out.
class RisingPage extends StatelessWidget {
  const RisingPage({
    super.key,
    required this.index,
    required this.waiting,
    required this.rise,
    required this.child,
  });

  /// The number of this page, from 0.
  final int index;

  /// How many are still under it.
  final int waiting;

  /// From 0, lying on the stack, to 1, on the desk.
  final Animation<double> rise;
  final Widget child;

  @override
  Widget build(BuildContext context) => AnimatedBuilder(
    animation: rise,
    child: child,
    builder: (context, child) {
      final up = rise.value;
      final (:angle, :offset) = _lie(index, 1 - up);
      return CustomPaint(
        painter: _StackPainter(
          index: index,
          waiting: math.min(waiting, 3),
          up: up,
          look: PaperLook.of(context),
        ),
        child: up == 1
            ? child
            : Transform.translate(
                offset: offset,
                child: Transform.rotate(angle: angle, child: child),
              ),
      );
    },
  );
}

/// How a whole page lies, this many places down the stack.
({double angle, Offset offset}) _lie(int index, double depth) {
  final (:angle, :shift) = lieOf(index);
  final part = depth.clamp(0.0, 1.0);
  return (
    angle: angle * .2 * part,
    offset: Offset(shift.dx * 90 * part, depth * 5),
  );
}

class _StackPainter extends CustomPainter {
  const _StackPainter({
    required this.index,
    required this.waiting,
    required this.up,
    required this.look,
  });

  final int index;
  final int waiting;
  final double up;
  final PaperLook look;

  @override
  void paint(Canvas canvas, Size size) {
    final width = math.min(size.width, Sheet.maxWidth);
    final sheet = Rect.fromCenter(
      center: Offset.zero,
      width: width,
      height: size.height,
    );
    for (var i = waiting; i > 0; i--) {
      final (:angle, :offset) = _lie(index + i, i + 1 - up);
      final center = size.center(offset);
      canvas
        ..save()
        ..translate(center.dx, center.dy)
        ..rotate(angle)
        ..drawRect(sheet, Paint()..color = look.face)
        ..drawRect(
          sheet.deflate(.5),
          Paint()
            ..color = look.edge
            ..style = PaintingStyle.stroke,
        )
        ..restore();
    }
  }

  @override
  bool shouldRepaint(_StackPainter old) =>
      old.up != up ||
      old.index != index ||
      old.waiting != waiting ||
      old.look != look;
}
