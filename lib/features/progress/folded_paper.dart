import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/rendering.dart' show PaintingContextCallback;
import 'package:material_ui/material_ui.dart';

import '../../core/core.dart';

/// What is written on the outside of a folded letter.
typedef LetterCover = ({String from, String title, String to, String detail});

/// A sheet of paper folded in three, like a letter. It opens when it arrives,
/// and folds up and opens again whenever [value] changes.
class FoldedPaper<T> extends StatefulWidget {
  const FoldedPaper({
    super.key,
    required this.value,
    required this.cover,
    required this.builder,
  });

  final T value;
  final LetterCover Function(T value) cover;

  /// The inside. `open` turns true once the sheet lies flat, for anything that
  /// should wait to be seen.
  final Widget Function(BuildContext context, T value, bool open) builder;

  @override
  State<FoldedPaper<T>> createState() => _FoldedPaperState<T>();
}

class _FoldedPaperState<T> extends State<FoldedPaper<T>>
    with SingleTickerProviderStateMixin {
  late final _controller = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1700),
    reverseDuration: const Duration(milliseconds: 620),
  )..addStatusListener(_onStatus);
  late final _painter = _FoldPainter(_controller);

  /// While it moves, the sheet is one picture bent in three places, which is
  /// far cheaper than drawing every line of it again for each frame.
  final _picture = SnapshotController();

  /// What is written on the sheet now. It only changes while folded up.
  late T _shown = widget.value;
  bool _flat = false;
  bool _started = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_started) return;
    _started = true;
    if (context.calm) {
      _controller.value = 1;
      _flat = true;
    } else {
      _picture.allowSnapshotting = true;
      _controller.forward();
    }
  }

  @override
  void didUpdateWidget(FoldedPaper<T> old) {
    super.didUpdateWidget(old);
    if (widget.value == _shown) return;
    if (context.calm) {
      _shown = widget.value;
      return;
    }
    _flat = false;
    _picture.allowSnapshotting = true;
    _controller.reverse();
  }

  void _onStatus(AnimationStatus status) {
    if (status.isCompleted) {
      _picture.allowSnapshotting = false;
      setState(() => _flat = true);
    } else if (status.isDismissed && mounted) {
      setState(() => _shown = widget.value);
      _picture.clear();
      _controller.forward();
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    _painter.dispose();
    _picture.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final p = context.colors;
    _painter
      ..cover = widget.cover(_shown)
      ..paper = p.surface
      ..shade = p.isDark ? Colors.black : p.ink
      ..line = p.line
      ..type = context.type;
    return AnimatedBuilder(
      animation: _controller,
      builder: (context, child) => Align(
        alignment: Alignment.topCenter,
        heightFactor: _Fold.at(_controller.value).height / 3,
        child: child,
      ),
      child: RepaintBoundary(
        child: SnapshotWidget(
          controller: _picture,
          mode: SnapshotMode.permissive,
          autoresize: true,
          painter: _painter,
          child: CustomPaint(
            painter: _Sheet(p.surface, p.ink),
            child: widget.builder(context, _shown, _flat),
          ),
        ),
      ),
    );
  }
}

/// How far each flap has turned: pi is folded over the middle, 0 is flat.
class _Fold {
  _Fold.at(double t) : top = _angle(t, .14, .58), bottom = _angle(t, .42, .98);

  final double top;
  final double bottom;

  static double _angle(double t, double from, double to) =>
      math.pi *
      (1 - Motion.move.transform(((t - from) / (to - from)).clamp(0.0, 1.0)));

  /// Room a flap takes up beyond the middle, from 0 to 1.
  static double reach(double angle) => math.max(0, math.cos(angle));

  /// Height of the whole sheet, in thirds.
  double get height => 1 + reach(top) + reach(bottom);
}

class _FoldPainter extends SnapshotPainter {
  _FoldPainter(this.fold) {
    fold.addListener(notifyListeners);
  }

  final Animation<double> fold;
  late LetterCover cover;
  late Color paper;
  late Color shade;
  late Color line;
  late AppType type;

  static const _corner = Radius.circular(8);

  @override
  void dispose() {
    fold.removeListener(notifyListeners);
    super.dispose();
  }

  @override
  void paint(
    PaintingContext context,
    Offset offset,
    Size size,
    PaintingContextCallback painter,
  ) => painter(context, offset);

  @override
  void paintSnapshot(
    PaintingContext context,
    Offset offset,
    Size size,
    ui.Image image,
    Size sourceSize,
    double pixelRatio,
  ) {
    final canvas = context.canvas;
    final w = size.width, h = size.height / 3;
    final turn = _Fold.at(fold.value);
    final front = Offset.zero & Size(w, h);

    /// One third of the inside, drawn at [to].
    void inside(int third, Rect to) => canvas.drawImageRect(
      image,
      Rect.fromLTWH(
        0,
        sourceSize.height / 3 * third,
        sourceSize.width,
        sourceSize.height / 3,
      ),
      to,
      Paint()..filterQuality = FilterQuality.medium,
    );

    void flap({
      required double hinge,
      required double angle,
      required bool above,
      required int third,
      required void Function(Rect) back,
    }) {
      final folded = angle > math.pi / 2;
      final tilt = folded ? math.pi - angle : angle;
      // The free edge always swings towards the reader.
      final sign = above == folded ? -1.0 : 1.0;
      canvas
        ..save()
        ..translate(w / 2, hinge)
        ..transform(
          (Matrix4.identity()
                ..setEntry(3, 2, .1 / h)
                ..rotateX(sign * tilt))
              .storage,
        )
        ..translate(-w / 2, 0);
      final rect = Offset(0, above == folded ? 0 : -h) & Size(w, h);
      folded ? back(rect) : inside(third, rect);
      canvas
        ..drawRect(
          rect,
          Paint()..color = shade.withValues(alpha: math.sin(tilt) * .2),
        )
        ..restore();
    }

    canvas
      ..save()
      ..translate(offset.dx, offset.dy + _Fold.reach(turn.top) * h);
    inside(1, front);
    flap(
      hinge: h,
      angle: turn.bottom,
      above: false,
      third: 2,
      back: (r) => _back(canvas, r),
    );
    flap(
      hinge: 0,
      angle: turn.top,
      above: true,
      third: 0,
      back: (r) => _cover(canvas, r),
    );
    canvas.restore();
  }

