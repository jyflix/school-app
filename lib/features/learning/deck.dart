import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../app/nav.dart';
import '../../core/core.dart';
import '../../data/data.dart';
import 'card_stack.dart';
import 'deck_finish.dart';

/// Practising one deck: a stack in the middle of the screen, sorted by hand
/// into "I know it" and "Again".
class DeckPage extends StatefulWidget {
  const DeckPage(this.deckId, {super.key});

  final String deckId;

  @override
  State<DeckPage> createState() => _DeckPageState();
}

class _DeckPageState extends State<DeckPage> {
  /// A new one for every deal, because the last stack may still be fading out.
  var _stack = GlobalKey<CardStackState>();

  /// Cards still to go through, top first. A card marked "Again" goes back in
  /// once, at the end, as its second [pass].
  List<({int card, int pass})> _queue = [];

  /// Counts rounds, so cards that come back in a new one start face up.
  int _round = 0;
  bool _turned = false;
  int _burst = 0;

  LearningStore get _learning => context.read<LearningStore>();
  Student get _me => context.read<SessionStore>().focusStudent;
  FlashDeck? get _deck =>
      _learning.decks.where((d) => d.id == widget.deckId).firstOrNull;

  @override
  void initState() {
    super.initState();
    _deal(onlyNew: true);
  }

  /// Starts a round with the cards still to learn, or with all of them.
  void _deal({required bool onlyNew}) {
    final deck = _deck;
    if (deck == null) return;
    final known = _learning.knownCards(deck.id, _me.id);
    _queue = [
      for (var i = 0; i < deck.cards.length; i++)
        if (!onlyNew || !known.contains(i)) (card: i, pass: 1),
    ];
    _round++;
    _turned = false;
    _stack = GlobalKey();
  }

  void _sort({required bool known}) {
    final deck = _deck!;
    final top = _queue.first;
    setState(() {
      _turned = false;
      _queue = [
        ..._queue.skip(1),
        if (!known && top.pass == 1) (card: top.card, pass: 2),
      ];
    });
    _learning.setKnown(deck.id, _me.id, top.card, known: known);
    if (_queue.isEmpty &&
        _learning.knownCards(deck.id, _me.id).length == deck.cards.length) {
      setState(() => _burst++);
    }
  }

  void _shuffle() => _stack.currentState?.riffle(() {
    setState(() {
      _turned = false;
      _queue = [..._queue]..shuffle();
      _round++;
    });
  });

  Future<void> _startOver() async {
    final deck = _deck!;
    final go = await confirm(
      context,
      title: 'Start over?',
      message:
          'All ${deck.cards.length} cards go back to the ones you still '
          'have to learn.',
      action: 'Start over',
    );
    if (!go || !mounted) return;
    for (final card in _learning.knownCards(deck.id, _me.id).toList()) {
      _learning.setKnown(deck.id, _me.id, card, known: false);
    }
    setState(() => _deal(onlyNew: false));
  }

