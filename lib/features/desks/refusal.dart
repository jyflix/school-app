import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../core/core.dart';
import '../../data/data.dart';
import 'desk_words.dart';

/// Why this person cannot have this book, and what would help.
class Refusal extends StatelessWidget {
  const Refusal(
    this.reason, {
    super.key,
    required this.book,
    required this.person,
    required this.onTakeBackFrom,
  });

  final String reason;
  final Book book;
  final Person person;
  final ValueChanged<Person> onTakeBackFrom;

  @override
  Widget build(BuildContext context) {
    final library = context.watch<LibraryStore>();
    final name = shortName(person);
    final out = library.loansOf(person.id).where((l) => l.isOut).length;
    if (out >= LibraryStore.maxLoans) {
      return Note(
        '$name ${_lower(reason)}. That is the most anyone can have at once.',
        tone: Tone.warn,
        icon: Symbols.block_rounded,
        action: 'Take one back first',
        onAction: () => onTakeBackFrom(person),
      );
    }
    if (reason.startsWith('Already')) {
      return Note(
        '$name ${_lower(reason)}.',
        tone: Tone.warn,
        icon: Symbols.block_rounded,
      );
    }
    final waiting = library.reservationOf(book.id, person.id) != null;
    final queue = library.queueFor(book.id);
    final line = queue.where((r) => !r.ready).length;
    final kept = queue.length - line;
    return Note(
      [
        '$reason.',
        if (waiting)
          '$name is already in the queue for it.'
        else ...[
          if (kept > 0) keptWords(kept, of: book),
          if (line > 0)
            '${Fmt.count(line, 'person', 'people')} waiting for it.'
          else if (kept == 0)
            'Nobody else is waiting for it.',
        ],
      ].join(' '),
      tone: Tone.warn,
      icon: Symbols.block_rounded,
      action: waiting ? null : 'Reserve it for $name',
      onAction: () => library.reserve(
        book.id,
        person.id,
        by: context.read<SessionStore>().me.id,
      ),
    );
  }

  static String _lower(String text) =>
      text[0].toLowerCase() + text.substring(1);
}
