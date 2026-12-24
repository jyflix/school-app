import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../app/nav.dart';
import '../../core/core.dart';
import '../../data/data.dart';
import 'card_pile.dart';
import 'deck.dart';
import 'study_mark.dart';

/// A student's flashcard decks. The one most worth practising lies open at the
/// top, showing the first card still to learn.
class FlashcardsPage extends StatelessWidget {
  const FlashcardsPage({super.key});

  @override
  Widget build(BuildContext context) {
    final me = context.watch<SessionStore>().focusStudent;
    final directory = context.read<DirectoryStore>();
    final learning = context.watch<LearningStore>();
    final decks = learning.decksFor(directory.classById(me.classId).grade);
    int known(FlashDeck d) => learning.knownCards(d.id, me.id).length;

    // Carry on with a deck that has been started, or else open the first one
    // with anything left.
    final open = decks.where((d) => known(d) < d.cards.length);
    final next =
        open.where((d) => known(d) > 0).firstOrNull ?? open.firstOrNull;

    return PageFrame(
      title: Feature.flashcards.title,
      children: [
        if (decks.isEmpty)
          const EmptyState(
            title: 'No decks yet',
            message:
                'Decks for your year show up here once your teachers add '
                'them.',
            moment: 1.25,
          ),
        if (next != null) _Next(next, me),
        if (decks.isNotEmpty && next == null)
          const EmptyState(
            title: 'You know every card',
            message: 'Open a deck to go through it again before an exam.',
            compact: true,
          ),
        if (decks.isNotEmpty)
          Section(
            title: 'Your decks',
            child: Rows(
              indent: 60,
              children: [for (final d in decks) _DeckRow(d, known(d))],
            ),
          ),
      ],
    );
  }
}

/// The deck to pick up now, drawn as the stack it is.
class _Next extends StatelessWidget {
  const _Next(this.deck, this.me);

  final FlashDeck deck;
  final Student me;

  @override
  Widget build(BuildContext context) {
    final type = context.type;
    final known = context.watch<LearningStore>().knownCards(deck.id, me.id);
    final left = [
      for (var i = 0; i < deck.cards.length; i++)
        if (!known.contains(i)) deck.cards[i],
    ];
    void practise() => context.push(DeckPage(deck.id));
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const SizedBox(height: 4),
        Pressable(
          onTap: practise,
          label: 'Practise ${deck.title}',
          excludeChildSemantics: true,
          radius: Corners.sheet,
          child: SizedBox(
            height: 168 + Pile.edges,
            child: PileHero(
              deckId: deck.id,
              cards: left,
              subjectId: deck.subjectId,
              child: CardPile(left, deck.subjectId),
            ),
          ),
        ),
        const SizedBox(height: 18),
        Text(deck.title, style: type.title),
        const SizedBox(height: 2),
        Text(
          known.isEmpty
              ? '${Fmt.count(left.length, 'card')} to learn'
              : '${known.length} known, ${left.length} still to learn',
          style: type.small,
        ),
        const SizedBox(height: 14),
        AppButton(
          known.isEmpty ? 'Start this deck' : 'Carry on',
          wide: true,
          onPressed: practise,
        ),
      ],
    );
  }
}

class _DeckRow extends StatelessWidget {
  const _DeckRow(this.deck, this.known);

  final FlashDeck deck;
  final int known;

  @override
  Widget build(BuildContext context) {
    final total = deck.cards.length;
    final all = known == total;
    return RowTile(
      leading: StudyMark(StudyKind.cards, deck.subjectId),
      title: deck.title,
      subtitleWidget: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            all
                ? 'You know all $total'
                : known == 0
                ? Fmt.count(total, 'card')
                : 'You know $known of $total',
            style: context.type.small,
          ),
          const SizedBox(height: 7),
          ProgressLine(known / total, height: 6),
        ],
      ),
      trailing: all
          ? Icon(
              Symbols.check_circle_rounded,
              fill: 1,
              color: context.colors.goodText,
            )
          : null,
      onTap: () => context.push(DeckPage(deck.id)),
    );
  }
}
