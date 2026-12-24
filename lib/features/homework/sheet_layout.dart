import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../../core/core.dart';
import 'paper_look.dart';

/// A page of homework, laid out once at [width] and then drawn at any size.
///
/// A teacher's pen strokes are kept as shares of the page's width. They only
/// land on the right words if every line breaks in the same place for the
/// student, the parent and the teacher, so the page is never laid out again to
/// suit a screen.
class SheetLayout {
  SheetLayout(this.text, {this.photo = false, Color ink = Colors.black})
    : words = TextPainter(
        text: TextSpan(text: text, style: writing(ink)),
        textDirection: TextDirection.ltr,
        strutStyle: StrutStyle.fromTextStyle(
          writing(ink),
          forceStrutHeight: true,
        ),
      )..layout(maxWidth: width - left - right);

  final String text;

  /// Whether a photo is stuck on under the words.
  final bool photo;
  final TextPainter words;

  static const width = 360.0;

  /// The strip along the top with a name and a date. Pen strokes are measured
  /// from below it.
  static const head = 44.0;

  /// From one ruled line to the next.
  static const pitch = 29.7;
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

  static const photoWidth = 292.0;
  static const photoHeight = 252.0;

  static TextStyle writing(Color ink, [double scale = 1]) => TextStyle(
    fontFamily: AppType.bodyFont,
    fontSize: 16 * scale,
    height: pitch / 16,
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

  double get photoTop => text.trim().isEmpty ? top : top + words.height + 16;

  /// Everything below the head.
  double get height => math.max(
    least,
    photo ? photoTop + photoHeight + 24 : top + words.height + 20,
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
    final line = Paint()
      ..color = look.rule
      ..strokeWidth = 1;
    for (
      var y = (SheetLayout.top + SheetLayout.ruleDrop) * zoom;
      y < bottom - 6;
      y += SheetLayout.pitch * zoom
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

/// Lays a page out when its words change, and clears the old layout away.
class SheetBuilder extends StatefulWidget {
  const SheetBuilder({
    super.key,
    required this.text,
    required this.photo,
    required this.builder,
  });

  final String text;
  final bool photo;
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
    if (old.text != widget.text || old.photo != widget.photo) _ink = null;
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
      _layout = SheetLayout(widget.text, photo: widget.photo, ink: ink);
    }
    return widget.builder(context, _layout!);
  }
}
