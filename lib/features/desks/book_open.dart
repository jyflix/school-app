import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../../core/core.dart';
import '../../data/data.dart';
import 'book_art.dart';
import 'book_look.dart';
import 'book_page.dart';
import 'scene_route.dart';

/// Takes [book] off its shelf and opens its page.
///
/// [place] is where it was tapped. The [BookHero] with the same place and book
/// slides out, turns to show its cover, and stands on the new page.
Future<void> openBook(
  BuildContext context,
  Book book, {
  required String place,
}) {
  final page = BookPage(book.id, place: place);
  const settings = RouteSettings(name: 'book');
  return Navigator.of(context, rootNavigator: true).push(
    context.calm
        ? MaterialPageRoute<void>(builder: (_) => page, settings: settings)
        : SceneRoute<void>(builder: (_) => page, settings: settings),
  );
}

/// A book in one of the two places it flies between: a [BookSpine] or small
/// [BookCover] on a shelf, and the [BookCover] on its page.
class BookHero extends StatelessWidget {
  const BookHero({
    super.key,
    required this.place,
    required this.book,
    required this.child,
  });

  /// Null when the page was opened some other way, so nothing flies.
  final String? place;
  final Book book;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final place = this.place;
    if (place == null || context.calm) return child;
    return Hero(
      tag: (place, book.id),
      // The path does its own easing.
      curve: Curves.linear,
      transitionOnUserGestures: true,
      createRectTween: (from, to) => _BookPath(begin: from, end: to),
      flightShuttleBuilder: (context, animation, direction, from, to) {
        final small = direction == HeroFlightDirection.push ? from : to;
        final turns = _isSpine((small.findRenderObject()! as RenderBox).size);
        // The overlay has no text style of its own.
        return Material(
          type: MaterialType.transparency,
          child: AnimatedBuilder(
            animation: animation,
            builder: (context, _) => LayoutBuilder(
              builder: (context, box) => TurnedBook(
                book,
                height: box.maxHeight,
                angle: turns ? _turn(animation.value) : 0,
              ),
            ),
          ),
        );
      },
      child: child,
    );
  }
}

/// Tells a spine from a cover by its shape.
bool _isSpine(Size size) => size.width / size.height < .55;

/// Up out of the row, then across to its place on the page. Coming back, the
/// same way in reverse.
class _BookPath extends RectTween {
  _BookPath({super.begin, super.end});

  @override
  Rect lerp(double t) {
    final from = begin!, to = end!;
    final outward = from.height <= to.height;
    final small = outward ? from : to;
    final large = outward ? to : from;
    final p = outward ? t : 1 - t;
    if (!_isSpine(small.size)) {
      return Rect.lerp(small, large, Motion.move.transform(p))!;
    }
    final pulled = small.shift(Offset(0, -small.height * .5 * _pull(p)));
    return Rect.lerp(pulled, large, _travel(p))!;
  }
}

double _pull(double p) =>
    Curves.easeOutCubic.transform((p / .34).clamp(0.0, 1.0));

double _travel(double p) =>
    const Cubic(.45, 0, .15, 1).transform(((p - .24) / .76).clamp(0.0, 1.0));

/// Turned 90 degrees, only the spine shows. At 0, only the cover does.
double _turn(double p) =>
    (1 - const Cubic(.4, 0, .3, 1).transform(((p - .26) / .66).clamp(0, 1))) *
    math.pi /
    2;

/// A book seen part way between its spine and its cover: a solid thing, hinged
/// where the two meet.
class TurnedBook extends StatelessWidget {
  const TurnedBook(
    this.book, {
    super.key,
    required this.height,
    required this.angle,
  });

  final Book book;
  final double height;

  /// In radians: 0 faces the cover, a quarter turn faces the spine.
  final double angle;

  static Matrix4 _yaw(double angle) => Matrix4.identity()
    ..setEntry(3, 2, .0012)
    ..rotateY(angle);

  /// Flat colour, so a face turned away is evenly darker.
  static Widget _shaded(double amount, Widget child) {
    final v = (255 * (1 - amount * .38)).round();
    return ColorFiltered(
      colorFilter: ColorFilter.mode(
        Color.fromARGB(255, v, v, v),
        BlendMode.modulate,
      ),
      child: child,
    );
  }

  @override
  Widget build(BuildContext context) {
    final look = context.lookOf(book);
    final cover = height / BookLook.coverRatio;
    final spine = height * look.thickness / look.spineHeight;
    final shownCover = cover * math.cos(angle);
    final shownSpine = spine * math.sin(angle);
    return OverflowBox(
      maxWidth: double.infinity,
      child: SizedBox(
        width: shownCover + shownSpine,
        height: height,
        child: Stack(
          clipBehavior: Clip.none,
          children: [
            if (shownCover > .5)
              Positioned(
                left: shownSpine,
                top: 0,
                child: Transform(
                  alignment: Alignment.centerLeft,
                  transform: _yaw(-angle),
                  child: _shaded(
                    math.sin(angle),
                    BookCover(book, width: cover),
                  ),
                ),
              ),
            if (shownSpine > .5)
              Positioned(
                left: shownSpine - spine,
                top: 0,
                child: Transform(
                  alignment: Alignment.centerRight,
                  transform: _yaw(math.pi / 2 - angle),
                  child: _shaded(
                    math.cos(angle),
                    BookSpine(book, height: height),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}
