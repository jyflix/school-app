import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../../core/core.dart';
import '../../data/data.dart';
import 'paper_look.dart';
import 'pen_moves.dart';
import 'sheet.dart';
import 'sheet_layout.dart';

/// Marked work: the student's page with everything the teacher wrote on it.
///
/// The marks write themselves again: every pen stroke, then the score with a
/// ring round it, then the comment.
class MarkedSheet extends StatefulWidget {
  const MarkedSheet({
    super.key,
    required this.work,
    required this.points,
    required this.name,
    required this.date,
    required this.signature,
    this.play = true,
  });

  final Submission work;
  final int points;

  /// Whose work it is, and when it was handed in.
  final String name;
  final String date;

  /// Who marked it, and when.
  final String signature;

  /// Off shows everything at once.
  final bool play;

  @override
  State<MarkedSheet> createState() => _MarkedSheetState();
}

class _MarkedSheetState extends State<MarkedSheet>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller = AnimationController(vsync: this)
    ..addStatusListener((_) => setState(() {}));
  _Marks? _marks;
  bool _started = false;

  @override
  void dispose() {
    _controller.dispose();
    _marks?.dispose();
    super.dispose();
  }

  bool get _plays => widget.play && !context.calm;

  void _start() {
    _controller
      ..duration = Duration(milliseconds: _marks!.ms.round())
      ..forward(from: 0);
  }

  _Marks _layOut(BuildContext context, double width, double pageHeight) {
    final next = _Marks(
      work: widget.work,
      points: widget.points,
      signature: widget.signature,
      width: width,
      foot: SheetLayout.head * Sheet.unit(width) + pageHeight,
      scaler: MediaQuery.textScalerOf(context),
      type: context.type,
    );
    if (_marks?.isLike(next) ?? false) {
      next.dispose();
      return _marks!;
    }
    _marks?.dispose();
    _marks = next;
    if (!_started) {
      _started = true;
      if (_plays) {
        // The length of the replay is only known once it has been laid out.
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (mounted) _start();
        });
      }
    }
    return next;
  }

  @override
  Widget build(BuildContext context) {
    final p = context.colors;
    final look = PaperLook.of(context);
    final work = widget.work;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        LayoutBuilder(
          builder: (context, box) {
            final width = math.min(box.maxWidth, Sheet.maxWidth);
            return SheetBuilder(
              text: work.text,
              photo: work.photo != null,
              builder: (context, layout) {
                final marks = _layOut(
                  context,
                  width,
                  layout.height * Sheet.unit(width),
                );
                return Center(
                  heightFactor: 1,
                  child: SizedBox(
                    width: width,
                    child: RepaintBoundary(
                      child: CustomPaint(
                        foregroundPainter: _MarksPainter(
                          marks,
                          animation: _controller,
                          still: !_plays,
                          look: (ink: p.pen, cone: look.back, tip: look.ink),
                        ),
                        child: Sheet(
                          name: widget.name,
                          date: widget.date,
                          foot: Semantics(
                            label:
                                'Marked ${marks.spokenScore}. '
                                '${work.comment} ${widget.signature}',
                            child: Container(
                              height: marks.footHeight,
                              decoration: BoxDecoration(
                                border: Border(
                                  top: BorderSide(
                                    color: look.margin,
                                    width: 1.2,
                                  ),
                                ),
                              ),
                            ),
                          ),
                          child: SheetPage(
                            layout,
                            photo: work.photo,
                            who: widget.name,
                          ),
                        ),
                      ),
                    ),
                  ),
                );
              },
            );
          },
        ),
        if (_plays)
          Padding(
            padding: const EdgeInsets.only(top: 14),
            child: Align(
              alignment: AlignmentDirectional.centerStart,
              child: _controller.value < 1
                  ? AppButton(
                      'Skip to the end',
                      key: const ValueKey('skip'),
                      small: true,
                      kind: ButtonKind.soft,
                      icon: Symbols.skip_next_rounded,
                      onPressed: () => _controller.value = 1,
                    )
                  : AppButton(
                      'Play again',
                      key: const ValueKey('again'),
                      small: true,
                      kind: ButtonKind.soft,
                      icon: Symbols.replay_rounded,
                      onPressed: _start,
                    ),
            ),
          ),
      ],
    );
  }
}

