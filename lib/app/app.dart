import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../core/core.dart';
import '../data/data.dart';
import '../data/storage.dart';
import '../features/account/welcome.dart';
import 'nav.dart';
import 'on_time.dart';
import 'pages.dart';
import 'shell.dart';
import 'sun_reveal.dart';

/// Things only the app as a whole can do.
class AppControls {
  const AppControls({required this.resetDemo});

  /// Puts the demo school back to how it started.
  final Future<void> Function() resetDemo;
}

class SundialApp extends StatefulWidget {
  const SundialApp({super.key, required this.school, this.storage});

  final School school;

  /// Null in tests, where nothing is saved.
  final SchoolStorage? storage;

  @override
  State<SundialApp> createState() => _SundialAppState();
}

class _SundialAppState extends State<SundialApp> {
  late School _school = widget.school;

  late final _lifecycle = AppLifecycleListener(
    onHide: _rest,
    onShow: _wake,
    onDetach: () => unawaited(widget.storage?.flush()),
  );

  @override
  void initState() {
    super.initState();
    _lifecycle;
  }

  @override
  void dispose() {
    _lifecycle.dispose();
    super.dispose();
  }

  late DateTime _lastSeen = _school.clock.today;

  void _rest() {
    _lastSeen = _school.clock.today;
    _school.clock.rest();
    unawaited(widget.storage?.flush());
  }

  /// Phones keep the app for days. If it comes back on another day and nothing
  /// was changed, the demo school is built again around today.
  void _wake() {
    _school.clock.wake();
    if (_school.session.changedDemo) return;
    if (_school.clock.today != _lastSeen) unawaited(_resetDemo());
  }

  Future<void> _resetDemo() async {
    final old = _school.session;
    await widget.storage?.clear();
    _school.clock.startOver();
    final fresh = School.demo(_school.clock);
    if (old.isSignedIn) fresh.session.signInAs(old.me.id);
    fresh.session
      ..setAppearance(old.appearance)
      ..setHaptics(on: old.haptics)
      ..setReduceMotion(on: old.reduceMotion)
      ..learnSun();
    if (mounted) setState(() => _school = fresh);
    await widget.storage?.watch(fresh);
  }

  @override
  Widget build(BuildContext context) => SunReveal(
    // Out here it lasts from one person's app to the next.
    child: TapGuard(
      child: MultiProvider(
        // A reset swaps the whole school, so nothing may hold on to the old one.
        key: ObjectKey(_school),
        providers: [
          ..._school.providers,
          Provider.value(value: appPages),
          Provider.value(value: AppControls(resetDemo: _resetDemo)),
        ],
        child: const NewDay(child: _Themed()),
      ),
    ),
  );
}

class _Themed extends StatelessWidget {
  const _Themed();

  @override
  Widget build(BuildContext context) {
    final session = context.watch<SessionStore>();
    // Someone who is marked as left is signed out on the spot.
    context.select(
      (DirectoryStore d) =>
          session.isSignedIn && d.person(session.me.id).active,
    );
    final me = session.isSignedIn ? session.me : null;
    final role = me?.role ?? Role.student;
    // A new person starts with a clean navigator and their own colours.
    return ChangeNotifierProvider(
      key: ValueKey(me?.id),
      create: (_) => CurrentTab(),
      child: MaterialApp(
        title: 'Sundial',
        debugShowCheckedModeBanner: false,
        theme: buildTheme(role, Brightness.light),
        darkTheme: buildTheme(role, Brightness.dark),
        themeMode: switch (session.appearance) {
          Appearance.system => ThemeMode.system,
          Appearance.light => ThemeMode.light,
          Appearance.dark => ThemeMode.dark,
        },
        // SunReveal handles the change.
        themeAnimationDuration: Duration.zero,
        builder: (context, child) {
          final media = MediaQuery.of(context);
          return MediaQuery(
            data: media.copyWith(
              // Android says "remove animations", iPhones "reduce motion".
              disableAnimations:
                  media.disableAnimations ||
                  media.reduceMotion ||
                  session.reduceMotion,
              // What is wrong in a form is read out as it comes up on every
              // phone. On iPhones, Flutter leaves that to its own forms.
              supportsAnnounce: false,
            ),
            // Things that fly above the pages have no Material around them, so
            // this is where their text gets its style.
            child: DefaultTextStyle(
              style: context.type.body,
              child: Awake(child: ToastHost(child: child!)),
            ),
          );
        },
        home: me == null ? const WelcomePage() : const RoleShell(),
      ),
    );
  }
}
