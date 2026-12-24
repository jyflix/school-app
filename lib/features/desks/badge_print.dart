import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../core/core.dart';
import '../../data/data.dart';
import 'badge.dart';
import 'badge_hero.dart';

/// A visitor's badge coming out of the printer line by line, then a clip closing
/// on it.
class BadgePrinting extends StatefulWidget {
  const BadgePrinting(
    this.visitor, {
    super.key,
    required this.place,
    required this.onDone,
  });

  final Visitor visitor;

  /// The rail the badge goes to next.
  final String place;

  /// Called when the clip has closed, or from a button when motion is off.
  final VoidCallback onDone;

  @override
  State<BadgePrinting> createState() => _BadgePrintingState();
}

class _BadgePrintingState extends State<BadgePrinting>
    with SingleTickerProviderStateMixin {
  static const _lines = 8;
  static const _feeds = (.07, .5);
  static const _snaps = .745;

  late final _run =
      AnimationController(
          vsync: this,
          duration: const Duration(milliseconds: 2900),
        )
        ..addListener(_feel)
        ..addStatusListener((s) {
          if (s.isCompleted && !context.calm) widget.onDone();
        });
  bool _started = false;

  /// The last thing felt: a line fed, or the clip closing.
  int _felt = 0;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_started) return;
    _started = true;
    context.calm ? _run.value = 1 : _run.forward();
  }

  @override
  void dispose() {
    _run.dispose();
    super.dispose();
  }

  void _feel() {
    if (context.calm) return;
    final t = _run.value;
    final now = t >= _snaps
        ? _lines + 1
        : (_part(t, _feeds.$1, _feeds.$2) * _lines).floor();
    if (now == _felt) return;
    _felt = now;
    now > _lines ? Haptic.tap(context) : Haptic.tick(context);
  }

  static double _part(double t, double from, double to) =>
      ((t - from) / (to - from)).clamp(0.0, 1.0);

  /// Moves on one line at a time, with a short rest after each.
  static double _fed(double t) {
    final at = _part(t, _feeds.$1, _feeds.$2) * _lines;
    final line = at.floor();
    final step = Curves.easeOut.transform(((at - line) / .62).clamp(0.0, 1.0));
    return math.min(1, (line + step) / _lines);
  }

  @override
  Widget build(BuildContext context) {
    final host = context.read<DirectoryStore>().nameOf(widget.visitor.hostId);
    final type = context.type;
    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.all(20),
        child: Column(
          children: [
            Expanded(
              child: LayoutBuilder(
                builder: (context, box) {
                  final width = math.min(
                    244.0,
                    (box.maxHeight - _Printer.height - 24) / VisitorBadge.ratio,
                  );
                  return AnimatedBuilder(
                    animation: _run,
                    builder: (context, _) =>
                        Center(child: _scene(math.max(60, width), _run.value)),
                  );
                },
              ),
            ),
            FadeTransition(
              opacity: _run.drive(CurveTween(curve: const Interval(.46, .6))),
              child: Semantics(
                liveRegion: true,
                child: Column(
                  children: [
                    Text(
                      '${widget.visitor.name} has badge '
                      '${widget.visitor.badge}',
                      textAlign: TextAlign.center,
                      style: type.title,
                    ),
                    const SizedBox(height: 4),
                    Text(
                      '$host has a notification that they are here.',
                      textAlign: TextAlign.center,
                      style: type.body,
                    ),
                  ],
                ),
              ),
            ),
            SizedBox(height: context.calm ? 20 : 44),
            if (context.calm)
              AppButton('Done', wide: true, onPressed: widget.onDone),
          ],
        ),
      ),
    );
  }

  Widget _scene(double width, double t) {
    final height = width * VisitorBadge.ratio;
    // The paper hangs in the slot until it is cut, then drops free of it.
    final cut = Motion.pop.transform(_part(t, .5, .6));
    final top =
        _Printer.slot -
        height * VisitorBadge.paperTop +
        cut * 18 -
        height * (1 - VisitorBadge.paperTop) * (1 - _fed(t));
    final gone = Motion.exit.transform(_part(t, .52, .66));
    final arrive = Motion.enter.transform(_part(t, .57, .72));
    final close = Curves.easeIn.transform(_part(t, .71, _snaps));
    final sway = _part(t, _snaps, 1);
    return SizedBox(
      width: math.max(width, _Printer.width),
      height: _Printer.slot + height + 18,
      child: Stack(
        alignment: Alignment.topCenter,
        clipBehavior: Clip.none,
        children: [
          Positioned.fill(
            child: ClipRect(
              clipper: _BelowSlot(open: t > .5),
              child: Stack(
                alignment: Alignment.topCenter,
                clipBehavior: Clip.none,
                children: [
                  Positioned(
                    top: top,
                    width: width,
                    height: height,
                    child: Transform.rotate(
                      angle:
                          math.sin(sway * math.pi * 3) *
                          math.exp(-sway * 4) *
                          .05,
                      alignment: const Alignment(0, -.95),
                      child: BadgeHero(
                        place: widget.place,
                        visitor: widget.visitor,
                        child: Stack(
                          clipBehavior: Clip.none,
                          children: [
                            VisitorBadge(
                              widget.visitor,
                              width: width,
                              clip: null,
                            ),
                            if (arrive > 0)
                              Positioned.fill(
                                child: Transform.translate(
                                  offset: Offset(0, -260 * (1 - arrive)),
                                  child: BadgeClip(closed: close),
                                ),
                              ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
          if (gone < 1 && !context.calm)
            Transform.translate(
              offset: Offset(
                0,
                -340 * gone -
                    60 * (1 - Motion.enter.transform(_part(t, 0, .07))),
              ),
              child: _Printer(working: t < _feeds.$2),
            ),
        ],
      ),
    );
  }
}

/// Hides the paper that is still inside the printer.
class _BelowSlot extends CustomClipper<Rect> {
  const _BelowSlot({required this.open});

  final bool open;

  @override
  Rect getClip(Size size) => Rect.fromLTRB(
    -size.width,
    open ? -2000 : _Printer.slot,
    size.width * 2,
    size.height * 3,
  );

  @override
  bool shouldReclip(_BelowSlot old) => old.open != open;
}

class _Printer extends StatelessWidget {
  const _Printer({required this.working});

  final bool working;

  static const width = 296.0;
  static const height = 74.0;

  /// Where the paper comes out.
  static const slot = 60.0;

  @override
  Widget build(BuildContext context) {
    final p = context.colors;
    final body = p.isDark ? const Color(0xFF4B5468) : const Color(0xFF39435A);
    final shade = p.isDark ? const Color(0xFF2C3344) : const Color(0xFF232B3D);
    return SizedBox(
      width: width,
      height: height,
      child: DecoratedBox(
        decoration: BoxDecoration(
          color: body,
          borderRadius: const BorderRadius.vertical(
            top: Radius.circular(20),
            bottom: Radius.circular(10),
          ),
        ),
        child: Stack(
          children: [
            Positioned(
              left: 18,
              right: 18,
              top: slot - 7,
              height: 9,
              child: DecoratedBox(
                decoration: BoxDecoration(
                  color: shade,
                  borderRadius: BorderRadius.circular(5),
                ),
              ),
            ),
            Positioned(
              left: 22,
              top: 22,
              // The light is on while it prints.
              child: Container(
                width: 11,
                height: 11,
                decoration: BoxDecoration(
                  color: working ? p.sun : shade,
                  shape: BoxShape.circle,
                ),
              ),
            ),
            for (final (i, w) in const [34.0, 20.0].indexed)
              Positioned(
                right: 22 + i * 42,
                top: 24,
                child: Container(
                  width: w,
                  height: 7,
                  decoration: BoxDecoration(
                    color: shade,
                    borderRadius: BorderRadius.circular(4),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}
