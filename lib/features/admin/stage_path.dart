import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../../core/core.dart';
import '../../data/data.dart';
import 'stage_trail.dart';

/// The five stops of admissions with how many people are at each.
///
/// Call [StagePathState.travel] when someone moves: their face goes to the stop
/// they were at, walks along the road to the next, and only then does the count
/// there go up.
class StagePath extends StatefulWidget {
  const StagePath({
    super.key,
    required this.counts,
    required this.value,
    required this.onChanged,
  });

  final Map<AdmissionStage, int> counts;

  /// The stop whose people are listed below.
  final AdmissionStage value;
  final ValueChanged<AdmissionStage> onChanged;

  @override
  State<StagePath> createState() => StagePathState();
}

/// Someone on the road.
class _Trip {
  _Trip(this.person, this.from, this.to, this.start, this.controller);

  final Person person;
  final AdmissionStage from;
  final AdmissionStage to;

  /// Where on screen they set off, or null to start at their stop.
  final Offset? start;
  final AnimationController controller;
}

class StagePathState extends State<StagePath> with TickerProviderStateMixin {
  final _scene = GlobalKey();
  final _overlay = OverlayPortalController();
  final _trips = <_Trip>[];
  final _landings = <AdmissionStage, int>{};
  int _party = 0;

  /// Sends someone along the road. [start] is where their face is on screen.
  void travel(
    Person person, {
    required AdmissionStage from,
    required AdmissionStage to,
    Rect? start,
  }) {
    if (context.calm) {
      setState(() => _land(to));
      return;
    }
    final trip = _Trip(
      person,
      from,
      to,
      start?.center,
      AnimationController(
        vsync: this,
        duration: const Duration(milliseconds: 1050),
      ),
    );
    trip.controller.addStatusListener((status) {
      if (!status.isCompleted) return;
      setState(() {
        _trips.remove(trip);
        _land(to);
      });
      trip.controller.dispose();
    });
    setState(() => _trips.add(trip));
    if (!_overlay.isShowing) _overlay.show();
    trip.controller.forward();
  }

  void _land(AdmissionStage at) {
    _landings[at] = (_landings[at] ?? 0) + 1;
    if (at == AdmissionStage.enrolled) _party++;
    Haptic.success(context);
  }

  @override
  void dispose() {
    for (final t in _trips) {
      t.controller.dispose();
    }
    super.dispose();
  }

  int _shown(AdmissionStage s) =>
      widget.counts[s]! - _trips.where((t) => t.to == s).length;

  @override
  Widget build(BuildContext context) {
    final text = MediaQuery.textScalerOf(context).clamp(maxScaleFactor: 1.4);
    final height = 186 + (text.scale(10) / 10 - 1) * 90;
    return OverlayPortal(
      controller: _overlay,
      overlayChildBuilder: _road,
      child: MediaQuery(
        data: MediaQuery.of(context).copyWith(textScaler: text),
        child: ClipRRect(
          key: _scene,
          borderRadius: BorderRadius.circular(Corners.panel),
          child: SizedBox(
            height: height,
            child: LayoutBuilder(
              builder: (context, box) {
                final trail = StageTrail(Size(box.maxWidth, height));
                return Stack(
                  children: [
                    Positioned.fill(
                      child: TweenAnimationBuilder<double>(
                        tween: Tween(end: _party > 0 ? 1 : 0),
                        duration: context.motion(Motion.scene),
                        curve: Motion.pop,
                        builder: (context, flag, _) => CustomPaint(
                          painter: TrailPainter(
                            trail,
                            context.colors,
                            flag: flag,
                          ),
                        ),
                      ),
                    ),
                    for (final s in AdmissionStage.values)
                      _name(context, trail, s),
                    for (final s in AdmissionStage.values)
                      Positioned.fromRect(
                        rect: Rect.fromCenter(
                          center: trail.stop(s),
                          width: 48,
                          height: 48,
                        ),
                        child: _Stop(
                          stage: s,
                          count: _shown(s),
                          chosen: s == widget.value,
                          landings: _landings[s] ?? 0,
                          onTap: () => widget.onChanged(s),
                        ),
                      ),
                  ],
                );
              },
            ),
          ),
        ),
      ),
    );
  }

