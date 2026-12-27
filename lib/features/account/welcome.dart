import 'dart:math' as math;
import 'dart:ui' show lerpDouble;

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../app/people.dart';
import '../../core/core.dart';
import '../../data/data.dart';
import 'crowd.dart';
import 'crowd_motion.dart';
import 'sign_in.dart';
import 'welcome_fit.dart';
import 'welcome_ground.dart';
import 'welcome_sundial.dart';

/// The first screen. Night turns to dawn, the name rises from behind a hill, and
/// then the whole school looks over it and asks who you are. The sun waits for
/// the answer: it comes up behind the one you tap, and the sky goes to their
/// hour of the day.
class WelcomePage extends StatefulWidget {
  const WelcomePage({super.key});

  @override
  State<WelcomePage> createState() => _WelcomePageState();
}

class _WelcomePageState extends State<WelcomePage>
    with TickerProviderStateMixin {
  static bool _seen = false;

  static const _night = -.22;
  static const _dawn = -.004;

  /// When the crowd shows itself, as a share of the opening. The name has gone
  /// by then, and the question is there.
  static const _arrival = .56;

  late final _intro = AnimationController(
    vsync: this,
    duration: Duration(milliseconds: _seen ? 1300 : 2600),
  )..addListener(_letThemIn);
  late final AnimationController _drift = AnimationController(
    vsync: this,
    duration: const Duration(seconds: 90),
  )..addListener(() => _crowd.idle(_drift.value * 90));

  /// How far the night is over. The moon sets by this, so it is off gently, and
  /// the dawn, which is in the second half of it, has time to be seen.
  late final _glow = _intro.drive(
    CurveTween(curve: const Interval(0, .66, curve: Curves.easeInOutSine)),
  );
  late final _groundWords = _intro.drive(
    CurveTween(curve: const Interval(.72, .95, curve: Motion.move)),
  );

  /// Whoever has left the school cannot be signed in as any more.
  late final _roles = [
    for (final role in Role.values)
      if (demoAccount(context.read<DirectoryStore>(), role).active) role,
  ];
  late final _crowd = CrowdMotion(
    vsync: this,
    hours: [for (final role in _roles) role.hour],
    dawn: _dawn,
  );
  final _scroll = ScrollController();
  final _scene = GlobalKey();
  bool _arrived = false;
  int? _picked;

  /// The sheet that signs somebody in, for as long as any of it is there, and
  /// where the land was before.
  GlobalKey? _sheet;
  double _rest = 0;

  /// The layout, for as long as nothing changes that it was made for.
  late WelcomeFit _fit;
  Object? _fitFor;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _crowd.calm = context.calm;
    if (context.calm) {
      _intro.value = 1;
    } else if (_intro.isDismissed) {
      _intro.forward();
    }
    if (context.calm || !Awake.of(context)) {
      _drift.stop();
      _crowd.rest();
    } else if (!_drift.isAnimating) {
      _drift.repeat();
    }
    _seen = true;
  }

  @override
  void dispose() {
    _intro.dispose();
    _drift.dispose();
    _crowd.dispose();
    _scroll.dispose();
    super.dispose();
  }

  void _letThemIn() {
    if (_arrived || _intro.value < _arrival) return;
    _crowd.arrive();
    setState(() => _arrived = true);
  }

  /// How far the sun behind somebody comes up over the place that is theirs, as
  /// a share of its height.
  static const _overhead = .4;

  /// Nobody has to sit through the opening.
  void _hurry() {
    if (_intro.isAnimating) _intro.animateTo(1, duration: Motion.slow);
  }

  /// Whoever is picked while the edge of the ground or the screen hides some of
  /// them is moved clear of it, together with the sun over their head.
  void _bringOut(BuildContext cell) {
    final box = cell.findRenderObject()! as RenderBox;
    final sun = Offset(0, box.size.height * _overhead);
    box.showOnScreen(
      rect: -sun & (box.size + sun),
      duration: context.motion(Motion.slow),
      curve: Motion.move,
    );
  }

  /// Words that the land takes along to the edge of the screen are not cut in
  /// half there. They go.
  Widget _whole(double top, Widget words) => AnimatedOpacity(
    opacity: top - _scrolled < MediaQuery.viewPaddingOf(context).top ? 0 : 1,
    duration: context.motion(Motion.quick),
    alwaysIncludeSemantics: true,
    child: words,
  );

  double _phase(double from, double to, [Curve curve = Motion.move]) =>
      curve.transform(((_intro.value - from) / (to - from)).clamp(0.0, 1.0));

  double get _opening => lerpDouble(_night, _dawn, _glow.value)!;
  double get _day => _opening + _crowd.hour - _dawn;
  double get _scrolled => _scroll.hasClients ? _scroll.offset : 0;

  /// Words are white by night and black by day. Anything in between is hard to
  /// read, so the letters turn at once, one [late]r than the other.
  Color _ink({required bool dark, int late = 0}) => SkyColors.at(
    _opening < -.05 + late * .005 ? _night : _dawn,
    dark: dark,
  ).ink;

  void _measure(Size screen) {
    final now = (
      screen,
      MediaQuery.viewPaddingOf(context),
      MediaQuery.textScalerOf(context),
      MediaQuery.boldTextOf(context),
      context.type,
    );
    if (now == _fitFor) return;
    _fitFor = now;
    _fit = WelcomeFit.of(context, screen, _roles);
    _crowd.arrange(_fit.plan);
  }

  @override
  Widget build(BuildContext context) {
    final brightness = Theme.of(context).brightness;
    final dark = brightness == Brightness.dark;
    final land = Land.of(_roles, brightness);
    return LayoutBuilder(
      builder: (context, box) {
        final screen = box.biggest;
        _measure(screen);
        final fit = _fit;
        final plan = fit.plan;
        final arc = _arc(fit, screen);
        final page = Material(
          color: land.at(_picked, plan.tone(plan.hills.length)),
          child: Listener(
            onPointerDown: (_) => _hurry(),
            child: Stack(
              children: [
                Positioned.fill(
                  child: RepaintBoundary(
                    child: CustomPaint(
                      painter: _SkyPainter(
                        repaint: Listenable.merge([_intro, _crowd, _scroll]),
                        air: _drift,
                        day: () => _day,
                        light: () => _crowd.light,
                        scrolled: () => _scrolled,
                        arc: arc,
                        dark: dark,
                        // Clear of the words on a wide screen, too.
                        drift: screen.width < 600 ? .52 : .74,
                      ),
                    ),
                  ),
                ),
                Positioned.fill(
                  // Nobody is behind the ground, for a keyboard and a screen
                  // reader or for a finger that misses the button. The pixel is
                  // for a seam.
                  bottom: fit.scrolls ? fit.ground - 1 : 0,
                  child: ScrollConfiguration(
                    behavior: ScrollConfiguration.of(context)
                        .copyWith(scrollbars: fit.scrolls),
                    child: SingleChildScrollView(
                      controller: _scroll,
                      physics: fit.scrolls
                          ? null
                          : const NeverScrollableScrollPhysics(),
                      // Room for the land to go up in.
                      padding: EdgeInsets.only(
                        bottom: _sheet == null ? 0 : screen.height,
                      ),
                      child: SizedBox(
                        key: _scene,
                        height: fit.height,
                        child: Stack(
                          children: [
                            if (!_arrived) _sundial(fit, arc),
                            _head(context, fit, dark),
                            Positioned.fill(
                              key: const ValueKey(Crowd),
                              child: Crowd(
                                roles: _roles,
                                plan: plan,
                                motion: _crowd,
                                land: land,
                                glow: _glow,
                                sun: () => SkyColors.at(_day, dark: dark).sun,
                                picked: _picked,
                                ready: _arrived,
                                onPick: (cell, i) {
                                  _crowd.pick(i);
                                  setState(() => _picked = i);
                                  _bringOut(cell);
                                },
                              ),
                            ),
                            if (!_arrived)
                              _sundial(
                                fit,
                                arc,
                                shadow: Colors.black.withValues(alpha: .22),
                              ),
                            if (fit.scrolls)
                              Positioned(
                                left: fit.groundSide,
                                right: fit.groundSide,
                                top: plan.height + 10,
                                child: WelcomeNote(fit),
                              ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
                Positioned(
                  left: 0,
                  right: 0,
                  bottom: 0,
                  height: fit.ground,
                  child: WelcomeGround(
                    fit: fit,
                    motion: _crowd,
                    land: land,
                    glow: _glow,
                    screen: screen,
                    scrolled: () => _scrolled,
                    words: _groundWords,
                    picked: switch (_picked) {
                      final i? => _roles[i],
                      null => null,
                    },
                    onHint: _crowd.beckon,
                    onGo: _signIn,
                  ),
                ),
              ],
            ),
          ),
        );
        return AnimatedBuilder(
          animation: _intro,
          child: page,
          builder: (context, page) => AnnotatedRegion<SystemUiOverlayStyle>(
            value: overlayFor(SkyColors.at(_opening, dark: dark).brightness)
                .copyWith(systemNavigationBarIconBrightness: Brightness.light),
            child: page!,
          ),
        );
      },
    );
  }

  /// The way of the moon. The clouds hang from it too: as high as this, the
  /// small one is next to the name, and the large one between the question and
  /// the heads.
  SunArc _arc(WelcomeFit fit, Size screen) {
    const small = .06;
    const large = .2;
    final name = fit.name.dy + fit.nameStyle.fontSize! / 2;
    final heads = fit.plan.hills.first.crest - 84 * fit.plan.unit;
    final between = math.max(fit.headBottom + 26, (fit.headBottom + heads) / 2);
    final high = (between - name) / (large - small);
    final top = name - high * small;
    return SunArc(
      width: screen.width,
      top: top,
      horizon: top + high,
      // The moon goes down at the very side, clear of the name.
      inset: 0,
    );
  }

  /// Its fin, or with a colour its [shadow].
  Widget _sundial(WelcomeFit fit, SunArc arc, {Color? shadow}) =>
      Positioned.fill(
        child: IgnorePointer(
          child: CustomPaint(
            painter: SundialPainter(
              repaint: _intro,
              hill: fit.plan.hills.first,
              moon: () => arc.at(SkyPainter.moonAt(_opening)),
              up: () => shadow == null
                  ? 1 - _phase(.42, .52, Motion.exit)
                  : 1 - _phase(.32, .46),
              shadow: shadow,
            ),
          ),
        ),
      );

  /// The name, and the question once the name has stepped aside for it.
  Widget _head(BuildContext context, WelcomeFit fit, bool dark) =>
      Positioned.fill(
        key: const ValueKey(WelcomeWords.question),
        child: AnimatedBuilder(
          animation: Listenable.merge([_intro, _scroll]),
          builder: (context, _) => Stack(
            children: [_name(context, fit, dark), _question(fit, dark)],
          ),
        ),
      );

  /// "Sundial", rising letter by letter from behind the hill, then stepping
  /// aside.
  Widget _name(BuildContext context, WelcomeFit fit, bool dark) {
    const word = WelcomeWords.name;
    final aside = _phase(.34, .58);
    final width = MediaQuery.widthOf(context);
    final small = fit.nameStyle.fontSize!;
    final big = math.min(small * 2.52, width * .16);
    final fontSize = lerpDouble(big, small, aside)!;
    final style = fit.nameStyle.copyWith(
      fontSize: fontSize,
      letterSpacing: -fontSize * .02,
    );
    final wide = lineWidth(context, word, style, scaler: TextScaler.noScaling);
    final from = Offset(
      (width - wide) / 2,
      fit.plan.hills.first.crest - big * 1.75,
    );
    final at = Offset.lerp(from, fit.name, aside)!;
    return Positioned(
      left: at.dx,
      top: at.dy,
      child: _whole(
        at.dy,
        Semantics(
          label: word,
          excludeSemantics: true,
          child: MediaQuery.withNoTextScaling(
            child: Row(
              children: [
                for (final (i, letter) in word.split('').indexed)
                  Transform.translate(
                    offset: Offset(
                      0,
                      big *
                          2.6 *
                          (1 -
                              _phase(.03 + i * .02, .24 + i * .02, Motion.pop)),
                    ),
                    child: Text(
                      letter,
                      style: style.copyWith(
                        color: _ink(dark: dark, late: i),
                      ),
                    ),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  /// "Who are you?", one word after the other.
  Widget _question(WelcomeFit fit, bool dark) => Positioned(
    left: fit.ask.dx,
    top: fit.ask.dy,
    child: _whole(
      fit.ask.dy,
      Semantics(
        headingLevel: 1,
        namesRoute: true,
        label: WelcomeWords.question,
        excludeSemantics: true,
        child: MediaQuery.withNoTextScaling(
          child: Row(
            children: [
              for (final (i, word) in WelcomeWords.question.split(' ').indexed)
                Transform.translate(
                  offset: Offset(
                    0,
                    28 * (1 - _phase(.48 + i * .04, .64 + i * .04, Motion.pop)),
                  ),
                  child: Text(
                    i == 0 ? word : ' $word',
                    style: fit.askStyle.copyWith(
                      color: _ink(
                        dark: dark,
                      ).withValues(alpha: _phase(.48 + i * .04, .55 + i * .04)),
                    ),
                  ),
                ),
            ],
          ),
        ),
      ),
    ),
  );

  void _signIn() {
    // The last one may still be on its way out.
    if (_sheet == null) _rest = _scrolled;
    final sheet = GlobalKey();
    showSignIn(context, _roles[_picked!], key: sheet);
    setState(() => _sheet = sheet);
    _goAlong(sheet);
  }

  /// The land goes up with the [sheet] and down again with it, also when a
  /// finger pulls it or a keyboard pushes it.
  void _goAlong(GlobalKey sheet) =>
      WidgetsBinding.instance.addPostFrameCallback((_) {
        // Whoever signs in leaves this page.
        if (!mounted || sheet != _sheet) return;
        final box = sheet.currentContext?.findRenderObject() as RenderBox?;
        if (box == null) {
          _scroll.jumpTo(_rest);
          return setState(() => _sheet = null);
        }
        final high = box.size.height;
        final up = MediaQuery.heightOf(context) - box.localToGlobal(.zero).dy;
        final to = lerpDouble(_rest, _over(high), (up / high).clamp(0, 1))!;
        if (to != _scrolled) _scroll.jumpTo(to);
        _goAlong(sheet);
      });

  /// Where the land has to be for whoever is picked to look over a sheet that is
  /// this [high].
  double _over(double high) {
    final cell = _fit.plan.spots[_picked!].cell;
    final clear = cell.bottom + 12 - (MediaQuery.heightOf(context) - high);
    // Not so far that their head and the sun behind it leave at the top.
    final head = cell.top - cell.height * _overhead;
    final most = head - MediaQuery.viewPaddingOf(context).top;
    return math.max(_rest, math.min(clear, most));
  }
}

/// The sky at whatever time it is by now, with its rings around a [light] that
/// moves on its own. It goes up with the land, so that no cloud ends up behind
/// the question. Only paints again, so nothing is built for a frame.
class _SkyPainter extends CustomPainter {
  _SkyPainter({
    required Listenable repaint,
    required this.air,
    required this.day,
    required this.light,
    required this.scrolled,
    required this.arc,
    required this.dark,
    required this.drift,
  }) : super(repaint: Listenable.merge([repaint, air]));

  final Animation<double> air;
  final double Function() day;
  final Offset Function() light;
  final double Function() scrolled;
  final SunArc arc;
  final bool dark;
  final double drift;

  @override
  void paint(Canvas canvas, Size size) => SkyPainter(
    t: day(),
    arc: arc.raised(scrolled()),
    light: light() - Offset(0, scrolled()),
    hill: Colors.transparent,
    hillShade: Colors.transparent,
    dark: dark,
    drift: drift,
    air: air,
    sunRadius: 31,
    showHills: false,
  ).paint(canvas, size);

  @override
  bool shouldRepaint(_SkyPainter old) =>
      old.arc != arc || old.dark != dark || old.drift != drift;
}
