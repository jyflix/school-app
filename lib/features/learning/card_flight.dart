import 'package:material_ui/material_ui.dart';

import '../../data/data.dart';
import 'card_face.dart';
import 'held_card.dart';

/// A card that has been let go and is on its way off the screen.
class CardFlight {
  const CardFlight({
    required this.tag,
    required this.card,
    required this.turned,
    required this.from,
    required this.to,
    required this.lean,
    required this.curve,
    required this.controller,
  });

  final Object tag;
  final FlashCard card;
  final bool turned;
  final Offset from;
  final Offset to;
  final double lean;
  final Curve curve;

  /// Whoever starts the flight disposes this.
  final AnimationController controller;

  /// Where it is now.
  Offset get offset =>
      Offset.lerp(from, to, curve.transform(controller.value))!;
}

/// Draws a [CardFlight] where it is.
class FlyingCard extends StatelessWidget {
  const FlyingCard(
    this.flight, {
    super.key,
    required this.subjectId,
    required this.enough,
    required this.size,
  });

  final CardFlight flight;
  final String subjectId;

  /// How far sideways a card has to go to count.
  final double enough;
  final Size size;

  @override
  Widget build(BuildContext context) => IgnorePointer(
    child: ExcludeSemantics(
      child: AnimatedBuilder(
        animation: flight.controller,
        child: CardFace(flight.card, subjectId, back: flight.turned),
        builder: (context, child) => HeldCard(
          offset: flight.offset,
          lean: flight.lean,
          enough: enough,
          size: size,
          child: child!,
        ),
      ),
    ),
  );
}
