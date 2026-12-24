import 'dart:math' as math;
import 'dart:ui' show lerpDouble;

import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../core/core.dart';
import '../../data/data.dart';
import 'book_art.dart';
import 'book_look.dart';
import 'book_open.dart';
import 'shelf_wood.dart';

/// Books standing on wooden shelves, as many shelves as they need.
///
/// When [books] changes, the ones that leave sink behind their shelf, the rest
/// slide along to close the gaps, and new ones rise into place.
class Bookcase extends StatefulWidget {
  const Bookcase({
    super.key,
    required this.books,
    required this.place,
    this.margin = 20,
    this.tab = shelfMark,
    this.newcomer,
  });

  /// In the order they stand.
  final List<Book> books;

  /// Tells this bookcase from others when a book is taken out. See [openBook].
  final String place;

  /// Space before the first book. The wood runs all the way across.
  final double margin;

  /// What the paper tab under a book says, if anything, given the book that
  /// stands before it.
  final String? Function(Book book, Book? before) tab;

  /// The id of a book that was just added. The page scrolls to where it lands.
  final String? newcomer;

  /// Marks the first book of each shelf mark.
  static String? shelfMark(Book book, Book? before) =>
      book.shelf == before?.shelf ? null : book.shelf;

  /// The first of [books] that fit side by side on one shelf [width] wide.
  static List<Book> oneShelf(List<Book> books, double width) {
    var x = 0.0;
    return books.takeWhile((b) {
      x += BookLook.of(b, dark: false).thickness + _BookcaseState._gap;
      return x <= width;
    }).toList();
  }

  /// The height of one shelf with its books and headroom.
  static const shelfHeight = _headroom + BookLook.shelf + Wood.board;
  static const _headroom = 16.0;

  @override
  State<Bookcase> createState() => _BookcaseState();
}