  Widget _name(BuildContext context, StageTrail trail, AdmissionStage s) {
    final p = context.colors;
    final at = trail.stop(s);
    final above = StageTrail.nameAbove(s);
    const wide = 120.0;
    // The first and last names are kept inside the picture.
    final left = (at.dx - wide / 2).clamp(6.0, trail.size.width - wide - 6);
    final align = switch (s) {
      AdmissionStage.enquiry => TextAlign.left,
      AdmissionStage.enrolled => TextAlign.right,
      _ => TextAlign.center,
    };
    return Positioned(
      left: left,
      width: wide,
      top: above ? null : at.dy + 25,
      bottom: above ? trail.size.height - at.dy + 25 : null,
      child: ExcludeSemantics(
        child: AnimatedDefaultTextStyle(
          duration: context.motion(Motion.base),
          textAlign: align,
          style: context.type.caption.copyWith(
            color: s == widget.value ? p.ink : p.inkSoft,
            fontWeight: s == widget.value ? FontWeight.w700 : FontWeight.w500,
          ),
          child: Text(s.label, maxLines: 1),
        ),
      ),
    );
  }

  /// Everyone on the road, drawn above the page so that they can come up from
  /// the cards below.
  Widget _road(BuildContext context) {
    final box = _scene.currentContext?.findRenderObject() as RenderBox?;
    if (box == null || !box.attached || !box.hasSize) {
      return const SizedBox.shrink();
    }
    final trail = StageTrail(box.size);
    final screen = MediaQuery.sizeOf(context);
    final door = box.localToGlobal(trail.stop(AdmissionStage.enrolled));
    return IgnorePointer(
      child: Stack(
        children: [
          for (final t in _trips)
            AnimatedBuilder(
              animation: t.controller,
              child: ExcludeSemantics(child: Avatar(t.person, size: 40)),
              builder: (context, face) => _walk(box, trail, t, face!),
            ),
          Positioned.fill(
            child: Confetti(
              burst: _party,
              origin: Alignment(
                door.dx / screen.width * 2 - 1,
                (door.dy - 40) / screen.height * 2 - 1,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _walk(RenderBox box, StageTrail trail, _Trip t, Widget face) {
    final v = t.controller.value;
    final joins = t.start == null ? 0.0 : .4;
    const arrives = .9;
    final Offset at;
    if (v < joins) {
      final k = Motion.move.transform(v / joins);
      final stop = box.localToGlobal(trail.stop(t.from));
      at = Offset.lerp(t.start, stop, k)! +
          Offset(0, -math.sin(k * math.pi) * 30);
    } else {
      final k = Curves.easeInOutSine.transform(
        ((v - joins) / (arrives - joins)).clamp(0, 1),
      );
      // Three small hops on the way.
      final hop = (math.sin(k * math.pi * 3)).abs() * 9;
      at = box.localToGlobal(trail.between(t.from, t.to, k)) - Offset(0, hop);
    }
    final gone = ((v - arrives) / (1 - arrives)).clamp(0.0, 1.0);
    return Positioned.fromRect(
      rect: Rect.fromCenter(center: at, width: 46, height: 46),
      child: Transform.scale(
        scale: 1 - gone * .75,
        child: Opacity(
          opacity: 1 - gone * gone,
          child: DecoratedBox(
            decoration: BoxDecoration(
              color: context.colors.canvas,
              shape: BoxShape.circle,
            ),
            child: Center(child: face),
          ),
        ),
      ),
    );
  }
}

/// One stop: a round sign with the number of people waiting there.
class _Stop extends StatelessWidget {
  const _Stop({
    required this.stage,
    required this.count,
    required this.chosen,
    required this.landings,
    required this.onTap,
  });

  final AdmissionStage stage;
  final int count;
  final bool chosen;

  /// Goes up each time someone arrives, which makes the sign jump.
  final int landings;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final p = context.colors;
    return Pressable(
      onTap: onTap,
      selected: chosen,
      label: '${stage.label}, ${Fmt.count(count, 'person', 'people')}',
      excludeChildSemantics: true,
      dip: .88,
      radius: 24,
      child: TweenAnimationBuilder<double>(
        key: ValueKey(landings),
        tween: Tween(begin: landings == 0 ? 1 : 1.4, end: 1),
        duration: context.motion(Motion.slow),
        curve: Motion.enter,
        builder: (context, scale, child) =>
            Transform.scale(scale: scale, child: child),
        child: Center(
          child: AnimatedContainer(
            duration: context.motion(Motion.base),
            curve: Motion.enter,
            width: chosen ? 44 : 36,
            height: chosen ? 44 : 36,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: chosen ? p.accent : p.raised,
              shape: BoxShape.circle,
              border: Border.all(
                color: chosen ? p.canvas : p.accent,
                width: chosen ? 3 : 2,
              ),
            ),
            child: Swap(
              value: count,
              alignment: Alignment.center,
              child: Text(
                '$count',
                textScaler: TextScaler.noScaling,
                style: context.type.number.copyWith(
                  fontSize: chosen ? 19 : 16,
                  height: 1.1,
                  color: chosen ? p.onAccent : p.ink,
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
