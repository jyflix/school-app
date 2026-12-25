import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../../core/core.dart';
import '../../data/data.dart';
import 'book_art.dart';
import 'book_look.dart';
import 'desk_words.dart';

/// Paper and inks that belong to the library, the same in light and dark.
abstract final class SlipInk {
  static const paper = Color(0xFFF8F0DC);
  static const rule = Color(0xFFD2BE93);
  static const print = Color(0xFF5B4636);

  /// The pad the librarian's date stamp is pressed on.
  static final stamp = roleAccent(Role.librarian, Brightness.light);

  static const _faded = [
    Color(0xFF6B5B8C),
    Color(0xFF8A4A55),
    Color(0xFF4F6480),
  ];
}

/// The date due slip pasted inside a cover, with a faded stamp for each time
/// the book has been out before.
class DueSlip extends StatelessWidget {
  const DueSlip({
    super.key,
    required this.dates,
    this.top,
    this.width = 142,
    this.height = 200,
  });

  /// Earlier due dates, oldest first. Only the last few still show.
  final List<DateTime> dates;

  /// Comes down on the empty half: a fresh [Stamp].
  final Widget? top;
  final double width;
  final double height;

  static const _rows = 3;

  @override
  Widget build(BuildContext context) {
    final fmt = context.fmt;
    final shown = dates.sublist(math.max(0, dates.length - _rows * 2));
    final s = width / 142;
    return SizedBox(
      width: width,
      height: height,
      child: CustomPaint(
        painter: const _SlipPainter(),
        child: Stack(
          children: [
            Positioned(
              top: height * .045,
              left: 0,
              right: 0,
              child: Text(
                'DATE DUE',
                textAlign: TextAlign.center,
                textScaler: TextScaler.noScaling,
                style: context.type.number.copyWith(
                  fontSize: 13 * s,
                  height: 1.1,
                  letterSpacing: 1.6 * s,
                  color: SlipInk.print,
                ),
              ),
            ),
            for (final (i, d) in shown.indexed)
              Positioned(
                left: width * (i.isEven ? 0 : .5),
                width: width * .5,
                top: height * (_SlipPainter.head + (i ~/ 2) * _SlipPainter.row),
                height: height * _SlipPainter.row,
                child: Center(
                  child: Transform.rotate(
                    angle: (stableUnit('slip$i${d.day}') - .5) * .2,
                    child: Text(
                      stampDate(fmt, d),
                      textScaler: TextScaler.noScaling,
                      style: context.type.number.copyWith(
                        fontSize: 13.5 * s,
                        height: 1,
                        letterSpacing: .6,
                        color: SlipInk._faded[d.day % 3].withValues(alpha: .62),
                      ),
                    ),
                  ),
                ),
              ),
            if (top != null)
              Positioned(
                left: 0,
                right: 0,
                top: height * (_SlipPainter.head + _rows * _SlipPainter.row),
                bottom: 0,
                child: FittedBox(fit: BoxFit.scaleDown, child: top),
              ),
          ],
        ),
      ),
    );
  }
}

class _SlipPainter extends CustomPainter {
  const _SlipPainter();

  /// Shares of the height taken by the heading and by each line.
  static const head = .15;
  static const row = .142;

  @override
  void paint(Canvas canvas, Size size) {
    final rule = Paint()
      ..color = SlipInk.rule
      ..strokeWidth = 1.2;
    canvas.drawRRect(
      RRect.fromRectAndRadius(Offset.zero & size, const Radius.circular(3)),
      Paint()..color = SlipInk.paper,
    );
    for (var y = head; y < .98; y += row) {
      canvas.drawLine(
        Offset(0, size.height * y),
        Offset(size.width, size.height * y),
        rule,
      );
    }
    canvas.drawLine(
      Offset(size.width / 2, size.height * head),
      Offset(size.width / 2, size.height),
      rule,
    );
  }

  @override
  bool shouldRepaint(_SlipPainter old) => false;
}

/// A book lying on the desk. Set [open] and its cover swings over to show the
/// slip pasted inside.
class DeskBook extends StatelessWidget {
  const DeskBook(
    this.book, {
    super.key,
    required this.open,
    required this.dates,
    this.stamp,
  });

