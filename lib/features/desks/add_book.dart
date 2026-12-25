import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../core/core.dart';
import '../../data/data.dart';
import 'book_art.dart';
import 'shelf_wood.dart';

/// Writes up a new book, or corrects [book]. A new one wears a paper jacket that
/// fills in as you type, and gets its cloth when it goes on the shelf. Returns
/// the [Book] as it was typed in, or nothing.
class AddBookPage extends StatefulWidget {
  const AddBookPage({super.key, this.book});

  final Book? book;

  @override
  State<AddBookPage> createState() => _AddBookPageState();
}

class _AddBookPageState extends State<AddBookPage> {
  final _title = TextEditingController();
  final _author = TextEditingController();
  final _year = TextEditingController();
  final _pages = TextEditingController();
  final _shelf = TextEditingController();
  final _blurb = TextEditingController();
  final _titleFocus = FocusNode();
  final _authorFocus = FocusNode();
  final _yearFocus = FocusNode();
  final _pagesFocus = FocusNode();
  final _shelfFocus = FocusNode();
  Genre _genre = Genre.adventure;
  int _copies = 1;

  /// Copies that are out or kept for someone stay the library's.
  int _fewest = 1;

  /// Set after the first try, so nothing is marked wrong before it is typed.
  bool _tried = false;

  /// What the form said when it opened.
  late final List<Object> _first;

  List<Object> get _said => [
    for (final f in [_title, _author, _year, _pages, _shelf, _blurb])
      f.text.trim(),
    _genre,
    _copies,
  ];

  @override
  void initState() {
    super.initState();
    _fillIn(widget.book);
    _first = _said;
  }

  void _fillIn(Book? book) {
    if (book == null) {
      _shelf.text = _markFor(_genre);
      return;
    }
    _title.text = book.title;
    _author.text = book.author;
    _genre = book.genre;
    _year.text = '${book.year}';
    _pages.text = '${book.pages}';
    _shelf.text = book.shelf;
    _copies = book.copies;
    _fewest = math.max(1, context.read<LibraryStore>().inUse(book.id));
    _blurb.text = book.blurb;
  }

  @override
  void dispose() {
    for (final c in [_title, _author, _year, _pages, _shelf, _blurb]) {
      c.dispose();
    }
    for (final f in [
      _titleFocus,
      _authorFocus,
      _yearFocus,
      _pagesFocus,
      _shelfFocus,
    ]) {
      f.dispose();
    }
    super.dispose();
  }

  /// Where most books of this kind already stand.
  String _markFor(Genre genre) {
    final counts = <String, int>{};
    for (final b in context.read<LibraryStore>().search('', genre: genre)) {
      counts[b.shelf] = (counts[b.shelf] ?? 0) + 1;
    }
    if (counts.isEmpty) return '';
    return counts.entries.reduce((a, b) => b.value > a.value ? b : a).key;
  }

  void _pickGenre(Genre genre) => setState(() {
    // Follows the kind of book until someone types a shelf of their own.
    if (_shelf.text.isEmpty || _shelf.text == _markFor(_genre)) {
      _shelf.text = _markFor(genre);
    }
    _genre = genre;
  });

  int get _thisYear => context.read<SchoolClock>().now.year;

  String? get _titleError =>
      _title.text.trim().isEmpty ? 'Type the title' : null;
  String? get _authorError =>
      _author.text.trim().isEmpty ? 'Type who wrote it' : null;
  String? get _yearError => switch (int.tryParse(_year.text)) {
    null => 'Type a year',
    < 1000 => 'Use four digits',
    final y when y > _thisYear => 'That is in the future',
    _ => null,
  };
  String? get _pagesError => switch (int.tryParse(_pages.text)) {
    null || 0 => 'Type how many',
    _ => null,
  };
  String? get _shelfError =>
      RegExp(r'^[A-Z]\d{1,2}$').hasMatch(_shelf.text.trim().toUpperCase())
      ? null
      : 'Use a letter and a number, like A4';

  void _save() {
    setState(() => _tried = true);
    final wrong = [
      (_titleError, _titleFocus),
      (_authorError, _authorFocus),
      (_yearError, _yearFocus),
      (_pagesError, _pagesFocus),
      (_shelfError, _shelfFocus),
    ].where((e) => e.$1 != null).firstOrNull;
    if (wrong != null) {
      Haptic.warn(context);
      wrong.$2.requestFocus();
      return;
    }
    Navigator.pop(
      context,
      Book(
        id: widget.book?.id ?? '',
        title: _title.text.trim(),
        author: _author.text.trim(),
        genre: _genre,
        year: int.parse(_year.text),
        pages: int.parse(_pages.text),
        shelf: _shelf.text.trim().toUpperCase(),
        copies: _copies,
        blurb: _blurb.text.trim(),
      ),
    );
  }

