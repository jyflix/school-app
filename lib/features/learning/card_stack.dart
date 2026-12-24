import 'dart:math' as math;

import 'package:flutter/gestures.dart';
import 'package:flutter/physics.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/core.dart';
import '../../data/data.dart';
import 'card_face.dart';
import 'card_flight.dart';
import 'card_pile.dart';
import 'held_card.dart';

/// A stack of flashcards to work through by hand.
///
/// Tap the top card to turn it over. Drag it and it follows the finger, leaning
/// away from where it was grabbed; let go past the edge of the stack and it
/// flies off to the right for "I know it" or to the left for "Again". Let go
/// early and it springs back.
class CardStack extends StatefulWidget {
  const CardStack({
    super.key,
    required this.deckId,
    required this.cards,
    required this.subjectId,
    required this.turned,
    required this.onTurn,
    required this.onSort,
  });

  final String deckId;

  /// What is left, top card first. The same card may come round twice, so each
  /// carries a [tag] of its own.
  final List<({Object tag, FlashCard card})> cards;
  final String subjectId;

  /// Whether the top card shows its back.
  final bool turned;
  final VoidCallback onTurn;

  /// Called the moment the top card is let go for good.
  final void Function({required bool known}) onSort;

  @override
  State<CardStack> createState() => CardStackState();
}

/// Lets buttons do what a finger does.
class CardStackState extends State<CardStack> with TickerProviderStateMixin {
  /// Brings a card home, a little past and back, like something on elastic.
  late final AnimationController _home =
      AnimationController.unbounded(vsync: this)..addListener(() {
        _drag.value = Offset.lerp(_letGoAt, Offset.zero, _home.value)!;
      });

