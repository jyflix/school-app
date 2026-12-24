import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../core/core.dart';
import '../../data/data.dart';
import 'book_art.dart';

/// One place for each book a person may have out: a small cover where they have
/// one, an outline where they could take another.
class LoanSlots extends StatelessWidget {
  const LoanSlots(this.personId, {super.key, this.width = 21});

  final String personId;
  final double width;

  @override
  Widget build(BuildContext context) {
    final library = context.watch<LibraryStore>();
    final out = library.loansOf(personId).where((l) => l.isOut).toList();
    return Semantics(
      label: '${out.length} of ${LibraryStore.maxLoans} books out',
      excludeSemantics: true,
      child: Row(
        mainAxisSize: MainAxisSize.min,
        spacing: 4,
        children: [
          for (var i = 0; i < LibraryStore.maxLoans; i++)
            AnimatedSwitcher(
              duration: context.motion(Motion.slow),
              switchInCurve: Motion.pop,
              transitionBuilder: (child, t) =>
                  ScaleTransition(scale: t, child: child),
              child: i < out.length
                  ? BookCover(
                      library.book(out[i].bookId),
                      key: ValueKey(out[i].id),
                      width: width,
                    )
                  : Container(
                      key: const ValueKey('free'),
                      width: width,
                      height: width * 1.5,
                      decoration: BoxDecoration(
                        border: Border.all(
                          color: context.colors.ink.withValues(alpha: .28),
                          width: 1.4,
                        ),
                        borderRadius: BorderRadius.circular(2.5),
                      ),
                    ),
            ),
        ],
      ),
    );
  }
}
