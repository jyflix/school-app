import 'dart:math' as math;
import 'dart:ui' show lerpDouble;

import 'package:flutter/gestures.dart';
import 'package:flutter/physics.dart';
import 'package:flutter/semantics.dart';
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../app/people.dart';
import '../../app/sun_reveal.dart';
import '../../core/core.dart';
import '../../data/data.dart';
import 'role_dial.dart';
import 'role_disc.dart';
import 'role_ring.dart';
import 'sign_in.dart';

/// The first screen. Night turns to morning, the name rises from behind the
/// hill, and the hill turns out to be a sundial with a question in the middle:
/// who are you? The roles stand around it like hours. Tap one, or drag the sun,
/// and the shadow swings round until it points at your answer.
class WelcomePage extends StatefulWidget {
  const WelcomePage({super.key});

  @override
  State<WelcomePage> createState() => _WelcomePageState();
}

class _WelcomePageState extends State<WelcomePage>
    with TickerProviderStateMixin {
  static bool _seen = false;

  late final _intro = AnimationController(
    vsync: this,
    duration: Duration(milliseconds: _seen ? 1300 : 2900),
  );
  late final _drift = AnimationController(
    vsync: this,
    duration: const Duration(seconds: 90),
  );

  /// The role the shadow points at, by its place. Halfway round it is noon,
  /// when the shadow is short and points at nobody.
  late final _needle = AnimationController.unbounded(
    vsync: this,
    value: _last / 2,
  );
  late final _reach = AnimationController(vsync: this, duration: Motion.slow);

  /// Every role that somebody at the school still has.
  late final _roles = [
    for (final role in Role.values)
      if (demoAccount(context.read<DirectoryStore>(), role).active) role,
  ];
  late final _last = _roles.length - 1;

  /// It swings a little too far and comes back, like the needle of a compass.
  static final _spring = SpringDescription.withDampingRatio(
    mass: 1,
    stiffness: 120,
    ratio: .74,
  );

  Role? _role;

  /// Whose colour the hill has all over, and those still spreading over it.
  Role? _ground;
  final _pours = <_Pour>[];
  bool _dragging = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (context.calm) {
      _intro.value = 1;
    } else if (_intro.isDismissed) {
      _intro.forward();
    }
    if (context.calm || !Awake.of(context)) {
      _drift.stop();
    } else if (!_drift.isAnimating) {
      _drift.repeat();
    }
    _seen = true;
  }

  @override
  void dispose() {
    for (final c in [_intro, _drift, _needle, _reach]) {
      c.dispose();
    }
    for (final pour in _pours) {
      pour.controller.dispose();
    }
    super.dispose();
  }

  double _phase(
    double from,
    double to, [
    Curve curve = Curves.easeInOutCubic,
  ]) => curve.transform(((_intro.value - from) / (to - from)).clamp(0.0, 1.0));

  /// The hour at which the shadow points at a role. The first stands on the
  /// left, where shadows fall when the sun is low on the right.
  double _hourOf(double place) => .9 - place / _last * .8;
  double _placeAt(double hour) => (.9 - hour) / .8 * _last;

  double _placeOf(Role role) => _roles.indexOf(role).toDouble();

  double get _hour =>
      lerpDouble(-.22, _hourOf(_needle.value), _phase(.24, .76))!;

  static Color _hillOf(Role? role, Brightness brightness) => role != null
      ? Palette.of(role, brightness).hill
      // Before you have said who you are it has nobody's colour.
      : brightness == Brightness.dark
      ? const Color(0xFF17294A)
      : const Color(0xFF22406E);

  void _pick(Role role, Offset from) {
    if (role == _role) return;
    setState(() => _role = role);
    if (context.calm) {
      _needle.value = _placeOf(role);
      _reach.value = 1;
      _ground = role;
      return;
    }
    if (!_dragging) _swingTo(role);
    _reach.forward();
    final pour = _Pour(
      role,
      from,
      AnimationController(
        vsync: this,
        duration: const Duration(milliseconds: 620),
      ),
    );
    _pours.add(pour);
    pour.controller
      ..addStatusListener((status) {
        if (status.isCompleted) _soak(pour);
      })
      ..forward();
  }

  /// [pour] covers the hill now, and everything that was poured before it.
  void _soak(_Pour pour) => setState(() {
    _ground = pour.role;
    final under = _pours.sublist(0, _pours.indexOf(pour) + 1);
    _pours.removeRange(0, under.length);
    for (final p in under) {
      p.controller.dispose();
    }
  });

  void _swingTo(Role role) => _needle.animateWith(
    SpringSimulation(_spring, _needle.value, _placeOf(role), _needle.velocity),
  );

  void _dragSun(double x, _Plan plan) {
    _needle.value = _placeAt(plan.arc.positionFor(x)).clamp(-.3, _last + .3);
    final near = _roles[_needle.value.round().clamp(0, _last)];
    if (near == _role) return;
    Haptic.tick(context);
    _pick(near, plan.ring.at(_placeOf(near)));
  }

  void _dropSun() {
    if (!_dragging) return;
    setState(() => _dragging = false);
    if (_role case final role?) {
      context.calm ? _needle.value = _placeOf(role) : _swingTo(role);
    }
  }

  /// Nobody has to wait for the sun to come up.
  void _hurry([_]) {
    if (_intro.isAnimating && _intro.value < .9) {
      _intro.animateTo(1, duration: Motion.slow, curve: Curves.easeOut);
    }
  }

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, box) {
      final plan = _Plan(context, box.biggest, _roles);
      final brightness = Theme.of(context).brightness;
      return AnimatedBuilder(
        animation: Listenable.merge([_intro, _needle]),
        builder: (context, screen) {
          final sky = SkyColors.at(_hour, dark: brightness == Brightness.dark);
          return AnnotatedRegion<SystemUiOverlayStyle>(
            value: overlayFor(sky.brightness)
                .copyWith(systemNavigationBarIconBrightness: Brightness.light),
            child: screen!,
          );
        },
        child: Listener(
          onPointerDown: _hurry,
          child: Material(
            color: _hillOf(_role, brightness),
            child: FocusTraversalGroup(
              policy: OrderedTraversalPolicy(),
              child: Stack(
                children: [
                  Positioned.fill(child: _scene(plan, back: true)),
                  _wordmark(plan),
                  Positioned.fill(child: _scene(plan, back: false)),
                  if (plan.roomy) ...[
                    Positioned(
                      left: 0,
                      right: 0,
                      top: plan.inset.top,
                      height: plan.arc.horizon - plan.inset.top,
                      child: _sunHandle(plan),
                    ),
                    ..._onTheRing(plan),
                  ] else
                    Positioned.fill(
                      top: plan.arc.horizon - 4,
                      child: _inAList(plan),
                    ),
                ],
              ),
            ),
          ),
        ),
      );
    },
  );

  /// The sky, or the hills in front of it.
  Widget _scene(_Plan plan, {required bool back}) {
    final brightness = Theme.of(context).brightness;
    final dark = brightness == Brightness.dark;
    return IgnorePointer(
      child: RepaintBoundary(
        child: AnimatedBuilder(
          animation: Listenable.merge([
            _intro,
            _needle,
            if (!back) ...[
              _reach,
              if (_role == null) _drift,
              for (final p in _pours) p.controller,
            ],
          ]),
          builder: (context, _) {
            var hill = _hillOf(_ground, brightness);
            final ground = hill;
            final floods = <Flood>[];
            for (final p in _pours) {
              final color = _hillOf(p.role, brightness);
              final spread = Motion.move.transform(p.controller.value);
              floods.add((color: color, from: p.from, spread: spread));
              hill = Color.lerp(hill, color, spread)!;
            }
            return CustomPaint(
              foregroundPainter: back
                  ? null
                  : RoleDialPainter(
                      ring: plan.ring,
                      radius: plan.radius,
                      ground: ground,
                      floods: floods,
                      place: _placeAt(_hour),
                      // Long at sunrise and short at noon, until it has
                      // somebody to point at.
                      reach: plan.roomy
                          ? math.max(
                              Motion.enter.transform(_reach.value),
                              lerpDouble(.8, .13, _phase(.5, .9))!,
                            )
                          : .13,
                      marks: plan.roomy ? _phase(.66, .96) : 0,
                      // Once in five seconds.
                      light: _role == null ? _drift.value * 18 % 1 : null,
                    ),
              painter: SkyPainter(
                t: _hour,
                arc: plan.arc,
                hill: hill,
                hillShade: hill,
                dark: dark,
                drift: .52,
                air: back ? _drift : null,
                sunRadius: _dragging ? 35 : 31,
                showSky: back,
                showHills: !back,
                showSundial: false,
              ),
            );
          },
        ),
      ),
    );
  }

  /// "Sundial", rising letter by letter from behind the hill, then stepping
  /// aside for the sun.
  Widget _wordmark(_Plan plan) {
    const word = 'Sundial';
    final dark = Theme.of(context).brightness == Brightness.dark;
    final big = [
      68.0,
      plan.size.width * .172,
      (plan.arc.horizon - plan.inset.top) * .42,
    ].reduce(math.min);
    TextStyle style(double size) =>
        context.type.hero.copyWith(fontSize: size, letterSpacing: -size * .02);
    final wide = lineWidth(
      context,
      word,
      style(big),
      scaler: TextScaler.noScaling,
    );
    final from = Offset(
      (plan.size.width - wide) / 2,
      plan.arc.horizon - big * 1.75,
    );
    final to = Offset(plan.side, plan.inset.top + 16);
    return AnimatedBuilder(
      animation: Listenable.merge([_intro, _needle]),
      builder: (context, _) {
        final aside = _phase(.4, .72);
        final at = Offset.lerp(from, to, aside)!;
        final letters = style(lerpDouble(big, 27, aside)!)
            .copyWith(color: SkyColors.at(_hour, dark: dark).ink);
        return Positioned(
          left: at.dx,
          top: at.dy,
          child: Semantics(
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
                                _phase(
                                  .03 + i * .022,
                                  .24 + i * .022,
                                  Motion.pop,
                                )),
                      ),
                      child: Text(letter, style: letters),
                    ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }

  /// Dragging the sun does the same as tapping the roles.
  Widget _sunHandle(_Plan plan) => GestureDetector(
    behavior: HitTestBehavior.opaque,
    excludeFromSemantics: true,
    dragStartBehavior: DragStartBehavior.down,
    onHorizontalDragStart: (d) {
      setState(() => _dragging = true);
      _dragSun(d.localPosition.dx, plan);
    },
    onHorizontalDragUpdate: (d) => _dragSun(d.localPosition.dx, plan),
    onHorizontalDragEnd: (_) => _dropSun(),
    onHorizontalDragCancel: _dropSun,
  );

  List<Widget> _onTheRing(_Plan plan) => [
    Positioned.fromRect(
      rect: plan.middle,
      child: _read(1, _arriving(.56, .8, child: _Middle(_role, plan))),
    ),
    for (final role in _roles) _onRing(plan, role),
    Positioned(
      left: plan.side,
      right: plan.side,
      bottom: plan.inset.bottom + _Plan.under,
      child: _read(
        _last + 3,
        _arriving(
          .82,
          1,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              _GoOn(_role, height: plan.goOn, onTap: _signIn),
              const SizedBox(height: _Plan.gap),
              const _Note(),
            ],
          ),
        ),
      ),
    ),
  ];

  /// Has screen readers and keyboards go from the question to the roles in their
  /// order, not from left to right across the ring.
  Widget _read(int place, Widget child) => FocusTraversalOrder(
    order: NumericFocusOrder(place.toDouble()),
    child: Semantics(sortKey: OrdinalSortKey(place.toDouble()), child: child),
  );

  /// Lets something in while the sun comes up.
  Widget _arriving(double from, double to, {required Widget child}) =>
      AnimatedBuilder(
        animation: _intro,
        child: child,
        builder: (context, child) {
          final t = _phase(from, to, Motion.enter);
          return Opacity(
            opacity: t,
            child: Transform.translate(
              offset: Offset(0, 24 * (1 - t)),
              child: child,
            ),
          );
        },
      );

  Widget _onRing(_Plan plan, Role role) {
    final place = _roles.indexOf(role);
    final at = plan.ring.at(place.toDouble());
    // From both ends down to the middle.
    final order = math.min(place, _last - place);
    return Positioned.fromRect(
      rect: plan.spots[place],
      child: _read(
        place + 2,
        AnimatedBuilder(
          animation: _intro,
          builder: (context, child) => Transform.scale(
            scale: _phase(.6 + order * .06, .8 + order * .06, Motion.pop),
            alignment: const Alignment(0, -.3),
            child: child,
          ),
          child: Pressable(
            onTap: () => _pick(role, at),
            selected: role == _role,
            dip: .88,
            radius: 18,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                RoleDisc(
                  role,
                  size: plan.radius * 2,
                  picked: role == _role,
                  onHill: true,
                ),
                const SizedBox(height: _Plan.labelGap),
                Text(
                  role.label,
                  maxLines: 1,
                  softWrap: false,
                  overflow: TextOverflow.visible,
                  style: plan.labelStyle,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  /// For very large text and low windows: the same question, with the roles in
  /// a list that goes over the hill when it is scrolled.
  Widget _inAList(_Plan plan) => ClipPath(
    clipper: const _HillClip(),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Expanded(
          child: SingleChildScrollView(
            padding: EdgeInsets.fromLTRB(plan.side, 46, plan.side, 16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                _arriving(
                  .56,
                  .8,
                  child: const _Question('Who are you?', size: 44),
                ),
                const SizedBox(height: 14),
                for (final (i, role) in _roles.indexed)
                  _arriving(
                    .6 + i * .025,
                    .8 + i * .025,
                    child: _RoleRow(
                      role,
                      picked: role == _role,
                      onTap: (at) => _pick(role, _here(at)),
                    ),
                  ),
                const SizedBox(height: 18),
                _arriving(.82, 1, child: const _Note()),
              ],
            ),
          ),
        ),
        Padding(
          padding: EdgeInsets.fromLTRB(
            plan.side,
            10,
            plan.side,
            plan.inset.bottom + _Plan.under,
          ),
          child: _arriving(
            .82,
            1,
            child: _GoOn(_role, height: plan.goOn, onTap: _signIn),
          ),
        ),
      ],
    ),
  );

  Offset _here(Offset onScreen) =>
      (context.findRenderObject()! as RenderBox).globalToLocal(onScreen);

  Future<void> _signIn() async {
    final session = context.read<SessionStore>();
    final person = await askToSignIn(context, _role!);
    if (person == null || !mounted) return;
    final box = context.findRenderObject()! as RenderBox;
    SunReveal.run(
      context,
      () => session.signInAs(person.id),
      origin: Offset(box.size.width / 2, box.size.height * .4),
    );
  }
}

class _Pour {
  _Pour(this.role, this.from, this.controller);

  final Role role;
  final Offset from;
  final AnimationController controller;
}

/// Where everything stands on this size of screen, with this size of text.
class _Plan {
  /// The roles stand around the dial wherever they fit, with less sky above it
  /// if need be. In a low window, or with very large text, they stand in a list
  /// instead.
  factory _Plan(BuildContext context, Size size, List<Role> roles) {
    for (var sky = .31; sky > .2; sky -= .01) {
      final plan = _Plan._(context, size, roles, sky);
      if (plan.roomy) return plan;
    }
    return _Plan._(context, size, roles, .2);
  }

  _Plan._(BuildContext context, this.size, List<Role> roles, double sky)
    : inset = MediaQuery.paddingOf(context),
      side = PageFrame.margin(context) + 4 {
    final type = context.type;
    zoom = math
        .min(size.width / 390, (size.height - inset.vertical) / 763)
        .clamp(.8, 1.5);
    radius = 29 * zoom;
    labelStyle = type.caption.copyWith(
      color: Colors.white,
      fontSize: (13.5 * zoom).clamp(12.5, 18),
      height: 1.2,
      fontWeight: FontWeight.w600,
    );
    final names = [
      for (final role in roles) lineWidth(context, role.label, labelStyle),
    ];
    final half = math.max(radius, names.reduce(math.max) / 2);
    final label =
        labelGap +
        _height(context, roles.first.label, labelStyle, double.infinity);

    final horizon = inset.top + (size.height - inset.vertical) * sky;
    final foot = Offset(size.width / 2, horizon - 1);
    arc = SunArc(
      width: size.width,
      top: math.min(inset.top + 108, horizon - 60),
      horizon: horizon,
      inset: math.max(46, size.width / 2 - 300),
    );

    final width = size.width - 2 * side;
    goOn = _GoOn.heightIn(context, width);
    final footer =
        inset.bottom +
        under +
        _height(context, _Note.words, _Note.style(type), width) +
        gap +
        goOn;
    final low = size.height - footer - 16 * zoom - label - radius;
    final across = math.min(size.width / 2 - half - 12, 290.0);
    RoleRing ringTo(double down) => RoleRing(
      foot: foot,
      across: across,
      down: math.max(120, down),
      start:
          SkyPainter.hillEdge(size.width, foot.dx - across) +
          radius +
          14 * zoom,
      count: roles.length,
    );
    // The lowest two stand a little above the very bottom of the curve.
    final lowest = ((roles.length - 1) ~/ 2).toDouble();
    var down = low - foot.dy;
    for (var i = 0; i < 3; i++) {
      down += low - ringTo(down).at(lowest).dy;
    }
    ring = ringTo(down);
    spots = [
      for (final (i, name) in names.indexed)
        if (ring.at(i.toDouble()) case final at)
          if (math.max(radius, name / 2) + 4 case final side)
            Rect.fromLTRB(
              at.dx - side,
              at.dy - radius,
              at.dx + side,
              at.dy + radius + label,
            ),
    ];
    final free = foot.dx - ring.at(1.5).dx - half - 10;
    middle = Rect.fromLTRB(
      foot.dx - free,
      horizon + 30 * zoom,
      foot.dx + free,
      ring.at(lowest).dy - radius - RoleDialPainter.room - 4,
    );
    roomy =
        !spots.indexed.any((s) => s.$1 > 0 && s.$2.overlaps(spots[s.$1 - 1])) &&
        free > 62 &&
        middle.height >=
            [
              for (final role in roles)
                _Middle.heightOf(context, role, zoom, middle.width),
            ].reduce(math.max);
  }

  final Size size;
  final EdgeInsets inset;

  /// The margin on either side.
  final double side;

  /// How much larger or smaller than on a usual phone things are.
  late final double zoom;

  /// Of the discs.
  late final double radius;
  late final TextStyle labelStyle;
  late final SunArc arc;
  late final RoleRing ring;

  /// The room of each role on the ring: its disc with its name.
  late final List<Rect> spots;

  /// The room inside the ring.
  late final Rect middle;

  /// Whether the roles fit around the dial.
  late final bool roomy;

  /// The height of the button that goes on.
  late final double goOn;

  static const labelGap = 5.0;

  /// Between the button and the note, and under the note.
  static const gap = 12.0;
  static const under = 14.0;
}

double _height(
  BuildContext context,
  String words,
  TextStyle style,
  double width,
) {
  final painter = TextPainter(
    text: TextSpan(text: words, style: style),
    textScaler: MediaQuery.textScalerOf(context),
    textDirection: Directionality.of(context),
  )..layout(maxWidth: math.max(1, width));
  final height = painter.height;
  painter.dispose();
  return height;
}

/// The question, and once it is answered, what that role gets.
class _Middle extends StatelessWidget {
  const _Middle(this.role, this.plan);

  final Role? role;
  final _Plan plan;

  static TextStyle _name(AppType type, double zoom) =>
      type.hero.copyWith(color: Colors.white, fontSize: 42 * zoom);

  static TextStyle _blurb(AppType type, double zoom) => type.body.copyWith(
    color: Colors.white,
    fontSize: 16 * zoom.clamp(.95, 1.3),
    height: 1.4,
  );

  static double heightOf(
    BuildContext context,
    Role role,
    double zoom,
    double width,
  ) =>
      MediaQuery.textScalerOf(context).scale(42 * zoom) +
      10 * zoom +
      _height(context, role.blurb, _blurb(context.type, zoom), width);

  @override
  Widget build(BuildContext context) {
    final type = context.type;
    final role = this.role;
    return Center(
      child: _Handover(
        child: role == null
            ? _Question('Who are\nyou?', size: 52 * plan.zoom)
            : Semantics(
                key: ValueKey(role),
                liveRegion: true,
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    FittedBox(
                      fit: BoxFit.scaleDown,
                      child: Text(role.label, style: _name(type, plan.zoom)),
                    ),
                    SizedBox(height: 10 * plan.zoom),
                    EvenLines(role.blurb, style: _blurb(type, plan.zoom)),
                  ],
                ),
              ),
      ),
    );
  }
}

