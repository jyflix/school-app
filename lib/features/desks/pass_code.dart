import 'package:material_ui/material_ui.dart';

import '../../core/core.dart';
import 'badge.dart';

/// Six places for a code, on paper. Digits drop into place, and fall out again
/// when they are cleared.
class CodePlaces extends StatelessWidget {
  const CodePlaces(this.code, {super.key, this.waiting = true});

  static const length = 6;

  /// What has been typed so far.
  final String code;

  /// Marks the next empty place.
  final bool waiting;

  @override
  Widget build(BuildContext context) => Semantics(
    label: code.isEmpty
        ? 'Code, six digits'
        : 'Code, ${code.split('').join(' ')}',
    liveRegion: true,
    excludeSemantics: true,
    child: Row(
      children: [
        for (var i = 0; i < length; i++) ...[
          // Read in threes, as it is written on the pass.
          if (i == 3)
            const SizedBox(width: 18)
          else if (i > 0)
            const SizedBox(width: 7),
          Expanded(
            child: _Place(
              i < code.length ? code[i] : null,
              order: i,
              next: waiting && i == code.length,
            ),
          ),
        ],
      ],
    ),
  );
}

class _Place extends StatefulWidget {
  const _Place(this.digit, {required this.order, required this.next});

  final String? digit;
  final int order;
  final bool next;

  @override
  State<_Place> createState() => _PlaceState();
}

class _PlaceState extends State<_Place> with SingleTickerProviderStateMixin {
  late final _move = AnimationController(
    vsync: this,
    duration: Motion.slow,
    value: 1,
  );

  /// Kept while it falls out.
  late String? _shown = widget.digit;

  @override
  void didUpdateWidget(_Place old) {
    super.didUpdateWidget(old);
    if (widget.digit == old.digit) return;
    if (widget.digit != null) _shown = widget.digit;
    context.calm ? _move.value = 1 : _move.forward(from: 0);
  }

  @override
  void dispose() {
    _move.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final p = context.colors;
    return SizedBox(
      height: 62,
      child: Stack(
        alignment: Alignment.center,
        clipBehavior: Clip.none,
        children: [
          Positioned(
            left: 0,
            right: 0,
            bottom: 0,
            child: AnimatedContainer(
              duration: context.motion(Motion.quick),
              height: widget.next ? 5 : 3,
              decoration: BoxDecoration(
                color: widget.next
                    ? p.hill
                    : BadgeInk.ink.withValues(
                        alpha: widget.digit == null ? .26 : .7,
                      ),
                borderRadius: BorderRadius.circular(3),
              ),
            ),
          ),
          if (_shown case final digit?)
            AnimatedBuilder(
              animation: _move,
              child: Text(
                digit,
                textScaler: TextScaler.noScaling,
                style: context.type.figure.copyWith(
                  fontSize: 42,
                  height: 1.1,
                  color: BadgeInk.ink,
                ),
              ),
              builder: (context, child) {
                final leaving = widget.digit == null;
                // Refused digits fall out one after another.
                final t = leaving
                    ? ((_move.value - widget.order * .07) / .6).clamp(0.0, 1.0)
                    : _move.value;
                final (y, opacity, angle) = leaving
                    ? (
                        Curves.easeInQuad.transform(t) * 54,
                        1 - t,
                        t * (widget.order.isEven ? .3 : -.25),
                      )
                    : (
                        -46 * (1 - Motion.pop.transform(t)),
                        (t * 4).clamp(0.0, 1.0),
                        0.0,
                      );
                return Transform.translate(
                  offset: Offset(0, y - 3),
                  child: Transform.rotate(
                    angle: angle,
                    child: Opacity(opacity: opacity, child: child),
                  ),
                );
              },
            ),
        ],
      ),
    );
  }
}