  String? _shown(String? error) => _tried ? error : null;

  @override
  Widget build(BuildContext context) {
    void typed(String _) => setState(() {});
    final digits = [FilteringTextInputFormatter.digitsOnly];
    return KeepWriting(
      fields: [_title, _author, _year, _pages, _shelf, _blurb],
      begun: () => !listEquals(_said, _first),
      loss:
          'What you ${widget.book == null ? 'wrote' : 'changed'} will be lost.',
      stay: widget.book == null ? 'Keep writing' : 'Stay here',
      child: PageFrame(
        title: widget.book == null ? 'Add a book' : 'Change this book',
        bottom: AppButton(
          widget.book == null ? 'Put it on the shelf' : 'Save changes',
          wide: true,
          onPressed: _save,
        ),
        slivers: [
          SliverToBoxAdapter(
            child: _Preview(
              of: widget.book?.id,
              title: _title.text.trim(),
              author: _author.text.trim(),
              genre: _genre,
              shelf: _shelfError == null
                  ? _shelf.text.trim().toUpperCase()
                  : null,
            ),
          ),
          PageFrame.gutter(
            context,
            sliver: SliverToBoxAdapter(child: _form(typed, digits)),
          ),
        ],
      ),
    );
  }

  Widget _form(ValueChanged<String> typed, List<TextInputFormatter> digits) =>
      Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const SizedBox(height: 22),
          AppField(
            label: 'Title',
            controller: _title,
            focusNode: _titleFocus,
            capitalization: TextCapitalization.words,
            error: _shown(_titleError),
            onChanged: typed,
          ),
          const SizedBox(height: 18),
          AppField(
            label: 'Author',
            controller: _author,
            focusNode: _authorFocus,
            capitalization: TextCapitalization.words,
            error: _shown(_authorError),
            onChanged: typed,
          ),
          const SizedBox(height: 18),
          const FieldLabel('Kind of book'),
          const SizedBox(height: 9),
          Choices<Genre>(
            wrap: true,
            value: _genre,
            options: [for (final g in Genre.values) (g, g.label)],
            onChanged: _pickGenre,
          ),
          const SizedBox(height: 18),
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            spacing: 14,
            children: [
              Expanded(
                child: AppField(
                  label: 'Year',
                  controller: _year,
                  focusNode: _yearFocus,
                  keyboard: TextInputType.number,
                  formatters: digits,
                  maxLength: 4,
                  error: _shown(_yearError),
                  onChanged: typed,
                ),
              ),
              Expanded(
                child: AppField(
                  label: 'Pages',
                  controller: _pages,
                  focusNode: _pagesFocus,
                  keyboard: TextInputType.number,
                  formatters: digits,
                  maxLength: 4,
                  error: _shown(_pagesError),
                  onChanged: typed,
                ),
              ),
            ],
          ),
          const SizedBox(height: 18),
          AppField(
            label: 'Shelf',
            controller: _shelf,
            focusNode: _shelfFocus,
            capitalization: TextCapitalization.characters,
            maxLength: 3,
            help: widget.book == null
                ? 'Filled in from the kind of book. Change it if you like.'
                : null,
            error: _shown(_shelfError),
            onChanged: typed,
          ),
          const SizedBox(height: 18),
          CountField(
            label: 'Copies',
            value: _copies,
            min: _fewest,
            max: 30,
            onChanged: (v) => setState(() => _copies = v),
          ),
          if (_fewest > 1)
            Text(
              '$_fewest are out or kept at the desk.',
              style: context.type.small,
            ),
          const SizedBox(height: 18),
          AppField(
            label: 'What it is about',
            controller: _blurb,
            hint: 'A line or two for readers. You can leave this out.',
            lines: 3,
          ),
        ],
      );
}

/// The book so far, in a plain paper jacket, on the shelf it will go to.
class _Preview extends StatelessWidget {
  const _Preview({
    required this.of,
    required this.title,
    required this.author,
    required this.genre,
    required this.shelf,
  });

  /// The id of a book that has its cloth already.
  final String? of;
  final String title;
  final String author;
  final Genre genre;
  final String? shelf;

  @override
  Widget build(BuildContext context) {
    final draft = Book(
      id: of ?? 'draft-${genre.name}',
      title: title.isEmpty ? 'Title' : title,
      author: author.isEmpty ? 'Author' : author,
      genre: genre,
      year: 0,
      pages: 200,
      shelf: shelf ?? '',
      copies: 1,
      blurb: '',
    );
    return ExcludeSemantics(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          AnimatedSwitcher(
            duration: context.motion(Motion.base),
            transitionBuilder: crossFade,
            child: BookCover(
              draft,
              key: ValueKey(genre),
              width: 124,
              blank: of == null,
            ),
          ),
          Board(child: Center(child: shelf == null ? null : ShelfTab(shelf!))),
        ],
      ),
    );
  }
}
