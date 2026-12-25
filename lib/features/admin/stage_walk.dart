import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../../core/core.dart';
import '../../data/data.dart';
import 'stage_trail.dart';

/// Where one person is on the road. When their stage changes they walk to the
/// next stop.
class StageWalk extends StatefulWidget {
  const StageWalk({
    super.key,
    required this.person,
    required this.stage,
    this.onArrive,
  });

  final Person person;
  final AdmissionStage stage;

  /// Called when they have walked to a new stop.
  final VoidCallback? onArrive;

  @override
  State<StageWalk> createState() => _StageWalkState();
}

class _StageWalkState extends State<StageWalk>
    with SingleTickerProviderStateMixin {
  late final _controller =
      AnimationController(
        vsync: this,
        duration: const Duration(milliseconds: 900),
        value: 1,
      )..addStatusListener((status) {
        if (status.isCompleted) _arrive();
      });
  late AdmissionStage _from = widget.stage;
  int _party = 0;

  void _arrive() {
    Haptic.success(context);
    if (widget.stage == AdmissionStage.enrolled) setState(() => _party++);
    widget.onArrive?.call();
  }

  @override
  void didUpdateWidget(StageWalk old) {
    super.didUpdateWidget(old);
    if (old.stage == widget.stage) return;
    _from = old.stage;
    if (!context.calm) {
      _controller.forward(from: 0);
      return;
    }
    // The page around this is being built just now, so it hears afterwards.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _arrive();
    });
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final text = MediaQuery.textScalerOf(context).clamp(maxScaleFactor: 1.4);
    final height = trailHeight(text);
    final there = widget.stage == AdmissionStage.enrolled;
    return TextSize(
      text,
      child: Semantics(
        label:
            'Stop ${widget.stage.index + 1} of '
            '${AdmissionStage.values.length}: ${widget.stage.label}',
        excludeSemantics: true,
        child: ClipRRect(
          borderRadius: BorderRadius.circular(Corners.panel),
          child: SizedBox(
            height: height,
            child: LayoutBuilder(
              builder: (context, box) {
                final trail = StageTrail(Size(box.maxWidth, height));
                final a = trail.reach(_from);
                final b = trail.reach(widget.stage);
                return AnimatedBuilder(
                  animation: _controller,
                  child: _face(context),
                  builder: (context, face) {
                    final v = _controller.value;
                    final k = Curves.easeInOutSine.transform(v);
                    final here = a + (b - a) * k;
                    final at =
                        trail.at(here) -
                        Offset(0, math.sin(k * math.pi * 3).abs() * 9);
                    return Stack(
                      clipBehavior: Clip.none,
                      children: [
                        Positioned.fill(
                          child: CustomPaint(
                            painter: TrailPainter(
                              trail,
                              context.colors,
                              flag: there
                                  ? Motion.enter.transform(
                                      ((v - .7) / .3).clamp(0, 1),
                                    )
                                  : 0,
                            ),
                          ),
                        ),
                        for (final s in AdmissionStage.values)
                          StageName(s, trail: trail, on: s == widget.stage),
                        for (final s in AdmissionStage.values)
                          Positioned.fromRect(
                            rect: Rect.fromCenter(
                              center: trail.stop(s),
                              width: 22,
                              height: 22,
                            ),
                            child: _Post(passed: trail.reach(s) <= here + 1),
                          ),
                        Positioned.fromRect(
                          rect: Rect.fromCenter(
                            center: at,
                            width: 54,
                            height: 54,
                          ),
                          child: face!,
                        ),
                        Positioned.fill(
                          child: Confetti(
                            burst: _party,
                            origin: const Alignment(.7, 0),
                          ),
                        ),
                      ],
                    );
                  },
                );
              },
            ),
          ),
        ),
      ),
    );
  }

  /// Their picture, ringed by the sun: this is where they are now.
  Widget _face(BuildContext context) {
    final p = context.colors;
    return DecoratedBox(
      decoration: BoxDecoration(color: p.canvas, shape: BoxShape.circle),
      child: Container(
        margin: const EdgeInsets.all(2),
        padding: const EdgeInsets.all(3),
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          border: Border.all(color: p.sun, width: 3),
        ),
        child: Avatar(widget.person, size: 44),
      ),
    );
  }
}

/// A stop on the road, filled in once it has been passed.
class _Post extends StatelessWidget {
  const _Post({required this.passed});

  final bool passed;

  @override
  Widget build(BuildContext context) {
    final p = context.colors;
    return AnimatedContainer(
      duration: context.motion(Motion.base),
      decoration: BoxDecoration(
        color: passed ? p.accent : p.raised,
        shape: BoxShape.circle,
        border: Border.all(color: p.accent, width: 2),
      ),
      child: passed
          ? Icon(
              Symbols.check_rounded,
              size: 15,
              color: p.onAccent,
              weight: 700,
            )
          : null,
    );
  }
}