/// Everything a teacher wrote, in the order it was written.
class _Marks {
  _Marks({
    required this.work,
    required this.points,
    required this.signature,
    required this.width,
    required double foot,
    required TextScaler scaler,
    required AppType type,
  }) : _foot = foot,
       _scale = scaler.scale(1).clamp(1.0, 1.6),
       _pen = type.pen.color {
    final unit = Sheet.unit(width);
    final left = SheetLayout.left * unit;
    final ink = 3.2 * unit;
    TextPainter lay(InlineSpan span, {double scale = 1}) {
      final painter = TextPainter(
        text: span,
        textDirection: TextDirection.ltr,
        textScaler: TextScaler.linear(scale),
      )..layout(maxWidth: width - left - SheetLayout.right * unit);
      _painters.add(painter);
      return painter;
    }

    // What the pen does on the page.
    final page = Offset(0, SheetLayout.head * unit);
    var at = page + Offset(width + 30, width * .5);
    _moves.add(const PenRest(620));
    void draw(Path path, {double? ms}) {
      final line = PenLine(path, ink, ms: ms);
      final from = line.tip(0);
      if (from == null) return;
      _moves
        ..add(PenLift(at, from))
        ..add(line);
      at = line.tip(1) ?? from;
    }

    for (final stroke in work.strokes) {
      if (stroke.points.length < 2) continue;
      draw(strokePath(stroke, width, page));
    }

    // The score, large, with a ring round it.
    var y = foot + 22;
    final score = lay(
      TextSpan(
        style: type.pen.copyWith(fontSize: 42, height: 1),
        children: [
          TextSpan(text: Fmt.score(work.score ?? 0)),
          TextSpan(text: '/$points', style: const TextStyle(fontSize: 27)),
        ],
      ),
      scale: math.min(_scale, 1.3),
    );
    final scoreAt = Offset(left + 14, y);
    _write(score, scoreAt, at, msPerLetter: 80);
    at = (_moves.last as PenWords).tip(1);
    draw(
      ringPath(
        Rect.fromLTWH(
          scoreAt.dx - 16,
          scoreAt.dy - 7,
          score.width + 32,
          score.height + 9,
        ),
      ),
      ms: 520,
    );
    y += score.height + 20;

    // The comment, in the same hand.
    if (work.comment.trim().isNotEmpty) {
      final comment = lay(
        TextSpan(
          text: work.comment.trim(),
          style: type.pen.copyWith(fontSize: 21, height: 1.32),
        ),
        scale: _scale,
      );
      _write(comment, Offset(left, y), at, msPerLetter: 17);
      at = (_moves.last as PenWords).tip(1);
      y += comment.height + 8;
    }
    _moves.add(PenLift(at, Offset(width + 40, at.dy + 60), ms: 420));

    _by = lay(
      TextSpan(text: signature, style: type.caption),
      scale: _scale,
    );
    _byAt = Offset(left, y);
    footHeight = y + _by.height + 18 - foot;
    ms = _moves.fold(0.0, (n, m) => n + m.ms);
  }

  final Submission work;
  final int points;
  final String signature;
  final double width;
  final double _foot;
  final double _scale;
  final Color? _pen;

  final _painters = <TextPainter>[];
  final _moves = <PenMove>[];
  late final TextPainter _by;
  late final Offset _byAt;

  late final double footHeight;

  /// How long it all takes to write.
  late final double ms;

  String get spokenScore => '${Fmt.score(work.score ?? 0)} out of $points';

  bool isLike(_Marks o) =>
      o.work == work &&
      o.points == points &&
      o.signature == signature &&
      o.width == width &&
      o._foot == _foot &&
      o._scale == _scale &&
      o._pen == _pen;

  void _write(
    TextPainter words,
    Offset corner,
    Offset from, {
    required double msPerLetter,
  }) {
    var at = from;
    for (final line in words.computeLineMetrics()) {
      final rect = Rect.fromLTWH(
        corner.dx + line.left,
        corner.dy + line.baseline - line.ascent,
        line.width,
        line.height,
      );
      final letters = line.width / (words.text!.style!.fontSize! * .42);
      final move = PenWords(
        words,
        corner,
        rect,
        ms: math.max(160, letters * msPerLetter),
      );
      _moves
        ..add(PenLift(at, move.tip(0)))
        ..add(move);
      at = move.tip(1);
    }
  }

  void paint(Canvas canvas, double share, PenLook look) {
    var left = share >= 1 ? double.infinity : share * ms;
    Offset? tip;
    var shown = 1.0;
    for (final (i, move) in _moves.indexed) {
      if (left <= 0) break;
      final done = (left / move.ms).clamp(0.0, 1.0);
      move.paint(canvas, done, look);
      tip = move.tip(done);
      // Fades in as it arrives over the page and out as it leaves.
      shown = switch (i) {
        1 => done * 2,
        _ when i == _moves.length - 1 => 1 - done,
        _ => 1.0,
      };
      left -= move.ms;
    }
    _by.paint(canvas, _byAt);
    if (share < 1 && tip != null) {
      paintPen(
        canvas,
        tip,
        look,
        size: math.min(1.25, width / 350),
        opacity: shown.clamp(0, 1),
      );
    }
  }

  void dispose() {
    for (final p in _painters) {
      p.dispose();
    }
  }
}

class _MarksPainter extends CustomPainter {
  _MarksPainter(
    this.marks, {
    required this.animation,
    required this.still,
    required this.look,
  }) : super(repaint: animation);

  final _Marks marks;
  final Animation<double> animation;

  /// Everything at once, without the pen.
  final bool still;
  final PenLook look;

  @override
  void paint(Canvas canvas, Size size) =>
      marks.paint(canvas, still ? 1 : animation.value, look);

  @override
  bool shouldRepaint(_MarksPainter old) =>
      old.marks != marks || old.still != still || old.look != look;
}

/// A score in the teacher's hand with a ring round it, for lists.
class RingedScore extends StatelessWidget implements Roomy {
  const RingedScore(this.score, this.points, {super.key, this.size = 19});

  final double score;
  final int points;
  final double size;

  @override
  Widget build(BuildContext context) {
    final p = context.colors;
    return CustomPaint(
      foregroundPainter: _RingPainter(p.pen, size / 9.5),
      child: Padding(
        padding: EdgeInsets.fromLTRB(
          size * .68,
          size * .32,
          size * .68,
          size * .26,
        ),
        child: Text(
          '${Fmt.score(score)}/$points',
          style: context.type.pen.copyWith(fontSize: size, height: 1.1),
        ),
      ),
    );
  }
}

class _RingPainter extends CustomPainter {
  const _RingPainter(this.color, this.width);

  final Color color;
  final double width;

  @override
  void paint(Canvas canvas, Size size) => canvas.drawPath(
    ringPath((Offset.zero & size).deflate(1.5)),
    Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = width
      ..strokeCap = StrokeCap.round,
  );

  @override
  bool shouldRepaint(_RingPainter old) => old.color != color;
}
