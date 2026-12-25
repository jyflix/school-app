import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../core/core.dart';
import '../../data/data.dart';
import 'badge.dart';
import 'badge_hero.dart';
import 'shelf_wood.dart';

/// Between one badge and the next.
const _gap = 16.0;

/// Everyone visiting right now, as their badges hanging from a rail. The newest
/// hangs first.
class BadgeRail extends StatefulWidget {
  const BadgeRail(
    this.visitors, {
    super.key,
    required this.place,
    required this.onTap,
    this.badge = 150,
    this.margin = Layout.margin,
    this.below,
  });

  final List<Visitor> visitors;

  /// Names this rail, so new badges fly to the right one.
  final String place;
  final ValueChanged<Visitor> onTap;

  /// How wide each badge is.
  final double badge;
  final double margin;

  /// What to say and offer under a badge.
  final Widget Function(BuildContext context, Visitor visitor)? below;

  @override
  State<BadgeRail> createState() => _BadgeRailState();
}

class _BadgeRailState extends State<BadgeRail> {
  /// Everyone inside, and the badges still dropping off the rail.
  late List<Visitor> _hung = widget.visitors;

  /// Signed in while another page covers this one. Their badge is on its way.
  String? _expected;

  /// Signed out by mistake. Their badge goes back up the way it fell.
  final _back = <String>{};

  /// Counts landings, so each one swings its badge.
  final _landings = <String, int>{};

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final showing = ModalRoute.isCurrentOf(context) ?? true;
    if (_expected case final id? when showing) {
      _expected = null;
      _landings.update(id, (n) => n + 1, ifAbsent: () => 1);
    }
  }

  @override
  void didUpdateWidget(BadgeRail old) {
    super.didUpdateWidget(old);
    final inside = {for (final v in widget.visitors) v.id};
    final before = _hung;
    final hung = [...widget.visitors];
    for (final (i, v) in before.indexed) {
      if (!inside.contains(v.id) && !context.calm) {
        hung.insert(math.min(i, hung.length), v);
      }
    }
    _hung = hung;
    final known = {for (final v in before) v.id};
    for (final v in widget.visitors) {
      if (known.contains(v.id)) continue;
      final covered = !(ModalRoute.of(context)?.isCurrent ?? true);
      if (covered) {
        _expected = v.id;
      } else if (!context.calm) {
        _back.add(v.id);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final inside = {for (final v in widget.visitors) v.id};
    // An empty rail takes less room. Badges swing and fall past its edges.
    return Resize(
      clip: Clip.none,
      child: Stack(
        children: [
          const Positioned(left: 0, right: 0, top: 0, child: Board(height: 22)),
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            clipBehavior: Clip.none,
            padding: EdgeInsets.fromLTRB(
              widget.margin,
              5,
              math.max(0, widget.margin - _gap),
              0,
            ),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: _hung.isEmpty
                  ? [
                      for (var i = 0; i < 3; i++)
                        SizedBox(
                          width: widget.badge + _gap,
                          height: widget.badge * .3,
                          child: Padding(
                            padding: const EdgeInsets.only(right: _gap),
                            child: OverflowBox(
                              alignment: Alignment.topCenter,
                              maxHeight: double.infinity,
                              child: SizedBox(
                                height: widget.badge * VisitorBadge.ratio,
                                child: const BadgeClip(closed: 1),
                              ),
                            ),
                          ),
                        ),
                    ]
                  : [
                      for (final v in _hung)
                        _Hung(
                          v,
                          key: ValueKey(v.id),
                          place: widget.place,
                          width: widget.badge,
                          leaving: !inside.contains(v.id),
                          back: _back.contains(v.id),
                          landing: _landings[v.id] ?? 0,
                          onTap: () => widget.onTap(v),
                          onGone: () => setState(
                            () => _hung = [
                              for (final h in _hung)
                                if (h.id != v.id) h,
                            ],
                          ),
                          below: widget.below,
                        ),
                    ],
            ),
          ),
        ],
      ),
    );
  }
}

