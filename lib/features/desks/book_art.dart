import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../../core/core.dart';
import '../../data/data.dart';
import 'book_glyphs.dart';
import 'book_look.dart';
import 'book_prints.dart';
import 'print_tools.dart';

/// A book standing on a shelf, seen from the side, with its title running up
/// the spine.
class BookSpine extends StatelessWidget {
  const BookSpine(
    this.book, {
    super.key,
    this.width,
    this.height,
    this.out = false,
  });

  final Book book;

  /// Leaves a dashed outline where the book would stand.
  final bool out;

  /// Default to the book's own size on a shelf. Other sizes scale the spine;
  /// one too thin for lettering keeps only its bands.
  final double? width;
  final double? height;

  @override
  Widget build(BuildContext context) {
    final look = context.lookOf(book);
    final h = height ?? look.spineHeight;
    final scale = h / look.spineHeight;
    final w = width ?? look.thickness * scale;
    // Below this, lettering would only be dust.
    final readable = w > 24 * scale && scale > .6;
    return SizedBox(
      width: w,
      height: h,
      child: CustomPaint(
        painter: out
            ? _GapPainter(context.colors.inkFaint, book.genre, scale)
            : _SpinePainter(look, book.genre, scale),
        child: !readable
            ? null
            : Padding(
                padding: EdgeInsets.only(
                  top: BookLook.spineTop * scale,
                  bottom: BookLook.spineFoot * scale,
                ),
                child: RotatedBox(
                  quarterTurns: 3,
                  child: Align(
                    alignment: Alignment.centerLeft,
                    child: Text(
                      book.title,
                      textScaler: TextScaler.noScaling,
                      maxLines: math.max(
                        1,
                        (w / scale - 9) ~/ (look.titleSize * 1.08),
                      ),
                      overflow: TextOverflow.ellipsis,
                      style: BookLook.spineTitle.copyWith(
                        color: out ? context.colors.inkFaint : look.foil,
                        fontSize: look.titleSize * scale,
                      ),
                    ),
                  ),
                ),
              ),
      ),
    );
  }
}

class _SpinePainter extends CustomPainter {
  const _SpinePainter(this.look, this.genre, this.scale);

  final BookLook look;
  final Genre genre;
  final double scale;

  @override
  void paint(Canvas canvas, Size size) {
    canvas.save();
    canvas.scale(scale);
    final w = size.width / scale, h = size.height / scale;
    canvas.clipRRect(
      RRect.fromRectAndCorners(
        Rect.fromLTWH(0, 0, w, h),
        topLeft: const Radius.circular(3),
        topRight: const Radius.circular(3),
      ),
    );
    final paint = Paint()..color = look.cloth;
    void bar(double top, double thick, Color color) =>
        canvas.drawRect(Rect.fromLTWH(0, top, w, thick), paint..color = color);
    bar(0, h, look.cloth);
    switch (look.bands) {
      case 0:
        bar(6, 1.6, look.foil);
        bar(9.4, 1.6, look.foil);
        bar(h - 5, 1.6, look.foil);
      case 1:
        bar(5, 5, look.pop);
        bar(h - 6, 2, look.pop);
      case 2:
        bar(0, 10, look.shade);
        bar(h - 29, 29, look.shade);
      default:
        bar(7, 1.6, look.foil);
        bar(h - 29, 1.4, look.foil);
        bar(h - 5, 1.4, look.foil);
    }
    // One darker side, so neighbours in the same cloth stay apart.
    canvas.drawRect(
      Rect.fromLTWH(w - 3, 0, 3, h),
      paint..color = look.shade.withValues(alpha: .7),
    );
    if (w > 18) {
      canvas
        ..translate((w - 1.5) / 2, h - 17)
        ..scale(14);
      paintGlyph(canvas, genre, look.foil);
    }
    canvas.restore();
  }

  @override
  bool shouldRepaint(_SpinePainter old) =>
      old.look.cloth != look.cloth || old.genre != genre || old.scale != scale;
}

/// Where a book stands when it is in.
class _GapPainter extends CustomPainter {
  const _GapPainter(this.color, this.genre, this.scale);

  final Color color;
  final Genre genre;
  final double scale;

