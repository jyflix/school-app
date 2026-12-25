import 'dart:math' as math;
import 'dart:ui' show lerpDouble;

import 'package:flutter/gestures.dart';
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../app/people.dart';
import '../../app/sun_reveal.dart';
import '../../core/core.dart';
import '../../data/data.dart';

/// The first screen. Night turns to morning, the name rises from behind the
/// hill, and then each role gets its own hour of the day: swipe, or drag the
/// sun, to find yours.
class WelcomePage extends StatefulWidget {
  const WelcomePage({super.key});

  /// Where the sun stands for each role.
  static const hours = [.1, .24, .38, .52, .66, .8, .9, 1.02];

  @override
  State<WelcomePage> createState() => _WelcomePageState();
}

class _WelcomePageState extends State<WelcomePage>
    with TickerProviderStateMixin {
  static bool _seen = false;

  late final _intro = AnimationController(
    vsync: this,
    duration: Duration(milliseconds: _seen ? 1300 : 3400),
  );
  late final _drift = AnimationController(
    vsync: this,
    duration: const Duration(seconds: 90),
  );
  final _pages = PageController();
  bool _dragging = false;
  int _nearest = 0;

  double get _page => _pages.hasClients && _pages.position.haveDimensions
      ? (_pages.page ?? 0).clamp(0, Role.values.length - 1).toDouble()
      : 0;

  Role get _role => Role.values[_nearest];

  @override
  void initState() {
    super.initState();
    _pages.addListener(() {
      final now = _page.round();
      if (now == _nearest) return;
      Haptic.tick(context);
      setState(() => _nearest = now);
    });
  }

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
    _intro.dispose();
    _drift.dispose();
    _pages.dispose();
    super.dispose();
  }

  static double _hourFor(double page) {
    final i = page.floor().clamp(0, WelcomePage.hours.length - 2);
    return lerpDouble(
      WelcomePage.hours[i],
      WelcomePage.hours[i + 1],
      page - i,
    )!;
  }

  static double _pageFor(double hour) {
    const hours = WelcomePage.hours;
    if (hour <= hours.first) return 0;
    for (var i = 0; i < hours.length - 1; i++) {
      if (hour <= hours[i + 1]) {
        return i + (hour - hours[i]) / (hours[i + 1] - hours[i]);
      }
    }
    return hours.length - 1;
  }

  double _phase(
    double from,
    double to, [
    Curve curve = Curves.easeInOutCubic,
  ]) => curve.transform(((_intro.value - from) / (to - from)).clamp(0.0, 1.0));

  void _dragSun(double x, SunArc arc, double width) =>
      _pages.jumpTo(_pageFor(arc.positionFor(x)) * width);

  void _dropSun() {
    setState(() => _dragging = false);
    _pages.animateToPage(
      _nearest,
      duration: context.motion(Motion.slow) + const Duration(milliseconds: 1),
      curve: Motion.enter,
    );
  }

  @override
  Widget build(BuildContext context) {
    final media = MediaQuery.of(context);
    final brightness = Theme.of(context).brightness;
    final looks = [for (final r in Role.values) Palette.of(r, brightness)];
    return LayoutBuilder(
      builder: (context, box) {
        final size = box.biggest;
        final top = media.padding.top;
        final words = _HillWords.fit(
          context,
          width: size.width - 2 * _side(context),
          room: size.height - _skyAtLeast(size) - media.padding.bottom,
        );
        final double horizon =
            (size.height - words.height - media.padding.bottom).clamp(
              _skyAtLeast(size),
              size.height * .56,
            );
        final arc = SunArc(
          width: size.width,
          top: math.min(top + 108, horizon - 70),
          horizon: horizon,
          inset: math.max(46, size.width / 2 - 300),
        );
        return AnimatedBuilder(
          animation: Listenable.merge([_intro, _pages]),
          builder: (context, _) {
            final page = _page;
            final i = page.floor().clamp(0, looks.length - 2);
            Color blend(Color Function(Palette) pick) =>
                Color.lerp(pick(looks[i]), pick(looks[i + 1]), page - i)!;
            final hill = blend((p) => p.hill);
            final shade = blend((p) => p.hillShade);
            final t = lerpDouble(-.22, _hourFor(page), _phase(.26, .78))!;
            final sky = SkyColors.at(t, dark: brightness == Brightness.dark);
            final ready = _phase(.7, 1, Motion.enter);

            Widget scene({required bool back}) => Positioned.fill(
              child: IgnorePointer(
                child: RepaintBoundary(
                  child: CustomPaint(
                    foregroundPainter: back
                        ? _StopsPainter(arc, page, sky.ink, ready)
                        : null,
                    painter: SkyPainter(
                      t: t,
                      arc: arc,
                      hill: hill,
                      hillShade: shade,
                      dark: brightness == Brightness.dark,
                      drift: .52,
                      air: back ? _drift : null,
                      sunRadius: _dragging ? 35 : 31,
                      showSky: back,
                      showHills: !back,
                    ),
                  ),
                ),
              ),
            );

            return AnnotatedRegion<SystemUiOverlayStyle>(
              value: overlayFor(
                sky.brightness,
              ).copyWith(systemNavigationBarIconBrightness: Brightness.light),
              child: Material(
                color: hill,
                child: Stack(
                  children: [
                    scene(back: true),
                    _wordmark(context, size, top, horizon, sky.ink),
                    scene(back: false),
                    Positioned(
                      left: 0,
                      right: 0,
                      top: top + 56,
                      height: math.max(0, horizon - top - 40),
                      child: _sunHandle(arc, size.width),
                    ),
                    Positioned(
                      left: 0,
                      right: 0,
                      top: horizon + _HillWords.above,
                      bottom: 0,
                      child: Opacity(
                        opacity: ready,
                        child: Transform.translate(
                          offset: Offset(0, 40 * (1 - ready)),
                          child: MediaQuery(
                            data: media.copyWith(textScaler: words.scaler),
                            child: _onTheHill(context, hill, words),
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            );
          },
        );
      },
    );
  }

  /// "Sundial", rising letter by letter from behind the hill, then stepping
  /// aside for the sun.
  Widget _wordmark(
    BuildContext context,
    Size size,
    double top,
    double horizon,
    Color ink,
  ) {
    const word = 'Sundial';
    final aside = _phase(.42, .74);
    final big = math.min(68.0, size.width * .172);
    final fontSize = lerpDouble(big, 27, aside)!;
    final style = context.type.hero.copyWith(
      fontSize: fontSize,
      letterSpacing: -fontSize * .02,
      color: ink,
    );
    final painter = TextPainter(
      text: TextSpan(text: word, style: style),
      textDirection: TextDirection.ltr,
    )..layout();
    final from = Offset((size.width - painter.width) / 2, horizon - big * 1.75);
    final to = Offset(PageFrame.margin(context) + 4, top + 16);
    painter.dispose();
    final at = Offset.lerp(from, to, aside)!;
    return Positioned(
      left: at.dx,
      top: at.dy,
      child: Semantics(
        header: true,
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
                            _phase(.03 + i * .022, .24 + i * .022, Motion.pop)),
                  ),
                  child: Text(letter, style: style),
                ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _sunHandle(SunArc arc, double width) => Semantics(
    slider: true,
    label: 'Choose a role',
    value: _role.label,
    increasedValue: 'Next role',
    decreasedValue: 'Previous role',
    onIncrease: () => _go(_nearest + 1),
    onDecrease: () => _go(_nearest - 1),
    child: GestureDetector(
      behavior: HitTestBehavior.opaque,
      dragStartBehavior: DragStartBehavior.down,
      onTapUp: (d) =>
          _go(_pageFor(arc.positionFor(d.localPosition.dx)).round()),
      onHorizontalDragStart: (d) {
        setState(() => _dragging = true);
        _dragSun(d.localPosition.dx, arc, width);
      },
      onHorizontalDragUpdate: (d) => _dragSun(d.localPosition.dx, arc, width),
      onHorizontalDragEnd: (_) => _dropSun(),
      onHorizontalDragCancel: () {
        if (_dragging) _dropSun();
      },
    ),
  );

  void _go(int index) => _pages.animateToPage(
    index.clamp(0, Role.values.length - 1),
    duration: context.motion(Motion.scene) + const Duration(milliseconds: 1),
    curve: Motion.move,
  );

  static double _side(BuildContext context) => PageFrame.margin(context) + 4;

  /// Enough sky for the sun to stand clear of the name.
  static double _skyAtLeast(Size size) => math.min(size.height * .3, 230);

  Widget _onTheHill(BuildContext context, Color hill, _HillWords words) {
    final type = context.type;
    final side = _side(context);
    return SafeArea(
      top: false,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Expanded(
            child: PageView(
              controller: _pages,
              children: [
                for (final role in Role.values)
                  _RolePanel(
                    role,
                    page: () => _page,
                    showPerson: words.showPerson,
                  ),
              ],
            ),
          ),
          Padding(
            padding: EdgeInsets.fromLTRB(side, 12, side, 0),
            child: Pressable(
              onTap: _signIn,
              radius: 18,
              label: 'Continue as ${_role.label}',
              excludeChildSemantics: true,
              child: Container(
                constraints: const BoxConstraints(minHeight: 58),
                alignment: Alignment.center,
                padding: const EdgeInsets.symmetric(vertical: 14),
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(18),
                ),
                child: Text(
                  _HillWords.go,
                  style: _HillWords.goStyle(type).copyWith(color: hill),
                ),
              ),
            ),
          ),
          Padding(
            padding: EdgeInsets.fromLTRB(side, 12, side, 14),
            child: Text(
              _HillWords.note,
              textAlign: TextAlign.center,
              style: type.caption.copyWith(color: Colors.white),
            ),
          ),
        ],
      ),
    );
  }

  Future<void> _signIn() async {
    final role = _role;
    final brightness = Theme.of(context).brightness;
    final session = context.read<SessionStore>();
    final person = await showSheet<Person>(
      context,
      theme: buildTheme(role, brightness),
      title: 'Sign in',
      builder: (_) => _SignInForm(role: role),
    );
    if (person == null || !mounted) return;
    final box = context.findRenderObject()! as RenderBox;
    SunReveal.run(
      context,
      () => session.signInAs(person.id),
      origin: Offset(box.size.width / 2, box.size.height * .4),
    );
  }
}

/// How the words on the hill fit this phone. They come first and the sky takes
/// the rest, so that nobody meets the app through a cut-off line.
class _HillWords {
  const _HillWords({
    required this.height,
    required this.scaler,
    required this.showPerson,
  });

  /// As large as the phone asks for if there is room. If not, the person goes
  /// first, whose name also comes with the next step, and then some of the size.
  factory _HillWords.fit(
    BuildContext context, {
    required double width,
    required double room,
  }) {
    final own = MediaQuery.textScalerOf(context);
    _HillWords at(TextScaler scaler, {required bool person}) => _HillWords(
      height: _measure(context, width, scaler, person: person),
      scaler: scaler,
      showPerson: person,
    );
    var words = at(own, person: true);
    if (words.height <= room) return words;
    words = at(own, person: false);
    for (
      var scale = own.scale(16) / 16 - .05;
      words.height > room && scale > .95;
      scale -= .05
    ) {
      words = at(TextScaler.linear(scale), person: false);
    }
    return words;
  }

  /// From the edge of the hill to the bottom of the screen.
  final double height;
  final TextScaler scaler;
  final bool showPerson;

  static const above = 30.0;
  static const intro = 'Look around as';
  static const go = 'Continue';
  static const note = 'A demo school. What you change stays on this phone.';

  static TextStyle introStyle(AppType type) =>
      type.label.copyWith(color: Colors.white, fontSize: 15);
  static TextStyle roleStyle(AppType type) =>
      type.hero.copyWith(color: Colors.white, fontSize: 50);
  static TextStyle goStyle(AppType type) =>
      type.label.copyWith(fontSize: 17.5, fontWeight: FontWeight.w700);

  static double _measure(
    BuildContext context,
    double width,
    TextScaler scaler, {
    required bool person,
  }) {
    final type = context.type;
    Size text(String words, TextStyle style, {double max = double.infinity}) {
      final painter = TextPainter(
        text: TextSpan(text: words, style: style),
        textScaler: scaler,
        textDirection: Directionality.of(context),
      )..layout(maxWidth: max);
      final size = painter.size;
      painter.dispose();
      return size;
    }

    var tallest = 0.0;
    for (final role in Role.values) {
      final name = text(role.label, roleStyle(type));
      final shrunk = name.height * math.min(1, width / name.width);
      final blurb = text(role.blurb, type.body, max: width).height;
      tallest = math.max(tallest, shrunk + blurb);
    }
    final who = person
        ? 20 +
              math.max(
                42,
                text('Ag', type.row).height + text('Ag', type.small).height,
              )
        : 0;
    return above +
        text(intro, introStyle(type)).height +
        4 +
        tallest +
        10 +
        who +
        12 +
        math.max(58, text(go, goStyle(type)).height + 28) +
        12 +
        text(note, type.caption, max: width).height +
        14 +
        // Rounding.
        1;
  }
}

/// One role's words. They trail the swipe at different speeds.
class _RolePanel extends StatelessWidget {
  const _RolePanel(this.role, {required this.page, required this.showPerson});

  final Role role;
  final double Function() page;
  final bool showPerson;

  @override
  Widget build(BuildContext context) {
    final type = context.type;
    final person = demoAccount(context.read<DirectoryStore>(), role);
    final away = context.calm ? 0.0 : role.index - page();
    Widget drift(double by, Widget child) =>
        Transform.translate(offset: Offset(away * by, 0), child: child);
    return SingleChildScrollView(
      padding: EdgeInsets.symmetric(
        horizontal: _WelcomePageState._side(context),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(_HillWords.intro, style: _HillWords.introStyle(type)),
          const SizedBox(height: 4),
          drift(
            60,
            FittedBox(
              fit: BoxFit.scaleDown,
              child: Text(role.label, style: _HillWords.roleStyle(type)),
            ),
          ),
          const SizedBox(height: 10),
          drift(
            110,
            Text(role.blurb, style: type.body.copyWith(color: Colors.white)),
          ),
          if (showPerson) ...[
            const SizedBox(height: 20),
            drift(
              170,
              Row(
                children: [
                  Avatar(person, size: 42),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          person.name,
                          style: type.row.copyWith(color: Colors.white),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                        Text(
                          describe(context, person),
                          style: type.small.copyWith(color: Colors.white),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ],
        ],
      ),
    );
  }
}

/// One dot per role along the sun's path.
class _StopsPainter extends CustomPainter {
  const _StopsPainter(this.arc, this.page, this.ink, this.opacity);

  final SunArc arc;
  final double page;
  final Color ink;
  final double opacity;

  @override
  void paint(Canvas canvas, Size size) {
    if (opacity == 0) return;
    for (final (i, hour) in WelcomePage.hours.indexed) {
      final near = (1 - (page - i).abs()).clamp(0.0, 1.0);
      if (near > .7) continue;
      canvas.drawCircle(
        arc.at(hour),
        4,
        Paint()..color = ink.withValues(alpha: (i < page ? .7 : .34) * opacity),
      );
    }
  }

  @override
  bool shouldRepaint(_StopsPainter old) =>
      old.page != page ||
      old.opacity != opacity ||
      old.ink != ink ||
      old.arc != arc;
}

class _SignInForm extends StatefulWidget {
  const _SignInForm({required this.role});

  final Role role;

  @override
  State<_SignInForm> createState() => _SignInFormState();
}

class _SignInFormState extends State<_SignInForm> {
  late final _email = TextEditingController(
    text: demoAccount(context.read<DirectoryStore>(), widget.role).email,
  );
  final _password = TextEditingController(text: SessionStore.demoPassword);
  bool _hidden = true;
  String? _emailProblem;
  String? _passwordProblem;
  int _refused = 0;

  @override
  void dispose() {
    _email.dispose();
    _password.dispose();
    super.dispose();
  }

  void _submit() {
    final result = context.read<SessionStore>().check(
      _email.text,
      _password.text,
    );
    if (result.person case final person?) {
      TextInput.finishAutofillContext();
      Haptic.success(context);
      Navigator.pop(context, person);
      return;
    }
    Haptic.warn(context);
    final aboutEmail = result.problem!.contains('email');
    setState(() {
      _refused++;
      _emailProblem = aboutEmail ? result.problem : null;
      _passwordProblem = aboutEmail
          ? null
          : '${result.problem}. In this demo it is '
                '"${SessionStore.demoPassword}".';
    });
  }

  @override
  Widget build(BuildContext context) => Shake(
    trigger: _refused,
    child: AutofillGroup(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          AppField(
            label: 'Email',
            controller: _email,
            error: _emailProblem,
            keyboard: TextInputType.emailAddress,
            capitalization: TextCapitalization.none,
            autofillHints: const [AutofillHints.username],
          ),
          const SizedBox(height: 16),
          AppField(
            label: 'Password',
            controller: _password,
            error: _passwordProblem,
            help: 'Filled in for you. Every demo account uses the same one.',
            obscure: _hidden,
            capitalization: TextCapitalization.none,
            autofillHints: const [AutofillHints.password],
            action: TextInputAction.done,
            onSubmitted: (_) => _submit(),
            trailing: IconButton(
              tooltip: _hidden ? 'Show password' : 'Hide password',
              icon: Icon(
                _hidden
                    ? Symbols.visibility_rounded
                    : Symbols.visibility_off_rounded,
                color: context.colors.inkFaint,
              ),
              onPressed: () => setState(() => _hidden = !_hidden),
            ),
          ),
          const SizedBox(height: 22),
          AppButton('Sign in', wide: true, onPressed: _submit),
        ],
      ),
    ),
  );
}