class _Hung extends StatefulWidget {
  const _Hung(
    this.visitor, {
    super.key,
    required this.place,
    required this.width,
    required this.leaving,
    required this.back,
    required this.landing,
    required this.onTap,
    required this.onGone,
    required this.below,
  });

  final Visitor visitor;
  final String place;
  final double width;
  final bool leaving;

  /// Starts at the foot of its fall, and rises.
  final bool back;
  final int landing;
  final VoidCallback onTap;
  final VoidCallback onGone;
  final Widget Function(BuildContext context, Visitor visitor)? below;

  @override
  State<_Hung> createState() => _HungState();
}

class _HungState extends State<_Hung> with TickerProviderStateMixin {
  static const _settle = Duration(milliseconds: 1500);

  late final _leave =
      AnimationController(
        vsync: this,
        duration: const Duration(milliseconds: 760),
        value: widget.back ? 1 : 0,
      )..addStatusListener((s) {
        if (s.isCompleted) widget.onGone();
        // Hung up again, so it swings a little.
        if (s.isDismissed) _swing.forward(from: _lands);
      });

  /// Waits for the badge to arrive, then lets it swing.
  late final _swing = AnimationController(
    vsync: this,
    duration: BadgeHero.flight + _settle,
    value: 1,
  );

  static final _lands =
      BadgeHero.flight.inMilliseconds /
      (BadgeHero.flight + _settle).inMilliseconds;

  @override
  void initState() {
    super.initState();
    if (widget.back) _leave.reverse();
  }

  @override
  void didUpdateWidget(_Hung old) {
    super.didUpdateWidget(old);
    if (widget.leaving != old.leaving) {
      widget.leaving ? _leave.forward() : _leave.reverse();
    }
    if (widget.landing != old.landing && !context.calm) _swing.forward(from: 0);
  }

  @override
  void dispose() {
    _leave.dispose();
    _swing.dispose();
    super.dispose();
  }

  double _angle() {
    final t = ((_swing.value - _lands) / (1 - _lands)).clamp(0.0, 1.0);
    if (t == 0) return 0;
    return math.sin(t * math.pi * 5) * math.exp(-t * 4) * (1 - t) * .16;
  }

  @override
  Widget build(BuildContext context) {
    final v = widget.visitor;
    final host = context.read<DirectoryStore>().nameOf(v.hostId);
    return AnimatedBuilder(
      animation: Listenable.merge([_leave, _swing]),
      builder: (context, _) {
        final t = _leave.value;
        final shut = Motion.move.transform(((t - .5) / .5).clamp(0.0, 1.0));
        return Align(
          alignment: Alignment.topLeft,
          widthFactor: 1 - shut,
          heightFactor: 1,
          child: IgnorePointer(
            ignoring: t > 0,
            child: SizedBox(
              width: widget.width + _gap,
              child: Padding(
                padding: const EdgeInsets.only(right: _gap),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Opacity(
                      opacity: 1 - shut,
                      child: Transform.rotate(
                        angle: _angle(),
                        alignment: const Alignment(0, -.95),
                        child: Pressable(
                          onTap: widget.onTap,
                          label: '${v.name}, badge ${v.badge}, seeing $host',
                          excludeChildSemantics: true,
                          child: BadgeHero(
                            place: widget.place,
                            visitor: v,
                            brief: widget.width < VisitorBadge.legible,
                            child: VisitorBadge(
                              v,
                              width: widget.width,
                              clip: 1 - (t / .2).clamp(0.0, 1.0),
                              fall: Curves.easeInQuad.transform(
                                ((t - .12) / .5).clamp(0.0, 1.0),
                              ),
                            ),
                          ),
                        ),
                      ),
                    ),
                    if (widget.below case final below?)
                      Opacity(
                        opacity: 1 - (t / .3).clamp(0.0, 1.0),
                        child: below(context, v),
                      ),
                  ],
                ),
              ),
            ),
          ),
        );
      },
    );
  }
}
