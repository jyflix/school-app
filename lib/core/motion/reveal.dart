import 'package:material_ui/material_ui.dart';

import 'motion.dart';

/// Fades and lifts its child into place the first time it appears.
///
/// Give neighbours a rising [order] and they follow each other in.
class Reveal extends StatefulWidget {
  const Reveal({
    super.key,
    this.order = 0,
    this.from = const Offset(0, 16),
    this.scale = 1,
    this.duration = Motion.slow,
    required this.child,
  });

  final int order;

  /// Where the child starts, relative to where it lands.
  final Offset from;
  final double scale;
  final Duration duration;
  final Widget child;

  /// Anything past this many neighbours arrives together, so long lists do not
  /// keep people waiting.
  static const maxOrder = 9;

  @override
  State<Reveal> createState() => _RevealState();
}

class _RevealState extends State<Reveal> with SingleTickerProviderStateMixin {
  late final AnimationController _controller;
  late final Animation<double> _t;

  @override
  void initState() {
    super.initState();
    final wait = Motion.stagger * widget.order.clamp(0, Reveal.maxOrder);
    final total = wait + widget.duration;
    _controller = AnimationController(vsync: this, duration: total);
    _t = CurvedAnimation(
      parent: _controller,
      curve: Interval(
        wait.inMicroseconds / total.inMicroseconds,
        1,
        curve: Motion.enter,
      ),
    );
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_controller.isDismissed) {
      context.calm ? _controller.value = 1 : _controller.forward();
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AnimatedBuilder(
    animation: _t,
    child: widget.child,
    builder: (context, child) {
      final t = _t.value;
      // The wrappers stay when it is over. Taking them away would rebuild the
      // child from scratch and restart whatever it was doing.
      return Opacity(
        opacity: t.clamp(0, 1),
        child: Transform.translate(
          offset: widget.from * (1 - t),
          child: Transform.scale(
            scale: widget.scale + (1 - widget.scale) * t,
            child: child,
          ),
        ),
      );
    },
  );
}

/// Swaps its child with a short vertical roll whenever [value] changes, like a
/// departures board. The old child is gone by the time the new one can be read,
/// so words are never printed over each other.
class Swap extends StatelessWidget {
  const Swap({
    super.key,
    required this.value,
    required this.child,
    this.alignment = AlignmentDirectional.centerStart,
    this.up = true,
    this.duration = Motion.base,
  });

  final Object? value;
  final Widget child;
  final AlignmentGeometry alignment;

  /// Whether new content rises from below.
  final bool up;
  final Duration duration;

  @override
  Widget build(BuildContext context) => AnimatedSwitcher(
    duration: context.motion(duration),
    layoutBuilder: (current, previous) =>
        Stack(alignment: alignment, children: [...previous, ?current]),
    transitionBuilder: (child, animation) {
      final entering = child.key == ValueKey(value);
      final dy = (entering == up) ? .55 : -.55;
      return ClipRect(
        clipper: const _LooseSides(),
        child: SlideTransition(
          position: animation.drive(
            Tween(
              begin: Offset(0, dy),
              end: Offset.zero,
            ).chain(CurveTween(curve: entering ? Motion.enter : Curves.easeIn)),
          ),
          child: FadeTransition(
            // The one that leaves runs from 1 back to 0.
            opacity: animation.drive(
              CurveTween(
                curve: entering
                    ? const Interval(.2, .7)
                    : const Interval(.65, 1),
              ),
            ),
            child: child,
          ),
        ),
      );
    },
    child: KeyedSubtree(key: ValueKey(value), child: child),
  );
}

/// Trades one list for another whenever [value] changes: a different filter, and
/// so different rows. The old rows fade out as one piece, and the new ones fade
/// in from a little lower.
class FreshSliver extends StatefulWidget {
  const FreshSliver({super.key, required this.value, required this.sliver});

  final Object? value;
  final Widget sliver;

