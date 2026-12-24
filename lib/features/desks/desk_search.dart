import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../app/people.dart';
import '../../core/core.dart';
import '../../data/data.dart';
import 'desk_rows.dart';
import 'desk_words.dart';

/// Whether [person] fits what was typed: part of a name, or the start of the
/// number on their card.
bool matchesPerson(Person person, String query) {
  final q = query.trim().toLowerCase();
  if (q.isEmpty) return true;
  return person.name.toLowerCase().contains(q) ||
      person.displayName.toLowerCase().contains(q) ||
      (int.tryParse(q) != null && cardNumber(person.id).startsWith(q));
}

/// A search box with what it finds listed underneath.
class _FindBox<T> extends StatefulWidget {
  const _FindBox({
    super.key,
    required this.hint,
    required this.find,
    required this.row,
    required this.nothing,
    required this.idle,
  });

  final String hint;
  final List<T> Function(String query) find;
  final Widget Function(T found) row;

  /// Said when nothing fits.
  final String nothing;

  /// Shown until something is typed.
  final Widget idle;

  @override
  State<_FindBox<T>> createState() => _FindBoxState<T>();
}

class _FindBoxState<T> extends State<_FindBox<T>> {
  String _query = '';

  static const _most = 6;

  @override
  Widget build(BuildContext context) {
    final searching = _query.trim().isNotEmpty;
    final found = searching ? widget.find(_query) : const [];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SearchField(
          hint: widget.hint,
          onChanged: (v) => setState(() => _query = v),
        ),
        AnimatedSize(
          duration: context.motion(Motion.base),
          curve: Motion.enter,
          alignment: Alignment.topCenter,
          child: !searching
              ? widget.idle
              : Padding(
                  padding: const EdgeInsets.only(top: 6),
                  child: found.isEmpty
                      ? Padding(
                          padding: const EdgeInsets.symmetric(vertical: 12),
                          child: Text(
                            widget.nothing,
                            style: context.type.small,
                          ),
                        )
                      : Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Rows(
                              children: [
                                for (final f in found.take(_most))
                                  widget.row(f as T),
                              ],
                            ),
                            if (found.length > _most)
                              Padding(
                                padding: const EdgeInsets.only(top: 6),
                                child: Text(
                                  '${found.length - _most} more. Keep typing '
                                  'to narrow it down.',
                                  style: context.type.caption,
                                ),
                              ),
                          ],
                        ),
                ),
        ),
      ],
    );
  }
}

/// Finds a borrower by name or card number.
class BorrowerSearch extends StatelessWidget {
  const BorrowerSearch({super.key, required this.onPick, required this.idle});

  final ValueChanged<Person> onPick;
  final Widget idle;

  @override
  Widget build(BuildContext context) {
    final directory = context.watch<DirectoryStore>();
    final library = context.watch<LibraryStore>();
    return _FindBox<Person>(
      hint: 'Name or card number',
      nothing: 'Nobody has that name or card number.',
      idle: idle,
      find: (q) => [
        for (final p in <Person>[
          ...directory.students,
          ...directory.staffMembers,
        ])
          if (matchesPerson(p, q)) p,
      ],
      row: (p) {
        final out = library.loansOf(p.id).where((l) => l.isOut).length;
        return PersonTile(
          p,
          subtitle:
              '${describe(context, p)}, '
              '${out == 0 ? 'nothing out' : '${Fmt.count(out, 'book')} out'}',
          onTap: () => onPick(p),
        );
      },
    );
  }
}

/// Finds a book by title or author.
class BookSearch extends StatelessWidget {
  const BookSearch({super.key, required this.onPick, required this.idle});

  final ValueChanged<Book> onPick;
  final Widget idle;

  @override
  Widget build(BuildContext context) => _FindBox<Book>(
    hint: 'Title or author',
    nothing: 'No book has that title or author.',
    idle: idle,
    find: context.watch<LibraryStore>().search,
    row: (b) => BookRow(b, end: CopiesTag(b), onTap: () => onPick(b)),
  );
}