  /// Lifts the rest of the stack one place up.
  late final _rise = AnimationController(
    vsync: this,
    duration: Motion.slow,
    value: 1,
  );
  late final _riffle = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 900),
  );

  final _drag = ValueNotifier(Offset.zero);
  final _flights = <CardFlight>[];
  Offset _letGoAt = Offset.zero;
  Size _area = Size.zero;

  /// How far the stack had already risen when the top card left.
  double _risen = 0;

  /// 1 when held by the top half, -1 by the bottom half. A card leans the way a
  /// real one does when pushed from there.
  double _lean = 1;
  bool _past = false;

  /// The cards that lay on top before a shuffle, one for each hand. They part,
  /// and come back under the new top card.
  List<({Object tag, FlashCard card})> _parted = const [];
  bool _partedTurned = false;

  /// Halfway through, when the hands are clear of the stack.
  bool _partedUnder = false;

  /// The last card let go. When it was the last of all, the stack is kept on
  /// screen for a moment while the page moves on, and must not show it twice.
  Object? _gone;

  /// For a card let go too early.
  static const _elastic = SpringDescription(
    mass: 1,
    stiffness: 360,
    damping: 25,
  );

  /// For a card called back, which must not swing past to the other side.
  static const _firm = SpringDescription(mass: 1, stiffness: 190, damping: 28);

  /// How far sideways a card has to be dragged to count.
  double get _enough => math.min(110, _area.width * .27);

  @override
  void initState() {
    super.initState();
    _riffle.addListener(() {
      final under = _riffle.value >= .5;
      if (under != _partedUnder) setState(() => _partedUnder = under);
    });
  }

  @override
  void dispose() {
    _home.dispose();
    _rise.dispose();
    _riffle.dispose();
    _drag.dispose();
    for (final f in _flights) {
      f.controller.dispose();
    }
    super.dispose();
  }

  /// Sends the top card off as though it had been flicked.
  void flick({required bool known}) {
    if (widget.cards.isEmpty) return;
    _home.stop();
    _lean = 1;
    _send(known: known, speed: Offset.zero, pushed: true);
  }

  /// Takes back a card that was sorted. It returns from the side it left by, or
  /// from wherever it is when it has not landed yet.
  void bringBack(Object tag, {required bool known}) {
    final flying = _flights.where((f) => f.tag == tag).firstOrNull;
    final from =
        flying?.offset ?? Offset((known ? 1 : -1) * _area.width * 1.1, 24);
    flying?.controller.stop();
    if (flying != null) _land(flying);
    Haptic.tick(context);
    _gone = null;
    _lean = 1;
    _rise.value = 1;
    _drag.value = from;
    _goHome(_firm);
  }

  /// Changes the order while two hands of cards part to show the new top card,
  /// then slide back in under it. No card changes its word in sight. [swap]
  /// makes the new order and returns the card on top of it.
  void riffle(FlashCard Function() swap) {
    if (_riffle.isAnimating) return;
    Haptic.tick(context);
    if (context.calm) {
      swap();
      return;
    }
    final old = widget.cards;
    _home.stop();
    _drag.value = Offset.zero;
    _partedTurned = widget.turned;
    _partedUnder = false;
    final top = swap();
    _parted = [old.first, ...old.skip(1).where((c) => c.card != top).take(1)];
    _riffle.forward(from: 0).whenComplete(() {
      if (mounted) setState(() => _parted = const []);
    });
  }

  void _start(DragStartDetails d) {
    _home.stop();
    _past = _drag.value.dx.abs() > _enough;
    _lean = d.localPosition.dy > _area.height / 2 ? -1 : 1;
  }

  void _move(DragUpdateDetails d) {
    _drag.value += Offset(d.delta.dx, d.delta.dy * .6);
    final past = _drag.value.dx.abs() > _enough;
    if (past != _past) {
      _past = past;
      Haptic.tick(context);
    }
  }

  void _end(DragEndDetails d) {
    final speed = d.velocity.pixelsPerSecond;
    final at = _drag.value.dx;
    // A quick flick counts even when it is short, as long as it keeps going
    // the way the card is heading.
    final flicked = speed.dx.abs() > 700 && speed.dx.sign == at.sign;
    if (flicked || at.abs() > _enough) {
      _send(known: at > 0, speed: speed);
    } else {
      _springBack(speed);
    }
  }

  void _springBack(Offset speed) {
    final at = _drag.value;
    // The part of the finger's speed that points home.
    final towards = at == Offset.zero
        ? 0.0
        : -(speed.dx * at.dx + speed.dy * at.dy) / at.distanceSquared;
    _goHome(_elastic, towards.clamp(-12.0, 12.0));
  }

  /// Runs the top card back to the middle of the stack.
  void _goHome(SpringDescription spring, [double speed = 0]) {
    _letGoAt = _drag.value;
    if (context.calm || _letGoAt == Offset.zero) {
      _drag.value = Offset.zero;
      return;
    }
    _home
      ..value = 0
      ..animateWith(SpringSimulation(spring, 0, 1, speed));
  }

  void _send({
    required bool known,
    required Offset speed,
    bool pushed = false,
  }) {
    final top = widget.cards.first;
    if (top.tag == _gone) return;
    setState(() => _gone = top.tag);
    known ? Haptic.success(context) : Haptic.tap(context);
    if (!context.calm) {
      final from = _drag.value;
      final to = Offset(
        (known ? 1 : -1) * _area.width * 1.25,
        from.dy + (pushed ? 20 : (speed.dy * .16).clamp(-160, 160)),
      );
      final pace = speed.dx.abs().clamp(1500, 4200);
      final flight = CardFlight(
        tag: top.tag,
        card: top.card,
        turned: widget.turned,
        from: from,
        to: to,
        lean: _lean,
        curve: pushed ? const Cubic(.5, .05, .8, .5) : Curves.easeOut,
        controller: AnimationController(
          vsync: this,
          duration: pushed
              ? const Duration(milliseconds: 460)
              : Duration(
                  milliseconds: ((to - from).distance / pace * 1300).round(),
                ),
        ),
      );
      flight.controller
        ..addStatusListener((s) {
          if (s.isCompleted) _land(flight);
        })
        ..forward();
      _flights.add(flight);
      _risen = _lift(from.dx);
      _rise.forward(from: 0);
    }
    _drag.value = Offset.zero;
    _past = false;
    widget.onSort(known: known);
  }

  void _land(CardFlight flight) {
    setState(() => _flights.remove(flight));
    // The card is still on screen until this frame is drawn.
    WidgetsBinding.instance.addPostFrameCallback(
      (_) => flight.controller.dispose(),
    );
  }

  /// How far off its resting place the stack still is, 1 to 0.
  double get _settling =>
      (1 - Motion.enter.transform(_rise.value)) * (1 - _risen);

  /// How far the stack rises while the top card is dragged [dx] away.
  double _lift(double dx) =>
      Curves.easeOut.transform((dx.abs() / (_enough * 1.5)).clamp(0, 1));

  @override
  Widget build(BuildContext context) => MediaQuery(
    // A card should come along almost at once when it is dragged.
    data: MediaQuery.of(context)
        .copyWith(gestureSettings: const DeviceGestureSettings(touchSlop: 5)),
    child: LayoutBuilder(builder: (context, box) => _stack(box.biggest)),
  );

  Widget _stack(Size area) {
    _area = area;
    final size = Pile.cardIn(area);
    return Center(
      child: PileHero(
        deckId: widget.deckId,
        cards: [for (final c in widget.cards.take(Pile.visible)) c.card],
        subjectId: widget.subjectId,
        child: SizedBox(
          width: size.width,
          height: size.height + Pile.edges,
          child: Stack(
            clipBehavior: Clip.none,
            alignment: Alignment.topCenter,
            children: [
              if (_partedUnder) ..._hands(size),
              for (
                var i = math.min(widget.cards.length, Pile.visible) - 1;
                i >= 1;
                i--
              )
                _under(i, size),
              if (widget.cards.firstOrNull case final top?
                  when top.tag != _gone)
                _top(size),
              if (!_partedUnder) ..._hands(size),
              for (final f in _flights)
                FlyingCard(
                  f,
                  key: ValueKey((f.tag, 'gone')),
                  subjectId: widget.subjectId,
                  enough: _enough,
                  size: size,
                ),
            ],
          ),
        ),
      ),
    );
  }

  /// The two hands of a shuffle, the old top card in the right one.
  Iterable<Widget> _hands(Size size) => [
    for (final (i, entry) in _parted.indexed.toList().reversed)
      IgnorePointer(
        key: ValueKey((i, 'hand')),
        child: ExcludeSemantics(
          child: AnimatedBuilder(
            animation: _riffle,
            child: CardFace(
              entry.card,
              widget.subjectId,
              back: i == 0 && _partedTurned,
            ),
            builder: (context, child) {
              final t = _riffle.value;
              final way = i == 0 ? 1.0 : -1.0;
              final out = (1 - math.cos(t * math.pi * 2)) / 2;
              return Transform(
                alignment: Alignment.center,
                transform: Matrix4.identity()
                  ..translateByDouble(
                    way * out * size.width * 1.12,
                    -out * 10,
                    0,
                    1,
                  )
                  ..rotateZ(way * out * .07)
                  ..multiply(Pile.place(i + t, size)),
                child: SizedBox.fromSize(size: size, child: child),
              );
            },
          ),
        ),
      ),
  ];

  Widget _under(int i, Size size) {
    final entry = widget.cards[i];
    return AnimatedBuilder(
      key: ValueKey((entry.tag, 'under')),
      animation: Listenable.merge([_drag, _rise]),
      builder: (context, _) {
        final depth = i + _settling - _lift(_drag.value.dx);
        return Transform(
          alignment: Alignment.center,
          transform: Pile.place(depth, size),
          child: SizedBox.fromSize(
            size: size,
            child: Opacity(
              // The one that just came into view fades in at the back.
              opacity: (Pile.visible - depth).clamp(0, 1),
              child: CardFace(
                entry.card,
                widget.subjectId,
                shade: Pile.shade(depth),
              ),
            ),
          ),
        );
      },
    );
  }

  Widget _top(Size size) {
    final entry = widget.cards.first;
    return AnimatedBuilder(
      key: ValueKey((entry.tag, 'top')),
      animation: Listenable.merge([_drag, _rise]),
      child: Flip(
        key: ValueKey(entry.tag),
        flipped: widget.turned,
        front: CardFace(entry.card, widget.subjectId),
        back: CardFace(entry.card, widget.subjectId, back: true),
      ),
      builder: (context, child) {
        final depth = _settling;
        return Transform(
          alignment: Alignment.center,
          transform: Pile.place(depth, size),
          child: HeldCard(
            offset: _drag.value,
            lean: _lean,
            enough: _enough,
            size: size,
            child: Semantics(
              button: true,
              label: widget.turned ? entry.card.back : entry.card.front,
              onTapHint: 'turn over',
              excludeSemantics: true,
              onTap: widget.onTurn,
              child: GestureDetector(
                onTap: () {
                  Haptic.tap(context);
                  widget.onTurn();
                },
                onPanStart: _start,
                onPanUpdate: _move,
                onPanEnd: _end,
                onPanCancel: () => _springBack(Offset.zero),
                child: child,
              ),
            ),
          ),
        );
      },
    );
  }
}
