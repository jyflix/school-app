import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../app/nav.dart';
import '../../core/core.dart';
import '../../data/data.dart';
import 'add_book.dart';
import 'book_open.dart';
import 'catalogue.dart';
import 'desk_rows.dart';

/// Every book in the library, standing where it stands in the room.
class BooksPage extends StatefulWidget {
  const BooksPage({super.key});

  @override
  State<BooksPage> createState() => _BooksPageState();
}

class _BooksPageState extends State<BooksPage> {
  final _search = TextEditingController();
  BookPick _pick = everyBook;

  /// Null until someone chooses; large text starts with the list.
  bool? _asList;
  String? _newcomer;

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  Future<void> _add() async {
    final draft = await context.push<NewBook>(const AddBookPage());
    if (draft == null || !mounted) return;
    final library = context.read<LibraryStore>();
    final before = {for (final b in library.books) b.id};
    // Added now that the shelf is showing again, so it can be seen to arrive.
    library.addBook(
      title: draft.title,
      author: draft.author,
      genre: draft.genre,
      year: draft.year,
      pages: draft.pages,
      shelf: draft.shelf,
      copies: draft.copies,
      blurb: draft.blurb,
    );
    final book = library.books.firstWhere((b) => !before.contains(b.id));
    _search.clear();
    setState(() {
      _pick = everyBook;
      _newcomer = book.id;
    });
    Toast.show(
      context,
      '${book.title} is on shelf ${book.shelf}',
      icon: Symbols.shelves_rounded,
      action: 'Open',
      onAction: () {
        if (mounted) openBook(context, book, place: 'books');
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final asList = _asList ?? hasLargeText(context);
    return PageFrame(
      title: Feature.books.title,
      actions: [
        ListToggle(
          asList: asList,
          onChanged: (v) => setState(() => _asList = v),
        ),
      ],
      pinned: SearchField(
        hint: 'Search title or author',
        controller: _search,
        onChanged: (_) => setState(() {}),
      ),
      floating: FloatingAction(
        'Add a book',
        icon: Symbols.add_rounded,
        onTap: _add,
      ),
      slivers: catalogue(
        context,
        query: _search.text,
        pick: _pick,
        onPick: (p) => setState(() => _pick = p),
        asList: asList,
        place: 'books',
        newcomer: _newcomer,
      ),
    );
  }
}
