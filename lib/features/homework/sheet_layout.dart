import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../../core/core.dart';
import '../../data/data.dart';
import 'paper_look.dart';

/// A page of homework, laid out once at [width] and then drawn at any size.
///
/// A teacher's pen strokes are kept as shares of the page's width. They only
/// land on the right words if every line breaks in the same place for the
/// student, the parent and the teacher, so the page is never laid out again to
/// suit a screen.
class SheetLayout {
  SheetLayout(this.text, {this.photo, Color ink = Colors.black})
    : words = TextPainter(
        text: TextSpan(text: text, style: writing(ink)),
        textDirection: TextDirection.ltr,
        strutStyle: StrutStyle.fromTextStyle(
          writing(ink),
          forceStrutHeight: true,
        ),
      )..layout(maxWidth: width - left - right);

  final String text;

  /// Stuck on under the words.
  final WorkPhoto? photo;
  final TextPainter words;

  static const width = 360.0;

  /// The strip along the top with a name and a date. Pen strokes are measured
  /// from below it.
  static const head = 44.0;

  /// From one ruled line to the next.
  static const pitch = 30.0;

  /// The same when everything is drawn at this [scale]. A line of words is
  /// always a whole number of pixels high, and ruled lines that are not would
  /// run through them further down the page.
  static double pitchAt(double scale) => (pitch * scale).roundToDouble();

  static const top = 22.0;
  static const left = 34.0;
  static const right = 18.0;
  static const margin = 26.0;

  /// Short work still gets a whole page.
  static const least = 416.0;

  // Below the last line, where a teacher writes. These are not scaled: it is
  // the same hand on every phone.
  static const scoreTop = 20.0;
  static const scoreLeft = 16.0;
  static const scoreGap = 16.0;

  /// The white round a photo.
  static const photoEdge = 5.0;

  /// The room a photo takes up: the width of the writing, at its own height.
  static Size photoSize(WorkPhoto photo) {
    final shape = photo.shape;
    // Photos used to share one size, and teachers have drawn on them there.
    if (shape == null) return const Size(292, 252);
    const wide = width - left - right;
    const edges = photoEdge * 2;
    return Size(wide, (wide - edges) / shape.clamp(.4, 3) + edges);
  }

  /// Where a picture of this [shape] is within its [room].
  static Rect pictureIn(Rect room, double shape) {
    final inside = room.deflate(photoEdge);
    return Alignment.center.inscribe(
      applyBoxFit(BoxFit.contain, Size(shape, 1), inside.size).destination,
      inside,
    );
  }

  static TextStyle writing(Color ink, [double scale = 1]) => TextStyle(
    fontFamily: AppType.bodyFont,
    fontSize: 16 * scale,
    height: pitchAt(scale) / (16 * scale),
    letterSpacing: 0,
    leadingDistribution: TextLeadingDistribution.even,
    color: ink,
  );

  /// How far below the top of a line of writing its ruled line runs.
  static final double ruleDrop = () {
    final painter = TextPainter(
      text: TextSpan(text: 'x', style: writing(Colors.black)),
      textDirection: TextDirection.ltr,
    )..layout();
    final baseline = painter.computeDistanceToActualBaseline(
      TextBaseline.alphabetic,
    );
    painter.dispose();
    return baseline + 4;
  }();

  /// Where the photo is on the page.
  Rect get photoRoom =>
      Offset(left, text.trim().isEmpty ? top : top + words.height + 16) &
      photoSize(photo!);

  /// Everything below the head.
  double get height => math.max(
    least,
    photo == null ? top + words.height + 20 : photoRoom.bottom + 24,
  );

  void dispose() => words.dispose();
}

/// Paints the ruled part of a page: lines, margin and, once written, words.
class SheetPainter extends CustomPainter {
  const SheetPainter({required this.look, this.layout, this.zoom = 1});

  final PaperLook look;

  /// Null while the page is still being written on.
  final SheetLayout? layout;

  /// How much larger than usual the writing is.
  final double zoom;

  @override
  void paint(Canvas canvas, Size size) {
    final unit = size.width / SheetLayout.width;
    canvas
      ..save()
      ..scale(unit);
    final bottom = size.height / unit;
    final pitch = layout == null
        ? SheetLayout.pitchAt(unit * zoom) / unit
        : SheetLayout.pitch;
    final line = Paint()
      ..color = look.rule
      ..strokeWidth = 1;
    for (
      var y = (SheetLayout.top + SheetLayout.ruleDrop) * zoom;
      y < bottom - 6;
      y += pitch
    ) {
      canvas.drawLine(Offset(0, y), Offset(SheetLayout.width, y), line);
    }
    canvas.drawLine(
      const Offset(SheetLayout.margin, 0),
      Offset(SheetLayout.margin, bottom),
      line
        ..color = look.margin
        ..strokeWidth = 1.2,
    );
    layout?.words.paint(
      canvas,
      const Offset(SheetLayout.left, SheetLayout.top),
    );
    canvas.restore();
  }

  @override
  bool shouldRepaint(SheetPainter old) =>
      old.layout != layout || old.look != look || old.zoom != zoom;
}

/// Lays a page out when what is on it changes, and clears the old layout away.
class SheetBuilder extends StatefulWidget {
  const SheetBuilder(this.work, {super.key, required this.builder});

  final Submission work;
  final Widget Function(BuildContext context, SheetLayout layout) builder;

  @override
  State<SheetBuilder> createState() => _SheetBuilderState();
}

class _SheetBuilderState extends State<SheetBuilder> {
  SheetLayout? _layout;
  Color? _ink;

  @override
  void didUpdateWidget(SheetBuilder old) {
    super.didUpdateWidget(old);
    final was = old.work, now = widget.work;
    if (was.text != now.text || was.photo != now.photo) _ink = null;
  }

  @override
  void dispose() {
    _layout?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final ink = PaperLook.of(context).ink;
    if (_ink != ink) {
      _ink = ink;
      _layout?.dispose();
      _layout = SheetLayout(
        widget.work.text,
        photo: widget.work.photo,
        ink: ink,
      );
    }
    return widget.builder(context, _layout!);
  }
}
