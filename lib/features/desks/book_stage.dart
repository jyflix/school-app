import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../core/core.dart';
import '../../data/data.dart';
import 'book_art.dart';
import 'book_look.dart';
import 'book_open.dart';
import 'shelf_wood.dart';

/// The top of a book's page: the book facing out on its shelf, with every copy
/// the school owns beside it.
class BookStage extends StatelessWidget {
  const BookStage(this.book, {super.key, this.place});

  final Book book;

  /// Where the book flew in from, if it did.
  final String? place;

  static const coverWidth = 148.0;

  @override
  Widget build(BuildContext context) {
    final side = PageFrame.margin(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: EdgeInsets.fromLTRB(side, 6, side, 0),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              BookHero(
                place: place,
                book: book,
                child: BookCover(book, width: coverWidth),
              ),
              const SizedBox(width: 18),
              Expanded(child: _Copies(book)),
            ],
          ),
        ),
        Board(
          child: Padding(
            padding: EdgeInsets.only(left: side + coverWidth + 18, top: 1.5),
            child: Align(
              alignment: Alignment.topLeft,
              child: ExcludeSemantics(child: ShelfTab(book.shelf)),
            ),
          ),
        ),
      ],
    );
  }
}

/// One spine for each copy: standing if it is in, tagged if it is being kept
/// for someone, an outline if it is out.
class _Copies extends StatelessWidget {
  const _Copies(this.book);

  final Book book;

  @override
  Widget build(BuildContext context) {
    final library = context.watch<LibraryStore>();
    final free = library.available(book.id);
    final held = library.queueFor(book.id).where((r) => r.ready).length;
    final out = math.max(0, book.copies - free - held);
    final look = context.lookOf(book);
    return Semantics(
      label:
          '${Fmt.count(book.copies, 'copy', 'copies')}: $free on the shelf'
          '${held > 0 ? ', $held kept at the desk' : ''}'
          '${out > 0 ? ', $out out' : ''}',
      child: LayoutBuilder(
        builder: (context, box) {
          final each = math.min(
            look.thickness,
            (box.maxWidth - (book.copies - 1) * 2) / book.copies,
          );
          return Row(
            crossAxisAlignment: CrossAxisAlignment.end,
            spacing: 2,
            children: [
              for (var i = 0; i < book.copies; i++)
                Reveal(
                  order: 3 + i,
                  from: const Offset(0, 24),
                  child: i >= free && i < free + held
                      ? _Kept(child: BookSpine(book, width: each))
                      : BookSpine(book, width: each, out: i >= free + held),
                ),
            ],
          );
        },
      ),
    );
  }
}

/// A slip of paper sticking out of the top of a book that is kept for someone.
class _Kept extends StatelessWidget {
  const _Kept({required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) => Stack(
    clipBehavior: Clip.none,
    alignment: Alignment.topCenter,
    children: [
      Positioned(
        top: -13,
        child: Container(
          width: 15,
          height: 24,
          decoration: BoxDecoration(
            color: context.colors.accent,
            borderRadius: const BorderRadius.vertical(top: Radius.circular(2)),
          ),
        ),
      ),
      child,
    ],
  );
}
