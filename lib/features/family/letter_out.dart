import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../../core/core.dart';
import '../../data/data.dart';
import 'leave_letter.dart';
import 'leave_words.dart';

/// The stamp held above the letter while it is dragged, and pressed onto it
/// when [down] reaches 1.
class LooseStamp extends StatelessWidget {
  const LooseStamp({
    super.key,
    required this.yes,
    required this.show,
    this.down = 0,
  });

  final bool yes;
  final double show;
  final double down;

  @override
  Widget build(BuildContext context) {
    final p = context.colors;
    return Align(
      // On the side that stays in view the longest.
      alignment: Alignment(yes ? -.86 : .86, -.35),
      child: Opacity(
        opacity: (show * .62 + down * .38).clamp(0, 1),
        child: Transform.scale(
          scale: 1.34 - .34 * down,
          child: MediaQuery(
            // Holds the stamp still: this widget moves it.
            data: MediaQuery.of(context).copyWith(disableAnimations: true),
            child: Stamp(
              yes ? 'APPROVED' : 'DECLINED',
              color: yes ? p.goodText : p.badText,
              size: 28,
              angle: yes ? -.17 : .15,
            ),
          ),
        ),
      ),
    );
  }
}

/// The stamp comes down, then the letter goes out of the side it was pulled to.
class LeavingLetter extends StatefulWidget {
  const LeavingLetter(
    this.request, {
    super.key,
    required this.effects,
    required this.yes,
    required this.from,
    required this.onGone,
  });

  final LeaveRequest request;
  final List<LeaveEffect> effects;
  final bool yes;
  final double from;
  final VoidCallback onGone;

  @override
  State<LeavingLetter> createState() => _LeavingLetterState();
}

class _LeavingLetterState extends State<LeavingLetter>
    with SingleTickerProviderStateMixin {
  static const _lands = .2;
  static const _leaves = .5;

  bool _landed = false;
  late final AnimationController _controller =
      AnimationController(
          vsync: this,
          duration: const Duration(milliseconds: 900),
        )
        ..addListener(() {
          if (_landed || _controller.value < _lands) return;
          _landed = true;
          Haptic.success(context);
        })
        ..addStatusListener((s) {
          if (s.isCompleted) widget.onGone();
        })
        ..forward();

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final width = MediaQuery.widthOf(context);
    return IgnorePointer(
      child: ExcludeSemantics(
        child: AnimatedBuilder(
          animation: _controller,
          child: LeaveLetter(widget.request, effects: widget.effects),
          builder: (context, child) {
            final t = _controller.value;
            final down = Curves.easeIn.transform((t / _lands).clamp(0, 1));
            final after = ((t - _lands) / (_leaves - _lands)).clamp(0.0, 1.0);
            final press = math.sin(after * math.pi) * .014 * (1 - after);
            final out = Motion.exit.transform(
              ((t - _leaves) / (1 - _leaves)).clamp(0, 1),
            );
            final side = widget.yes ? 1 : -1;
            final x = widget.from + side * out * width * 1.35;
            return Transform.translate(
              // Down a little, or the header would cut its top off.
              offset: Offset(x, out * 26),
              child: Transform.rotate(
                angle: x / 320 * .16,
                alignment: const Alignment(0, 1.3),
                child: Transform.scale(
                  scale: 1 - press,
                  child: Stack(
                    fit: StackFit.passthrough,
                    children: [
                      child!,
                      Positioned.fill(
                        child: LooseStamp(yes: widget.yes, show: 1, down: down),
                      ),
                    ],
                  ),
                ),
              ),
            );
          },
        ),
      ),
    );
  }
}