  final Book book;
  final bool open;

  /// Earlier due dates for the slip.
  final List<DateTime> dates;
  final Widget? stamp;

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, box) {
      final page = math.min(172.0, box.maxWidth / 2 - 2);
      final look = context.lookOf(book);
      return Center(
        child: SizedBox(
          width: page * 2,
          height: page * BookLook.coverRatio,
          child: TweenAnimationBuilder<double>(
            tween: Tween(end: open ? 1 : 0),
            duration: context.motion(const Duration(milliseconds: 780)),
            curve: Motion.move,
            builder: (context, t, _) => _spread(context, look, page, t),
          ),
        ),
      );
    },
  );

  Widget _spread(BuildContext context, BookLook look, double page, double t) {
    final height = page * BookLook.coverRatio;
    final angle = t * math.pi;
    final turned = t > .5;
    // Shut, the book lies in the middle. It moves over as the cover opens.
    return Transform.translate(
      offset: Offset(-page / 2 * (1 - t), 0),
      child: Stack(
        clipBehavior: Clip.none,
        children: [
          Positioned(
            left: page,
            child: _TitlePage(book, look: look, width: page, height: height),
          ),
          Positioned(
            left: page,
            child: Transform(
              alignment: Alignment.centerLeft,
              transform: Matrix4.identity()
                ..setEntry(3, 2, .0009)
                ..rotateY(angle),
              child: turned
                  ? Transform.flip(
                      flipX: true,
                      child: _InsideCover(
                        look: look,
                        width: page,
                        height: height,
                        child: DueSlip(
                          dates: dates,
                          width: page * .8,
                          height: height * .8,
                          top: stamp,
                        ),
                      ),
                    )
                  : BookCover(book, width: page),
            ),
          ),
        ],
      ),
    );
  }
}

class _InsideCover extends StatelessWidget {
  const _InsideCover({
    required this.look,
    required this.width,
    required this.height,
    required this.child,
  });

  final BookLook look;
  final double width;
  final double height;
  final Widget child;

  @override
  Widget build(BuildContext context) => Container(
    width: width,
    height: height,
    padding: const EdgeInsets.fromLTRB(5, 5, 0, 5),
    decoration: BoxDecoration(
      color: look.shade,
      borderRadius: const BorderRadius.horizontal(left: Radius.circular(7)),
    ),
    child: ColoredBox(
      color: look.mist,
      child: Center(child: child),
    ),
  );
}

/// The first page: the title again, and the school's own mark.
class _TitlePage extends StatelessWidget {
  const _TitlePage(
    this.book, {
    required this.look,
    required this.width,
    required this.height,
  });

  final Book book;
  final BookLook look;
  final double width;
  final double height;

  @override
  Widget build(BuildContext context) {
    TextStyle print(double size, FontWeight weight) =>
        BookLook.spineTitle.copyWith(
          color: SlipInk.print,
          fontSize: width * size,
          fontWeight: weight,
          height: 1.12,
        );
    return ExcludeSemantics(
      child: Container(
        width: width,
        height: height,
        padding: const EdgeInsets.fromLTRB(0, 5, 5, 5),
        decoration: BoxDecoration(
          color: look.shade,
          borderRadius: const BorderRadius.horizontal(
            right: Radius.circular(7),
          ),
        ),
        child: ColoredBox(
          color: const Color(0xFFFCF7EA),
          child: Padding(
            padding: EdgeInsets.fromLTRB(
              width * .08,
              height * .14,
              width * .08,
              height * .07,
            ),
            child: Column(
              children: [
                Expanded(
                  child: Text(
                    book.title,
                    maxLines: 5,
                    textAlign: TextAlign.center,
                    textScaler: TextScaler.noScaling,
                    overflow: TextOverflow.ellipsis,
                    style: print(.098, FontWeight.w700),
                  ),
                ),
                Text(
                  book.author,
                  maxLines: 2,
                  textAlign: TextAlign.center,
                  textScaler: TextScaler.noScaling,
                  style: print(.064, FontWeight.w600),
                ),
                SizedBox(height: height * .06),
                Text(
                  '${book.year}',
                  textScaler: TextScaler.noScaling,
                  style: print(.058, FontWeight.w500),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
