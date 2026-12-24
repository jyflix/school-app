import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../app/people.dart';
import '../../core/core.dart';
import '../../data/data.dart';
import 'book_page.dart';
import 'desk_words.dart';
import 'slip.dart';

/// Opens someone's library card: every book they have had and brought back.
Future<void> showLibraryCard(BuildContext context, Person person) =>
    showSheet(context, builder: (_) => _LibraryCard(person));

class _LibraryCard extends StatelessWidget {
  const _LibraryCard(this.person);

  final Person person;

  @override
  Widget build(BuildContext context) {
    final library = context.watch<LibraryStore>();
    final fmt = context.fmt;
    final type = context.type;
    final read = library.loansOf(person.id).where((l) => !l.isOut).toList();
    return DecoratedBox(
      decoration: BoxDecoration(
        color: SlipInk.paper,
        borderRadius: BorderRadius.circular(10),
      ),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(18, 16, 18, 14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              'Read before',
              style: type.title.copyWith(color: SlipInk.print),
            ),
            Text(
              '${person.displayName}, ${describe(context, person)}, '
              'card ${cardNumber(person.id)}',
              style: type.small.copyWith(color: SlipInk.print),
            ),
            const SizedBox(height: 12),
            for (final l in read)
              Pressable(
                onTap: () {
                  final navigator = Navigator.of(context);
                  navigator
                    ..pop()
                    ..push(
                      MaterialPageRoute<void>(
                        builder: (_) => BookPage(l.bookId),
                      ),
                    );
                },
                radius: 4,
                child: DecoratedBox(
                  decoration: const BoxDecoration(
                    border: Border(top: BorderSide(color: SlipInk.rule)),
                  ),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(vertical: 12),
                    child: Row(
                      children: [
                        Expanded(
                          child: Text(
                            library.book(l.bookId).title,
                            style: type.row.copyWith(color: SlipInk.print),
                          ),
                        ),
                        const SizedBox(width: 12),
                        Text(
                          stampDate(fmt, l.returnedOn!),
                          style: type.number.copyWith(
                            fontSize: 14.5,
                            color: SlipInk.stamp,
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
    );
  }
}