class _BookcaseState extends State<Bookcase>
    with SingleTickerProviderStateMixin {
  late final _controller = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 760),
    value: 1,
  );
  List<_Shelf> _shelves = const [];
  double? _width;

  static const _gap = 1.5;

  /// On the newest book, to find it on the page.
  final _newest = GlobalKey();

  @override
  void didUpdateWidget(Bookcase old) {
    super.didUpdateWidget(old);
    if (widget.newcomer != null && widget.newcomer != old.newcomer) {
      WidgetsBinding.instance.addPostFrameCallback((_) => _showNewest());
    }
    final width = _width;
    if (width == null || _standing(old.books) == _standing(widget.books)) {
      return;
    }
    _arrange(width);
    context.calm ? _controller.value = 1 : _controller.forward(from: 0);
  }

  void _showNewest() {
    final spot = _newest.currentContext;
    if (!mounted || spot == null) return;
    Scrollable.ensureVisible(
      spot,
      alignment: .45,
      duration: context.motion(Motion.slow),
      curve: Motion.move,
    );
  }

  /// Only the order and size of the books matter to the arrangement.
  String _standing(List<Book> books) =>
      [for (final b in books) '${b.id}${b.shelf}${b.title}'].join('|');

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  /// Works out where everything goes, starting from where it is now.
  void _arrange(double width) {
    final t = _controller.value;
    final first = _width == null;
    // A turned phone is a new bookcase, not books on the move.
    final before = _width == width ? _shelves : const <_Shelf>[];
    _width = width;
    final room = width - widget.margin * 2;
    final rows = <List<(Book?, double, String?)>>[];
    var x = 0.0;
    for (final (i, b) in widget.books.indexed) {
      final w = BookLook.of(b, dark: false).thickness;
      final wraps = rows.isEmpty || x + w > room;
      if (wraps) {
        rows.add([]);
        x = 0;
      }
      rows.last.add((b, x, widget.tab(b, wraps ? null : widget.books[i - 1])));
      x += w + _gap;
    }
    if (rows.isNotEmpty && x + 6 + Bookend.size.width <= room) {
      rows.last.add((null, x + 6, null));
    }
    _shelves = [
      for (var r = 0; r < math.max(rows.length, before.length); r++)
        _Shelf.after(
          r < before.length ? before[r] : null,
          t,
          r < rows.length ? rows[r] : const [],
          appearing: first,
        ),
    ]..removeWhere((s) => s.from == 0 && s.to == 0);
  }

  @override
  Widget build(BuildContext context) {
    final library = context.watch<LibraryStore>();
    return LayoutBuilder(
      builder: (context, box) {
        if (_width != box.maxWidth) {
          final first = _width == null;
          _arrange(box.maxWidth);
          _controller.value = 1;
          if (first && !context.calm) _controller.forward(from: 0);
        }
        final shelves = [
          for (final s in _shelves)
            (s, [for (final a in s.actors) _figure(a, library)]),
        ];
        return AnimatedBuilder(
          animation: _controller,
          builder: (context, _) => Column(
            children: [
              for (final (s, figures) in shelves)
                if (!s.goneAt(_controller.value))
                  _row(s, figures, _controller.value),
            ],
          ),
        );
      },
    );
  }

  Widget _figure(_Actor a, LibraryStore library) {
    final book = a.book;
    if (book == null) return const Bookend();
    final out = library.available(book.id) == 0;
    final spine = Pressable(
      onTap: () => openBook(context, book, place: widget.place),
      label: '${book.title} by ${book.author}${out ? ', all copies out' : ''}',
      excludeChildSemantics: true,
      // Leans out towards the finger rather than away from it.
      dip: 1.05,
      radius: 3,
      child: BookSpine(book, out: out),
    );
    // A book on its way out shares its id with the one coming in below.
    if (a.toSink == 1) return IgnorePointer(child: spine);
    return BookHero(
      key: book.id == widget.newcomer ? _newest : null,
      place: widget.place,
      book: book,
      child: spine,
    );
  }

  Widget _row(_Shelf s, List<Widget> figures, double t) => ClipRect(
    child: Align(
      alignment: Alignment.bottomCenter,
      heightFactor: s.openAt(t),
      child: SizedBox(
        height: Bookcase.shelfHeight,
        child: Stack(
          children: [
            Positioned.fill(
              bottom: Wood.board,
              child: ClipRect(
                child: Stack(
                  clipBehavior: Clip.none,
                  children: [
                    for (final (i, a) in s.actors.indexed)
                      if (!a.goneAt(t))
                        Positioned(
                          key: ValueKey(a.id),
                          left: widget.margin + a.xAt(t),
                          bottom: 0,
                          child: Transform.translate(
                            offset: Offset(0, a.sinkAt(t) * BookLook.shelf),
                            child: Transform.rotate(
                              angle: a.leanAt(t),
                              alignment: Alignment.bottomCenter,
                              child: figures[i],
                            ),
                          ),
                        ),
                  ],
                ),
              ),
            ),
            Positioned(
              left: 0,
              right: 0,
              bottom: 0,
              child: Board(
                child: ExcludeSemantics(
                  child: Stack(
                    children: [
                      for (final a in s.actors)
                        if (a.tab case final tab? when !a.goneAt(t))
                          Positioned(
                            key: ValueKey(a.id),
                            left: widget.margin + a.xAt(t),
                            top: 1.5,
                            child: Opacity(
                              opacity: 1 - a.sinkAt(t),
                              child: ShelfTab(tab),
                            ),
                          ),
                    ],
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    ),
  );
}

/// One shelf, on its way from one arrangement to the next.
class _Shelf {
  _Shelf(this.actors, {required this.from, required this.to});

  /// The shelf that follows [before], caught at [t], holding [next].
  factory _Shelf.after(
    _Shelf? before,
    double t,
    List<(Book?, double, String?)> next, {
    required bool appearing,
  }) {
    final was = {for (final a in before?.actors ?? const <_Actor>[]) a.id: a};
    return _Shelf(
      [
        for (final MapEntry(:key, value: a) in was.entries)
          if (!next.any((n) => (n.$1?.id ?? _Actor.end) == key) &&
              a.sinkAt(t) < 1)
            _Actor(
              a.book,
              tab: a.tab,
              fromX: a.xAt(t),
              toX: a.xAt(t),
              fromSink: a.sinkAt(t),
              toSink: 1,
            ),
        for (final (i, (book, x, tab)) in next.indexed)
          _Actor(
            book,
            tab: tab,
            fromX: was[book?.id ?? _Actor.end]?.xAt(t) ?? x,
            toX: x,
            fromSink: was[book?.id ?? _Actor.end]?.sinkAt(t) ?? 1,
            toSink: 0,
            // On first sight they rise one after another, left to right.
            rise: appearing
                ? (math.min(i, 6) * .07, .55 + math.min(i, 6) * .07)
                : (.4, .95),
          ),
      ],
      from: before?.openAt(t) ?? (appearing ? 1 : 0),
      to: next.isEmpty ? 0 : 1,
    );
  }

  final List<_Actor> actors;

  /// Whether the shelf is there at all, before and after.
  final double from;
  final double to;

  double openAt(double t) =>
      lerpDouble(from, to, Motion.move.transform(_part(t, .25, .9)))!;

  /// Whether it has closed for good.
  bool goneAt(double t) => to == 0 && openAt(t) == 0;
}

/// One book, or the bookend, moving along its shelf.
class _Actor {
  const _Actor(
    this.book, {
    required this.tab,
    required this.fromX,
    required this.toX,
    required this.fromSink,
    required this.toSink,
    this.rise = (0, 1),
  });

  static const end = 'bookend';

  final Book? book;
  final String? tab;
  final double fromX;
  final double toX;

  /// 0 is standing on the shelf, 1 is out of sight behind it.
  final double fromSink;
  final double toSink;

  /// The part of the motion in which it rises.
  final (double, double) rise;

  String get id => book?.id ?? end;

  double _slide(double t) => Motion.move.transform(_part(t, .2, .92));

  double xAt(double t) => lerpDouble(fromX, toX, _slide(t))!;

  double sinkAt(double t) => toSink > fromSink
      ? lerpDouble(fromSink, toSink, Motion.exit.transform(_part(t, 0, .42)))!
      : lerpDouble(
          fromSink,
          toSink,
          Motion.enter.transform(_part(t, rise.$1, rise.$2)),
        )!;

  /// Whether it has left for good, so that nobody can find it any more.
  bool goneAt(double t) => toSink == 1 && sinkAt(t) == 1;

  /// Books tip a little as they are pushed along, then stand up again.
  double leanAt(double t) =>
      math.sin(_slide(t) * math.pi) * ((toX - fromX) / 900).clamp(-.07, .07);
}

/// How far [t] is through the stretch between [from] and [to].
double _part(double t, double from, double to) =>
    ((t - from) / (to - from)).clamp(0.0, 1.0);

/// By shelf mark, then title, the way they stand in the room.
List<Book> inShelfOrder(List<Book> books) => [...books]
  ..sort((a, b) {
    final byShelf = a.shelf.compareTo(b.shelf);
    return byShelf != 0 ? byShelf : a.title.compareTo(b.title);
  });
