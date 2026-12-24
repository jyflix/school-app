import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../../core/core.dart';
import '../../data/data.dart';
import 'card_face.dart';

/// How a stack of cards is built, so that it looks the same lying still on a
/// page, on its way to the next one, and in the hand.
abstract final class Pile {
  /// How many cards can be seen.
  static const visible = 4;

  /// Room under the top card for the edges of the ones beneath it.
  static const edges = 42.0;

  /// Where a card sits [depth] places down. Whole numbers are at rest.
  static Matrix4 place(double depth, Size card) => Matrix4.identity()
    ..translateByDouble(0, depth * (13 + card.height * .025), 0, 1)
    ..scaleByDouble(1 - depth * .05, 1 - depth * .05, 1, 1);

  /// How much darker a card gets further down.
  static double shade(double depth) => (depth * .13).clamp(0, .4);

  /// The size of a card in the hand, with room beside it to lean.
  static Size cardIn(Size area) {
    final width = math.min(area.width - 44, 350.0);
    final height = math.min(area.height - edges, width * 1.24);
    return Size(math.max(width, 120), math.max(height, 90));
  }

  /// Marks the stack of one deck, so it can move from page to page.
  static Object tag(String deckId) => ('deck', deckId);
}

/// A stack of cards, lying still. It fills the box it is given.
class CardPile extends StatelessWidget {
  const CardPile(this.cards, this.subjectId, {super.key});

  /// Top card first.
  final List<FlashCard> cards;
  final String subjectId;

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, box) {
      final card = Size(box.maxWidth, box.maxHeight - Pile.edges);
      return Stack(
        clipBehavior: Clip.none,
        alignment: Alignment.topCenter,
        children: [
          for (var i = math.min(cards.length, Pile.visible) - 1; i >= 0; i--)
            Transform(
              alignment: Alignment.center,
              transform: Pile.place(i.toDouble(), card),
              child: SizedBox.fromSize(
                size: card,
                child: CardFace(
                  cards[i],
                  subjectId,
                  shade: Pile.shade(i.toDouble()),
                ),
              ),
            ),
        ],
      );
    },
  );
}

/// Carries a stack of cards from one page to the next.
class PileHero extends StatelessWidget {
  const PileHero({
    super.key,
    required this.deckId,
    required this.cards,
    required this.subjectId,
    required this.child,
  });

  final String deckId;
  final List<FlashCard> cards;
  final String subjectId;
  final Widget child;

  @override
  Widget build(BuildContext context) => HeroMode(
    enabled: !context.calm && cards.isNotEmpty,
    child: Hero(
      tag: Pile.tag(deckId),
      flightShuttleBuilder: (_, _, _, _, _) => Material(
        type: MaterialType.transparency,
        child: CardPile(cards, subjectId),
      ),
      child: child,
    ),
  );
}
