import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../../core/core.dart';
import '../../data/data.dart';
import 'pen_moves.dart';
import 'ringed_score.dart';
import 'sheet.dart';
import 'sheet_layout.dart';

/// Everything a teacher wrote, in the order it was written.
///
/// The pen moves as fast as a hand would, or faster when there is much to
/// write: people came for the score, so that stands there after three seconds.
class TeacherMarks {
  TeacherMarks({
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

    // What the pen does on the page, once that has slid into view.
    final page = Offset(0, SheetLayout.head * unit);
    var at = page + Offset(width + 30, width * .5);
    _moves.add(const PenRest(480));
    _time();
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
    _time(within: 1300);

    // The score, large, with a ring round it.
    var y = foot + SheetLayout.scoreTop;
    final score = lay(
      scoreSpan(type.pen, work.score ?? 0, points),
      scale: math.min(_scale, 1.3),
    );
    final scoreAt = Offset(left + SheetLayout.scoreLeft, y);
    _write(score, scoreAt, at, msPerLetter: 70);
    at = (_moves.last as PenWords).tip(1);
    final ring = ringRoom.inflateRect(scoreAt & score.size);
    draw(ringPath(ring), ms: 420);
    _time(within: 1200);
    if (isFull(work.score, points)) draw(starPath(ring, ink), ms: 460);
    y += score.height + SheetLayout.scoreGap;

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
    _time(within: 3600);

    _by = lay(
      TextSpan(text: signature, style: type.caption),
      scale: _scale,
    );
    _byAt = Offset(left, y);
    footHeight = y + _by.height + 18 - foot;
    ms = _times.fold(0.0, (sum, ms) => sum + ms);
  }

  /// Settles how long the pen takes for what it has been given to do since
  /// this was last called.
  void _time({double within = double.infinity}) {
    final next = _moves.sublist(_times.length);
    final needed = next.fold(0.0, (sum, move) => sum + move.ms);
    final haste = math.min(1.0, within / math.max(needed, 1));
    _times.addAll([for (final move in next) move.ms * haste]);
  }

  /// Everything below the page: the score, the comment and who wrote them.
  Rect get foot => Rect.fromLTWH(0, _foot, width, footHeight);

  /// The part of the page the pen is busy with, or on its way to. At the end
  /// that is the name below the comment.
  Rect areaAt(double share) {
    var left = share * ms;
    for (final (i, move) in _moves.indexed) {
      left -= _times[i];
      if (left > 0) continue;
      if (move.area case final area?) return area;
    }
    return _byAt & _by.size;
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

  /// How long each move takes, in milliseconds.
  final _times = <double>[];
  late final TextPainter _by;
  late final Offset _byAt;

  late final double footHeight;

  /// How long it all takes to write.
  late final double ms;

  String get spokenScore => '${Fmt.score(work.score ?? 0)} out of $points';

  bool isLike(TeacherMarks o) =>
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
      final done = (left / _times[i]).clamp(0.0, 1.0);
      move.paint(canvas, done, look);
      tip = move.tip(done);
      // Fades in as it arrives over the page and out as it leaves.
      shown = switch (i) {
        1 => done * 2,
        _ when i == _moves.length - 1 => 1 - done,
        _ => 1.0,
      };
      left -= _times[i];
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

/// Draws the marks over a page, with the pen that is writing them.
class MarksPainter extends CustomPainter {
  MarksPainter(
    this.marks, {
    required this.animation,
    required this.still,
    required this.look,
  }) : super(repaint: animation);

  final TeacherMarks marks;
  final Animation<double> animation;

  /// Everything at once, without the pen.
  final bool still;
  final PenLook look;

  @override
  void paint(Canvas canvas, Size size) =>
      marks.paint(canvas, still ? 1 : animation.value, look);

  @override
  bool shouldRepaint(MarksPainter old) =>
      old.marks != marks || old.still != still || old.look != look;
}
