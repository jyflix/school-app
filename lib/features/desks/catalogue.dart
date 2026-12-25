import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../core/core.dart';
import '../../data/data.dart';
import 'book_art.dart';
import 'book_open.dart';
import 'desk_rows.dart';
import 'shelf.dart';

/// Which part of the library to look at: one kind of book, or the books that go
/// out most.
typedef BookPick = ({Genre? genre, bool popular});

const everyBook = (genre: null, popular: false);

/// Books to browse, as shelves or as a list. Gives back slivers, so a long list
/// is only built as far as it is scrolled.
List<Widget> catalogue(
  BuildContext context, {
  required String query,
  required BookPick pick,
  required ValueChanged<BookPick> onPick,
  required bool asList,
  required String place,
  String? newcomer,
}) {
  final library = context.watch<LibraryStore>();
  final found = library.search(query, genre: pick.genre);
  final times = {
    if (pick.popular)
      for (final p in library.popular(take: 12)) p.book.id: p.times,
  };
  final books = pick.popular
      ? ([
          for (final b in found)
            if (times.containsKey(b.id)) b,
        ]..sort((a, b) => times[b.id]!.compareTo(times[a.id]!)))
      : inShelfOrder(found);
  final side = PageFrame.margin(context);
  final anyOut = books.any((b) => library.available(b.id) == 0);
  return [
    SliverToBoxAdapter(
      child: Choices<BookPick>(
        edge: side,
        value: pick,
        icons: const {(genre: null, popular: true): Symbols.favorite_rounded},
        options: [
          (everyBook, 'All'),
          (const (genre: null, popular: true), 'Popular'),
          for (final g in Genre.values) ((genre: g, popular: false), g.label),
        ],
        onChanged: onPick,
      ),
    ),
    FreshSliver(
      // On the shelves the books make way for each other themselves.
      value: asList ? pick : null,
      sliver: asList
          ? PageFrame.gutter(
              context,
              sliver: SliverList.separated(
                itemCount: books.length,
                separatorBuilder: (_, _) =>
                    Divider(indent: 56, height: 1, color: context.colors.line),
                itemBuilder: (context, i) => _ListedBook(
                  books[i],
                  place: place,
                  times: times[books[i].id],
                ),
              ),
            )
          : SliverToBoxAdapter(
              child: Bookcase(
                books: books,
                place: place,
                margin: side,
                newcomer: newcomer,
                tab: pick.popular
                    ? (book, _) => '${times[book.id]}\u00d7'
                    : Bookcase.shelfMark,
              ),
            ),
    ),
    if (books.isEmpty)
      const SliverToBoxAdapter(
        child: EmptyState(
          title: 'No book matches that',
          message: 'Try part of the title, or another kind of book.',
          compact: true,
          moment: 1.25,
        ),
      )
    else if (!asList && anyOut)
      SliverToBoxAdapter(
        child: Padding(
          padding: EdgeInsets.fromLTRB(side, 14, side, 0),
          child: Text(
            'A dashed outline means every copy is out.',
            style: context.type.caption,
          ),
        ),
      ),
  ];
}

class _ListedBook extends StatelessWidget {
  const _ListedBook(this.book, {required this.place, required this.times});

  final Book book;
  final String place;

  /// How often it has been borrowed, when that is what the list is about.
  final int? times;

  @override
  Widget build(BuildContext context) => BookRow(
    book,
    subtitle: times == null
        ? '${book.author}, shelf ${book.shelf}'
        : '${book.author}, borrowed ${Fmt.count(times!, 'time')}',
    leading: BookHero(
      place: place,
      book: book,
      child: BookCover(book, width: BookRow.cover),
    ),
    end: CopiesTag(book),
    onTap: () => openBook(context, book, place: place),
  );
}

/// Switches between shelves and a plain list.
class ListToggle extends StatelessWidget {
  const ListToggle({super.key, required this.asList, required this.onChanged});

  final bool asList;
  final ValueChanged<bool> onChanged;

  @override
  Widget build(BuildContext context) => RoundButton(
    icon: asList ? Symbols.shelves_rounded : Symbols.view_list_rounded,
    label: asList ? 'Show shelves' : 'Show a list',
    onTap: () => onChanged(!asList),
  );
}