class _Question extends StatelessWidget {
  const _Question(this.words, {required this.size});

  final String words;
  final double size;

  @override
  Widget build(BuildContext context) => Semantics(
    header: true,
    label: words.replaceAll('\n', ' '),
    excludeSemantics: true,
    child: FittedBox(
      fit: BoxFit.scaleDown,
      child: Text(
        words,
        textAlign: TextAlign.center,
        style: context.type.hero.copyWith(color: Colors.white, fontSize: size),
      ),
    ),
  );
}

/// Lets one thing go before the next one comes, so that their words are never
/// on top of each other.
class _Handover extends StatelessWidget {
  const _Handover({required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) => AnimatedSwitcher(
    duration: context.motion(Motion.slow),
    switchInCurve: const Interval(.3, 1, curve: Motion.enter),
    switchOutCurve: const Interval(.7, 1),
    transitionBuilder: (child, t) => FadeTransition(
      opacity: t,
      child: ScaleTransition(
        scale: t.drive(Tween(begin: .88, end: 1)),
        child: child,
      ),
    ),
    child: child,
  );
}

/// A role in the list.
class _RoleRow extends StatelessWidget {
  const _RoleRow(this.role, {required this.picked, required this.onTap});

  final Role role;
  final bool picked;

  /// Called with the middle of its disc on the screen.
  final ValueChanged<Offset> onTap;