  @override
  State<FreshSliver> createState() => _FreshSliverState();
}

class _FreshSliverState extends State<FreshSliver>
    with SingleTickerProviderStateMixin {
  /// How much of the time the old rows get.
  static const _turn = .3;

  late final _t = AnimationController(
    vsync: this,
    duration: Motion.base,
    value: 1,
  );

  /// The old rows, for as long as they are on their way out.
  Widget? _old;

  @override
  void initState() {
    super.initState();
    _t.addListener(() {
      if (_old != null && _t.value >= _turn) setState(() => _old = null);
    });
  }

  @override
  void didUpdateWidget(FreshSliver old) {
    super.didUpdateWidget(old);
    if (old.value == widget.value || context.calm) return;
    // Changed again before the first rows were gone: they just go on.
    if (_old != null) return;
    _old = old.sliver;
    _t.forward(from: _turn * (1 - (_t.value - _turn) / (1 - _turn)));
  }

  @override
  void dispose() {
    _t.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final old = _old;
    return SliverFadeTransition(
      opacity: _t.drive(
        old == null
            ? CurveTween(curve: const Interval(_turn, 1))
            : Tween<double>(
                begin: 1,
                end: 0,
              ).chain(CurveTween(curve: const Interval(0, _turn))),
      ),
      sliver: SliverIgnorePointer(
        ignoring: old != null,
        sliver: AnimatedBuilder(
          animation: _t,
          builder: (context, sliver) => SliverPadding(
            padding: EdgeInsets.only(
              top: old == null ? 8 * (1 - Motion.enter.transform(_t.value)) : 0,
            ),
            sliver: sliver,
          ),
          child: old ?? widget.sliver,
        ),
      ),
    );
  }
}

/// Clips top and bottom only, so glyphs may overhang the sides.
class _LooseSides extends CustomClipper<Rect> {
  const _LooseSides();

  @override
  Rect getClip(Size size) =>
      Rect.fromLTRB(-40, -4, size.width + 40, size.height + 4);

  @override
  bool shouldReclip(_LooseSides oldClipper) => false;
}

/// The plain fade of an [AnimatedSwitcher] whose children have keys, for two
/// that look much the same. The one it has by itself takes the key of the child
/// along, so going there and back before the first fade is over would leave it
/// with two of the same.
Widget crossFade(Widget child, Animation<double> animation) =>
    FadeTransition(opacity: animation, child: child);

/// A [crossFade] for two that say different things. One has all but gone before
/// the other can be read, so words are never printed over each other.
Widget fadeThrough(Widget child, Animation<double> animation) =>
    crossFade(child, animation.drive(CurveTween(curve: const Interval(.4, 1))));

/// Opens and closes a section with a height and fade change.
class Unfold extends StatefulWidget {
  const Unfold({
    super.key,
    required this.open,
    this.onOpened,
    required this.child,
  });

  final bool open;

  /// Called once it has opened all the way. Not when it starts out open.
  final VoidCallback? onOpened;

  /// May be empty while this is shut. What it last showed stays until it has
  /// folded away.
  final Widget child;

  @override
  State<Unfold> createState() => _UnfoldState();
}

class _UnfoldState extends State<Unfold> {
  Widget? _leaving;

  @override
  void didUpdateWidget(Unfold old) {
    super.didUpdateWidget(old);
    if (widget.open) {
      _leaving = null;
    } else if (old.open && !context.calm) {
      _leaving = old.child;
    }
  }

  @override
  Widget build(BuildContext context) {
    final duration = context.motion(Motion.slow);
    final open = widget.open;
    return ClipRect(
      child: AnimatedAlign(
        duration: duration,
        curve: Motion.enter,
        alignment: AlignmentDirectional.topStart,
        heightFactor: open ? 1 : 0,
        onEnd: () {
          if (_leaving != null) setState(() => _leaving = null);
          if (widget.open) widget.onOpened?.call();
        },
        child: AnimatedOpacity(
          duration: duration,
          opacity: open ? 1 : 0,
          child: ExcludeSemantics(
            excluding: !open,
            child: ExcludeFocus(
              excluding: !open,
              child: IgnorePointer(
                ignoring: !open,
                child: _leaving ?? widget.child,
              ),
            ),
          ),
        ),
      ),
    );
  }
}