  @override
  void paint(Canvas canvas, Size size) {
    final outline = Path()
      ..addRRect(
        RRect.fromRectAndCorners(
          (Offset.zero & size).deflate(1),
          topLeft: const Radius.circular(4),
          topRight: const Radius.circular(4),
        ),
      );
    final paint = Paint()
      ..color = color.withValues(alpha: .75)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.4;
    for (final metric in outline.computeMetrics()) {
      for (var d = 0.0; d < metric.length; d += 9) {
        canvas.drawPath(metric.extractPath(d, d + 5), paint);
      }
    }
    if (size.width < 18 * scale) return;
    canvas
      ..save()
      ..translate(size.width / 2, size.height - 17 * scale)
      ..scale(14 * scale);
    paintGlyph(canvas, genre, color);
    canvas.restore();
  }

  @override
  bool shouldRepaint(_GapPainter old) =>
      old.color != color || old.genre != genre || old.scale != scale;
}

/// A book seen from the front: cloth, a picture for its genre, and its title.
/// Small covers leave the lettering out and show more of the picture.
class BookCover extends StatelessWidget {
  const BookCover(this.book, {super.key, this.width = 140, this.blank = false});

  final Book book;
  final double width;

  /// A plain paper jacket, for a book that is still being written up.
  final bool blank;

  @override
  Widget build(BuildContext context) {
    final look = context.lookOf(book);
    final lettered = width >= 84;
    final foil = blank ? const Color(0xFF3B3226) : look.foil;
    TextStyle print(double size, FontWeight weight) =>
        BookLook.spineTitle.copyWith(
          color: foil,
          fontSize: width * size,
          fontWeight: weight,
          height: 1.05,
        );
    return ExcludeSemantics(
      child: SizedBox(
        width: width,
        height: width * BookLook.coverRatio,
        child: CustomPaint(
          painter: _CoverPainter(
            look,
            book.genre,
            blank: blank,
            lettered: lettered,
          ),
          child: !lettered
              ? null
              : Padding(
                  padding: EdgeInsets.fromLTRB(
                    width * .135,
                    width * .1,
                    width * .07,
                    width * .026,
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Expanded(
                        child: Text(
                          book.title,
                          textScaler: TextScaler.noScaling,
                          maxLines: 5,
                          overflow: TextOverflow.ellipsis,
                          style: print(.122, FontWeight.w800),
                        ),
                      ),
                      Text(
                        book.author,
                        textScaler: TextScaler.noScaling,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: print(.061, FontWeight.w600),
                      ),
                    ],
                  ),
                ),
        ),
      ),
    );
  }
}

class _CoverPainter extends CustomPainter {
  const _CoverPainter(
    this.look,
    this.genre, {
    required this.blank,
    required this.lettered,
  });

  final BookLook look;
  final Genre genre;
  final bool blank;
  final bool lettered;

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    canvas
      ..save()
      ..clipRRect(
        RRect.fromRectAndCorners(
          Offset.zero & size,
          topLeft: Radius.circular(w * .018),
          bottomLeft: Radius.circular(w * .018),
          topRight: Radius.circular(w * .045),
          bottomRight: Radius.circular(w * .045),
        ),
      )
      // From here on, one unit is the width of the cover.
      ..scale(w);
    final print = blank ? CoverInks.paper : CoverInks.of(look);
    final paint = Paint()..color = print.cloth;
    canvas
      ..drawRect(const Rect.fromLTWH(0, 0, 1, 1.5), paint)
      ..save();
    if (!lettered) {
      canvas
        ..translate(.5, 1.5)
        ..scale(1.3)
        ..translate(-.5, -1.5);
    }
    paintPrint(canvas, genre, look.variant, print);
    canvas.restore();
    if (lettered) {
      canvas.drawRect(
        const Rect.fromLTWH(0, 1.375, 1, .125),
        paint..color = print.shade,
      );
    }
    canvas
      ..drawRect(
        const Rect.fromLTWH(.05, 0, .016, 1.5),
        paint..color = print.shade.withValues(alpha: .75),
      )
      ..restore();
  }

  @override
  bool shouldRepaint(_CoverPainter old) =>
      old.look.cloth != look.cloth ||
      old.look.variant != look.variant ||
      old.genre != genre ||
      old.blank != blank ||
      old.lettered != lettered;
}
