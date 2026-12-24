import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../app/people.dart';
import '../../core/core.dart';
import '../../data/data.dart';
import 'desk_rows.dart';
import 'desk_words.dart';
import 'take_back.dart';

/// Where every copy of a book is, for the librarian: in, kept, or out, with
/// whom, and who is waiting.
class KeeperStatus extends StatelessWidget {
  const KeeperStatus(this.book, {super.key});

  final Book book;

  @override
  Widget build(BuildContext context) {
    final library = context.watch<LibraryStore>();
    final directory = context.watch<DirectoryStore>();
    final fmt = context.fmt;
    final free = library.available(book.id);
    final queue = library.queueFor(book.id);
    final held = queue.where((r) => r.ready).length;
    final waiting = queue.where((r) => !r.ready).toList();
    final loans = [
      for (final l in library.openLoans)
        if (l.bookId == book.id) l,
    ];
    final headline = '$free of ${book.copies} on the shelf';
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Swap(
          value: headline,
          child: Text(
            headline,
            style: context.type.title.copyWith(fontSize: 25),
          ),
        ),
        const SizedBox(height: 5),
        Text(
          Fmt.list([
            '${loans.length} out',
            if (held > 0) '$held kept at the desk',
            if (waiting.isNotEmpty) '${waiting.length} waiting',
          ]),
          style: context.type.body,
        ),
        if (loans.isNotEmpty)
          Section(
            title: 'Who has it',
            child: Rows(
              indent: 58,
              children: [
                for (final l in loans)
                  _LoanHolder(l, person: directory.person(l.personId)),
              ],
            ),
          ),
        if (queue.isNotEmpty)
          Section(
            title: 'Waiting for it',
            child: Rows(
              indent: 58,
              children: [
                for (final r in queue)
                  RoomyRow(
                    leading: Avatar(directory.person(r.personId)),
                    title: directory.nameOf(r.personId),
                    subtitle:
                        '${describe(context, directory.person(r.personId))}, '
                        'since ${fmt.dayInline(r.at)}',
                    end: r.ready
                        ? const Tag(
                            'Ready',
                            tone: Tone.good,
                            icon: Symbols.bookmark_rounded,
                          )
                        : Tag('${ordinal(waiting.indexOf(r) + 1)} in line'),
                  ),
              ],
            ),
          ),
      ],
    );
  }
}

class _LoanHolder extends StatelessWidget {
  const _LoanHolder(this.loan, {required this.person});

  final Loan loan;
  final Person person;

  @override
  Widget build(BuildContext context) => RoomyRow(
    leading: Avatar(person),
    title: person.displayName,
    subtitle:
        '${describe(context, person)}, due ${context.fmt.dayInline(loan.dueOn)}',
    end: LoanTag(loan),
    onTap: () => showTakeBack(context, loan),
  );
}
