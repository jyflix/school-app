import 'package:material_ui/material_ui.dart';

import '../../core/core.dart';
import '../../data/data.dart';
import 'crowd.dart';
import 'crowd_motion.dart';
import 'crowd_plan.dart';
import 'welcome_fit.dart';

/// The nearest hill, with what to do on it. With the first pick the button that
/// goes on comes up there.
class WelcomeGround extends StatelessWidget {
  const WelcomeGround({
    super.key,
    required this.fit,
    required this.motion,
    required this.land,
    required this.glow,
    required this.screen,
    required this.scrolled,
    required this.words,
    required this.picked,
    required this.onHint,
    required this.onGo,
  });

  final WelcomeFit fit;
  final CrowdMotion motion;
  final Land land;
  final Animation<double> glow;
  final Size screen;

  /// How far the people have been scrolled by now.
  final double Function() scrolled;

  /// How much of the words can be seen.
  final Animation<double> words;
  final Role? picked;
  final VoidCallback onHint;
  final VoidCallback onGo;

  /// It waits for the wave of colour to go by.
  static const _rise = Interval(.25, 1, curve: Motion.enter);

  /// How to begin, until somebody is picked. Then that goes, and the ground
  /// comes up with the way on.
  @override
  Widget build(BuildContext context) {
    // Made once, or every frame would measure all the words again.
    final beginning = _beginning();
    final note = WelcomeNote(fit);
    final way = switch (picked) {
      final role? => _way(context, role),
      null => null,
    };
    return TweenAnimationBuilder(
      tween: Tween<double>(end: picked == null ? 0 : 1),
      duration: context.motion(const Duration(milliseconds: 520)),
      builder: (context, t, _) {
        final drop = fit.drop * (1 - Motion.pop.transform(t));
        return Stack(
          children: [
            Positioned.fill(
              child: IgnorePointer(
                child: RepaintBoundary(
                  child: CustomPaint(
                    painter: _GroundPainter(
                      motion: motion,
                      land: land,
                      glow: glow,
                      tone: fit.plan.tone(fit.plan.hills.length),
                      lean: fit.plan.hills.last.lean < 0 ? .12 : -.12,
                      crest: drop,
                      // A straight edge for people to be scrolled up to.
                      fall: fit.scrolls ? 0 : 9,
                      // As fast as over the land.
                      reach: Offset(screen.width, fit.height).distance,
                      shift: () =>
                          Offset(0, fit.ground - screen.height - scrolled()),
                    ),
                  ),
                ),
              ),
            ),
            Positioned(
              left: fit.groundSide,
              right: fit.groundSide,
              top: WelcomeFit.edge,
              bottom: fit.foot,
              child: FadeTransition(
                opacity: words,
                child: Column(
                  children: [
                    Expanded(
                      child: Stack(
                        alignment: Alignment.center,
                        children: [
                          if (t < .2)
                            Opacity(opacity: 1 - t / .2, child: beginning),
                          if (way != null)
                            // From behind an edge over the small print, as
                            // people come up from behind a hill.
                            ClipRect(
                              clipBehavior: t < 1 ? Clip.hardEdge : Clip.none,
                              child: FractionalTranslation(
                                translation: Offset(0, 1 - _rise.transform(t)),
                                child: way,
                              ),
                            ),
                        ],
                      ),
                    ),
                    if (!fit.scrolls) ...[
                      const SizedBox(height: WelcomeFit.gap),
                      note,
                    ],
                  ],
                ),
              ),
            ),
          ],
        );
      },
    );
  }

  /// A finger that tries the words is shown where to tap.
  Widget _beginning() => GestureDetector(
    behavior: HitTestBehavior.opaque,
    excludeFromSemantics: true,
    onTap: onHint,
    child: Padding(
      padding: EdgeInsets.only(top: fit.drop),
      child: Center(child: EvenLines(fit.hintWords, style: fit.hint)),
    ),
  );

  /// What [role] is for, and the button that goes on.
  Widget _way(BuildContext context, Role role) {
    final words = WelcomeWords.goAs(role);
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        if (fit.showBlurb) ...[
          SizedBox(
            height: fit.blurb.height,
            child: Center(child: _swap(context, role.blurb, fit.blurb.style)),
          ),
          const SizedBox(height: WelcomeFit.gap),
        ],
        // One thing to a screen reader, which says so when it comes up.
        MergeSemantics(
          child: Semantics(
            liveRegion: true,
            child: Pressable(
              onTap: onGo,
              radius: 18,
              ring: Colors.white,
              ringGap: 3,
              label: words,
              excludeChildSemantics: true,
              child: Container(
                width: fit.goWidth,
                height: fit.go.height,
                alignment: Alignment.center,
                padding: const EdgeInsets.symmetric(horizontal: 16),
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(18),
                ),
                child: _swap(
                  context,
                  fit.shortGo ? WelcomeWords.go : words,
                  fit.go.style.copyWith(
                    color: Palette.of(role, Theme.of(context).brightness).hill,
                  ),
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }

  /// The old words are gone before the new ones come.
  Widget _swap(BuildContext context, String words, TextStyle style) =>
      AnimatedSwitcher(
        duration: context.motion(Motion.base),
        switchInCurve: const Interval(.4, 1),
        switchOutCurve: const Interval(.65, 1),
        transitionBuilder: crossFade,
        child: EvenLines(words, key: ValueKey(words), style: style),
      );
}

/// The small print.
class WelcomeNote extends StatelessWidget {
  const WelcomeNote(this.fit, {super.key});

  final WelcomeFit fit;

  @override
  Widget build(BuildContext context) =>
      EvenLines(WelcomeWords.note, style: fit.note.style);
}

class _GroundPainter extends CustomPainter {
  _GroundPainter({
    required this.motion,
    required this.land,
    required this.glow,
    required this.tone,
    required this.lean,
    required this.crest,
    required this.fall,
    required this.reach,
    required this.shift,
  }) : super(repaint: Listenable.merge([motion, glow]));

  final CrowdMotion motion;
  final Land land;
  final Animation<double> glow;
  final double tone;
  final double lean;
  final double crest;
  final double fall;
  final double reach;

  /// From the scene with the people in it to this one.
  final Offset Function() shift;

  @override
  void paint(Canvas canvas, Size size) => land.paint(
    canvas,
    Hill(
      width: size.width,
      crest: crest,
      fall: fall,
      lean: lean,
      // On past the edge, so that nothing behind it shines through there.
    ).path(size.height + 2),
    motion,
    tone: tone,
    glow: glow.value,
    reach: reach,
    shift: shift(),
  );

  @override
  bool shouldRepaint(_GroundPainter old) =>
      old.motion != motion ||
      old.land != land ||
      old.tone != tone ||
      old.lean != lean ||
      old.crest != crest ||
      old.fall != fall ||
      old.reach != reach;
}
