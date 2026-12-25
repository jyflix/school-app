import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../app/nav.dart';
import '../../core/core.dart';
import '../../data/data.dart';
import 'card_stack.dart';
import 'deck_controls.dart';
import 'deck_finish.dart';

/// A card in a round. One marked "Again" comes back once, as its second [pass].
typedef _Turn = ({int card, int pass});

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

  /// Cards still to go through, top first.
  List<_Turn> _queue = [];

  /// How things were before each card was sorted, latest last, so that a slip
  /// of the finger can be taken back.
  final _before = <({List<_Turn> queue, bool turned, bool known})>[];

  /// Counts rounds, so cards that come back in a new one start face up.
  int _round = 0;
  bool _turned = false;
  int _burst = 0;

  LearningStore get _learning => context.read<LearningStore>();
  Object _tag(_Turn turn) => (_round, turn.card, turn.pass);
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
    _before.clear();
    _round++;
    _turned = false;
    _stack = GlobalKey();
  }

  void _sort({required bool known}) {
    final deck = _deck!;
    final top = _queue.first;
    final before = _learning.knownCards(deck.id, _me.id).contains(top.card);
    setState(() {
      _before.add((queue: _queue, turned: _turned, known: before));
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

  /// Puts the last card back on top, as though it had never been sorted.
  void _bringBack() {
    final deck = _deck!;
    final last = _before.removeLast();
    final top = last.queue.first;
    _stack.currentState?.bringBack(
      _tag(top),
      known: _learning.knownCards(deck.id, _me.id).contains(top.card),
    );
    setState(() {
      _queue = last.queue;
      _turned = last.turned;
    });
    _learning.setKnown(deck.id, _me.id, top.card, known: last.known);
  }

  void _shuffle() => _stack.currentState?.riffle(() {
    setState(() {
      _before.clear();
      _turned = false;
      final top = _queue.first.card;
      _queue = [..._queue]..shuffle();
      // A shuffle that leaves the same card on top looks like none at all.
      final other = _queue.indexWhere((t) => t.card != top);
      if (_queue.first.card == top && other > 0) {
        _queue.insert(0, _queue.removeAt(other));
      }
      _round++;
    });
    return _deck!.cards[_queue.first.card];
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
                      transitionBuilder: fadeThrough,
                      // Only the round being played flies back to its deck,
                      // not one that is still on its way out.
                      layoutBuilder: (now, before) => Stack(
                        alignment: Alignment.center,
                        children: [
                          for (final c in [...before, ?now])
                            HeroMode(key: c.key, enabled: c == now, child: c),
                        ],
                      ),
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
                  (tag: _tag(c), card: deck.cards[c.card]),
              ],
            ),
          ),
        ),
        UnderStack(
          turned: _turned,
          last: switch (_before.lastOrNull?.queue.first) {
            final turn? => (tag: _tag(turn), word: deck.cards[turn.card].front),
            null => null,
          },
          onBringBack: _bringBack,
        ),
        const SizedBox(height: 6),
        SortButtons(
          onAgain: () => _stack.currentState?.flick(known: false),
          onKnown: () => _stack.currentState?.flick(known: true),
        ),
        const SizedBox(height: 14),
      ],
    ),
  );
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