  /// The blank outside of the lower third, seen for a moment on the way down.
  void _back(Canvas canvas, Rect r) {
    canvas
      ..drawRRect(
        RRect.fromRectAndCorners(r, topLeft: _corner, topRight: _corner),
        Paint()..color = Color.alphaBlend(shade.withValues(alpha: .05), paper),
      )
      ..drawLine(
        r.topLeft + const Offset(8, .5),
        r.topRight + const Offset(-8, .5),
        Paint()..color = line,
      );
  }

  /// The outside of the letter: who it is from, who it is for, and a postage
  /// stamp with the school's sun on it.
  void _cover(Canvas canvas, Rect r) {
    canvas.drawRRect(
      RRect.fromRectAndCorners(r, bottomLeft: _corner, bottomRight: _corner),
      Paint()..color = Color.alphaBlend(shade.withValues(alpha: .05), paper),
    );
    const pad = 22.0;
    const stamp = Size(58, 68);
    final at = Offset(r.right - pad - stamp.width, r.top + pad);
    _postage(canvas, at & stamp);
    final room = at.dx - r.left - pad - 14;
    final from = _text(cover.from, type.row, room);
    from.paint(canvas, r.topLeft + const Offset(pad, pad));
    _text(
      cover.title,
      type.small,
      room,
    ).paint(canvas, r.topLeft + Offset(pad, pad + from.height + 2));
    final detail = _text(cover.detail, type.small, r.width - pad * 2);
    final to = _text(
      cover.to,
      type.pen.copyWith(color: type.row.color, fontSize: 34, height: 1.05),
      r.width - pad * 2,
    );
    detail.paint(canvas, Offset(pad, r.bottom - pad - detail.height));
    to.paint(
      canvas,
      Offset(pad, r.bottom - pad - detail.height - to.height - 2),
    );
  }

  TextPainter _text(String text, TextStyle style, double width) => TextPainter(
    text: TextSpan(text: text, style: style),
    textDirection: TextDirection.ltr,
    maxLines: 1,
    ellipsis: '\u2026',
  )..layout(maxWidth: math.max(0, width));

  void _postage(Canvas canvas, Rect r) {
    // Perforations are bites out of the edge, in the colour of the paper.
    final edge = Path()..addRect(r);
    final bites = Path();
    void bite(Offset o) =>
        bites.addOval(Rect.fromCircle(center: o, radius: 2.4));
    for (var x = r.left + 5; x < r.right; x += 8) {
      bite(Offset(x, r.top));
      bite(Offset(x, r.bottom));
    }
    for (var y = r.top + 6; y < r.bottom; y += 8) {
      bite(Offset(r.left, y));
      bite(Offset(r.right, y));
    }
    final picture = r.deflate(6);
    canvas
      ..drawPath(
        Path.combine(PathOperation.difference, edge, bites),
        Paint()..color = Colors.white,
      )
      ..save()
      ..clipRect(picture)
      ..drawRect(picture, Paint()..color = const Color(0xFFBFE0F5))
      ..drawCircle(
        picture.center - const Offset(0, 4),
        11,
        Paint()..color = const Color(0xFFFFC93C),
      )
      ..drawOval(
        Rect.fromCenter(
          center: picture.bottomCenter - const Offset(8, 0),
          width: 70,
          height: 38,
        ),
        Paint()..color = const Color(0xFF2F8F6B),
      )
      ..drawOval(
        Rect.fromCenter(
          center: picture.bottomRight + const Offset(2, 4),
          width: 60,
          height: 32,
        ),
        Paint()..color = const Color(0xFF1F6F55),
      )
      ..restore();
  }

  @override
  bool shouldRepaint(SnapshotPainter old) => false;
}

/// The open sheet. The middle third sits a shade darker, which is all it takes
/// to see where the paper was folded.
class _Sheet extends CustomPainter {
  const _Sheet(this.paper, this.ink);

  final Color paper;
  final Color ink;

  @override
  void paint(Canvas canvas, Size size) {
    final third = size.height / 3;
    canvas
      ..drawRRect(
        RRect.fromRectAndRadius(Offset.zero & size, _FoldPainter._corner),
        Paint()..color = paper,
      )
      ..drawRect(
        Rect.fromLTWH(0, third, size.width, third),
        Paint()..color = ink.withValues(alpha: .022),
      );
  }

  @override
  bool shouldRepaint(_Sheet old) => old.paper != paper || old.ink != ink;
}