  static const _disc = 52.0;

  /// Moves the list if some of the row is not in sight.
  static void _show(BuildContext row) {
    for (final edge in [
      ScrollPositionAlignmentPolicy.keepVisibleAtEnd,
      ScrollPositionAlignmentPolicy.keepVisibleAtStart,
    ]) {
      Scrollable.ensureVisible(
        row,
        duration: row.motion(Motion.base),
        curve: Motion.enter,
        alignmentPolicy: edge,
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final type = context.type;
    return Pressable(
      onTap: () {
        final row = context.findRenderObject()! as RenderBox;
        onTap(row.localToGlobal(Offset(_disc / 2, row.size.height / 2)));
      },
      selected: picked,
      radius: 18,
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 8),
        child: Row(
          children: [
            RoleDisc(role, size: _disc, picked: picked, onHill: true),
            const SizedBox(width: 18),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  WholeWords(
                    role.label,
                    style: type.heading.copyWith(color: Colors.white),
                  ),
                  Unfold(
                    open: picked,
                    onOpened: () => _show(context),
                    child: WholeWords(
                      role.blurb,
                      style: type.small.copyWith(color: Colors.white),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Whatever has its top at the crest of the hill ends where the hill does.
class _HillClip extends CustomClipper<Path> {
  const _HillClip();

  @override
  Path getClip(Size size) => SkyPainter.frontHill(size, 0);

  @override
  bool shouldReclip(_HillClip old) => false;
}

/// The button that goes on, or how to begin while nobody has been picked.
class _GoOn extends StatelessWidget {
  const _GoOn(this.role, {required this.height, required this.onTap});

  final Role? role;
  final double height;
  final VoidCallback onTap;

  static const words = 'Continue';
  static const hint = 'Pick one. You can switch later.';

  static TextStyle _style(AppType type) =>
      type.label.copyWith(fontSize: 17.5, fontWeight: FontWeight.w700);

  static TextStyle _hintStyle(AppType type) =>
      type.body.copyWith(color: Colors.white);

  /// The same for both, so that nothing moves when one takes the other's place.
  static double heightIn(BuildContext context, double width) => [
    56.0,
    _height(context, words, _style(context.type), width) + 28,
    _height(context, hint, _hintStyle(context.type), width),
  ].reduce(math.max);

  @override
  Widget build(BuildContext context) {
    final role = this.role;
    final type = context.type;
    return SizedBox(
      height: height,
      child: _Handover(
        child: role == null
            ? Center(child: EvenLines(hint, style: _hintStyle(type)))
            : Pressable(
                key: const ValueKey(words),
                onTap: onTap,
                radius: 18,
                label: '$words as ${role.label}',
                excludeChildSemantics: true,
                child: Container(
                  height: height,
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(18),
                  ),
                  child: AnimatedDefaultTextStyle(
                    duration: context.motion(Motion.slow),
                    style: _style(type).copyWith(
                      color: Palette.of(
                        role,
                        Theme.of(context).brightness,
                      ).hill,
                    ),
                    child: const Text(words),
                  ),
                ),
              ),
      ),
    );
  }
}

class _Note extends StatelessWidget {
  const _Note();

  static const words = 'A demo school. Changes stay on this phone.';

  static TextStyle style(AppType type) =>
      type.caption.copyWith(color: Colors.white);

  @override
  Widget build(BuildContext context) =>
      EvenLines(words, style: style(context.type));
}