  @override
  Widget build(BuildContext context) {
    final deck = _deck;
    if (deck == null) {
      return PageFrame(
        title: Feature.flashcards.title,
        children: const [
          EmptyState(
            title: 'This deck is not here any more',
            message: 'Go back to see the decks you have.',
          ),
        ],
      );
    }
    final p = context.colors;
    final known = context
        .watch<LearningStore>()
        .knownCards(deck.id, context.watch<SessionStore>().focusStudent.id)
        .length;
    final total = deck.cards.length;
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: overlayFor(p.brightness),
      child: Scaffold(
        backgroundColor: p.canvas,
        body: SafeArea(
          child: Stack(
            children: [
              Column(
                children: [
                  _Bar(
                    deck: deck,
                    known: known,
                    onShuffle: _queue.length > 2 ? _shuffle : null,
                    onStartOver: known > 0 ? _startOver : null,
                  ),
                  Expanded(
                    child: AnimatedSwitcher(
                      duration: context.motion(Motion.slow),
                      child: _queue.isEmpty
                          ? DeckFinish(
                              known: known,
                              total: total,
                              onLeft: () =>
                                  setState(() => _deal(onlyNew: true)),
                              onAll: () =>
                                  setState(() => _deal(onlyNew: false)),
                            )
                          : _practice(context, deck),
                    ),
                  ),
                ],
              ),
              Positioned.fill(child: Confetti(burst: _burst)),
            ],
          ),
        ),
      ),
    );
  }

  Widget _practice(BuildContext context, FlashDeck deck) => Padding(
    key: ValueKey(_stack),
    padding: const EdgeInsets.symmetric(horizontal: Layout.margin),
    child: Column(
      children: [
        const SizedBox(height: 12),
        Expanded(
          child: Reveal(
            from: const Offset(0, 60),
            child: CardStack(
              key: _stack,
              deckId: deck.id,
              subjectId: deck.subjectId,
              turned: _turned,
              onTurn: () => setState(() => _turned = !_turned),
              onSort: _sort,
              cards: [
                for (final c in _queue)
                  (tag: (_round, c.card, c.pass), card: deck.cards[c.card]),
              ],
            ),
          ),
        ),
        SizedBox(
          height: MediaQuery.textScalerOf(context).scale(40),
          child: Center(
            child: Swap(
              value: _turned,
              alignment: Alignment.center,
              child: Text(
                _turned
                    ? 'Flick right if you know it, left to see it again'
                    : 'Tap the card to turn it over',
                textAlign: TextAlign.center,
                maxLines: 2,
                style: context.type.small.copyWith(height: 1.25),
              ),
            ),
          ),
        ),
        const SizedBox(height: 10),
        _Sort(
          onAgain: () => _stack.currentState?.flick(known: false),
          onKnown: () => _stack.currentState?.flick(known: true),
        ),
        const SizedBox(height: 14),
      ],
    ),
  );
}

/// The two buttons that do what flicking does.
class _Sort extends StatelessWidget {
  const _Sort({required this.onAgain, required this.onKnown});

  final VoidCallback onAgain;
  final VoidCallback onKnown;

  @override
  Widget build(BuildContext context) {
    // Large words need the room more than the icons do.
    final icons = MediaQuery.textScalerOf(context).scale(10) < 13;
    return ConstrainedBox(
      constraints: const BoxConstraints(maxWidth: 420),
      child: Row(
        spacing: 10,
        children: [
          Expanded(
            flex: icons ? 1 : 4,
            child: AppButton(
              'Again',
              icon: icons ? Symbols.replay_rounded : null,
              kind: ButtonKind.soft,
              wide: true,
              onPressed: onAgain,
            ),
          ),
          Expanded(
            flex: icons ? 1 : 5,
            child: AppButton(
              'I know it',
              icon: icons ? Symbols.check_rounded : null,
              wide: true,
              onPressed: onKnown,
            ),
          ),
        ],
      ),
    );
  }
}

/// The deck's name, how much of it is known, and what else can be done.
class _Bar extends StatelessWidget {
  const _Bar({
    required this.deck,
    required this.known,
    required this.onShuffle,
    required this.onStartOver,
  });

  final FlashDeck deck;
  final int known;
  final VoidCallback? onShuffle;
  final VoidCallback? onStartOver;

  @override
  Widget build(BuildContext context) {
    final type = context.type;
    final total = deck.cards.length;
    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(6, 5, 8, 5),
          child: Row(
            children: [
              RoundButton(
                icon: Symbols.arrow_back_rounded,
                label: 'Back',
                onTap: () => Navigator.maybePop(context),
              ),
              const SizedBox(width: 6),
              Expanded(
                child: Text(
                  deck.title,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: type.heading.copyWith(fontSize: 19),
                ),
              ),
              RoundButton(
                icon: Symbols.shuffle_rounded,
                label: 'Shuffle',
                onTap: onShuffle,
              ),
              RoundButton(
                icon: Symbols.restart_alt_rounded,
                label: 'Start over',
                onTap: onStartOver,
              ),
            ],
          ),
        ),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: Layout.margin),
          child: Row(
            children: [
              Expanded(
                child: ProgressLine(known / total, label: 'Cards known'),
              ),
              const SizedBox(width: 14),
              Odometer('$known', style: type.number.copyWith(fontSize: 17)),
              Text(' of $total known', style: type.small),
            ],
          ),
        ),
      ],
    );
  }
}
