import 'dart:math' as math;
import 'dart:ui' show lerpDouble;

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../core/core.dart';
import '../../data/data.dart';
import 'focus_hill.dart';
import 'focus_timer.dart';
import 'focus_week.dart';

/// Studying by a sunset. The sun starts high, reaches the hills exactly when the
/// time is up, and then the stars come out.
class FocusPage extends StatefulWidget {
  const FocusPage({super.key});

  @override
  State<FocusPage> createState() => _FocusPageState();
}

class _FocusPageState extends State<FocusPage> with TickerProviderStateMixin {
  /// Looks at the clock on every frame of a session. It must go on when
  /// animations are off, because the time does.
  late final _frames = AnimationController(
    vsync: this,
    duration: const Duration(seconds: 90),
    animationBehavior: AnimationBehavior.preserve,
  )..addListener(_look);

  /// Where the clouds have drifted to, from 0 to 1 and round again. They hold
  /// still while the phone lies untouched.
  double _clouds = 0;
  double _lastFrame = 0;
  bool _drifting = true;

  /// Takes the sun where it has to go when it is not keeping time: down into
  /// the night, back up, or round to a new morning.
  late final _glide = AnimationController(vsync: this, value: 1);
  double _glideFrom = _noon;
  double _glideTo = _noon;

  /// Changes whenever the scene should be painted again.
  final _scene = ValueNotifier(0);
  final _secondsLeft = ValueNotifier(25 * 60);

  FocusStage _stage = FocusStage.choosing;
  int _minutes = 25;
  String? _subjectId;
  late FocusTimer _timer;

  /// The session that was just kept.
  SavedSession? _saved;

  static const _noon = .5;
  static const _night = 1.24;

  /// The morning after [_night]: the moon stands in the same place, so going
  /// from one to the other cannot be seen.
  static const _dawn = _night - 1.645;

  /// Sessions shorter than this are not worth keeping.
  static const _worthKeeping = 5;

  /// Where the sun is on its way across the day.
  double get _t => switch (_stage) {
    FocusStage.running || FocusStage.paused => sunAt(_timer.share),
    _ => lerpDouble(
      _glideFrom,
      _glideTo,
      Curves.easeInOutCubic.transform(_glide.value),
    )!,
  };

  @override
  void initState() {
    super.initState();
    _timer = _newTimer();
    _glide.addListener(() => _scene.value++);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _drifting = !context.calm && Awake.of(context);
    _keepFrames();
  }

  /// Runs the frames only while something needs them, to spare the battery.
  void _keepFrames() {
    final needed = _drifting || _stage == FocusStage.running;
    if (needed == _frames.isAnimating) return;
    _lastFrame = _frames.value;
    needed ? _frames.repeat() : _frames.stop();
  }

  void _setStage(FocusStage stage) {
    _stage = stage;
    _keepFrames();
  }

  @override
  void dispose() {
    _frames.dispose();
    _glide.dispose();
    _scene.dispose();
    _secondsLeft.dispose();
    super.dispose();
  }

  FocusTimer _newTimer() =>
      FocusTimer(context.read<SchoolClock>(), Duration(minutes: _minutes));

  int _lastStep = 0;

  /// Runs every frame, but only repaints as often as anything can be seen to
  /// move: this page stays open for up to 45 minutes.
  void _look() {
    final left = _timer.left;
    if (_stage == FocusStage.running && left == Duration.zero) {
      return _end(_timer.length.inMinutes);
    }
    final seconds = (left.inMilliseconds / 1000).ceil();
    final changed = seconds != _secondsLeft.value;
    if (changed) _secondsLeft.value = seconds;
    if (_drifting) _clouds = (_clouds + (_frames.value - _lastFrame) % 1) % 1;
    _lastFrame = _frames.value;
    final step = (_clouds * 90 * 20).floor();
    if (changed || step != _lastStep) {
      _lastStep = step;
      _scene.value++;
    }
  }

  void _moveSun(double from, double to, Duration duration) {
    _glideFrom = from;
    _glideTo = to;
    _glide.duration = duration;
    context.calm ? _glide.value = 1 : _glide.forward(from: 0);
    _scene.value++;
  }

  void _choose(int minutes) => setState(() {
    _minutes = minutes;
    _timer = _newTimer();
    _secondsLeft.value = minutes * 60;
  });

  void _start() {
    Haptic.success(context);
    _glide.stop();
    _timer
      ..pause()
      ..start();
    setState(() => _setStage(FocusStage.running));
  }

  void _pause() {
    _timer.pause();
    setState(() => _setStage(FocusStage.paused));
  }

  void _resume() {
    _timer.start();
    setState(() => _setStage(FocusStage.running));
  }

  /// Saves the session once and lets the stars out.
  void _end(int minutes) {
    if (_stage == FocusStage.done) return;
    final from = _t;
    _timer.pause();
    context.read<LearningStore>().logFocus(
      context.read<SessionStore>().focusStudent.id,
      minutes,
      finishedAt: _timer.stoppedAt,
      subjectId: _subjectId,
    );
    Haptic.success(context);
    setState(() {
      _saved = (minutes: minutes, at: _timer.stoppedAt);
      _setStage(FocusStage.done);
    });
    _moveSun(from, _night, const Duration(milliseconds: 3600));
  }

  void _drop() {
    final from = _t;
    setState(() {
      _setStage(FocusStage.choosing);
      _timer = _newTimer();
      _secondsLeft.value = _minutes * 60;
    });
    _moveSun(from, _noon, const Duration(milliseconds: 1100));
  }

  /// A new day: the moon sets, the sun rises and climbs back up.
  void _again() {
    setState(() {
      _setStage(FocusStage.choosing);
      _timer = _newTimer();
      _secondsLeft.value = _minutes * 60;
    });
    _moveSun(_dawn, _noon, const Duration(milliseconds: 2600));
  }

  /// Asks before a session is cut short. The sun waits meanwhile. True when the
  /// session is over.
  Future<bool> _stop() async {
    final wasRunning = _timer.isRunning;
    _timer.pause();
    setState(() => _setStage(FocusStage.paused));
    final done = _timer.minutesDone;
    final answer = done < _worthKeeping
        ? await confirm(
                context,
                title: 'Stop now?',
                message: 'Sessions under $_worthKeeping minutes are not kept.',
                action: 'Stop',
                cancel: 'Carry on',
              )
              ? StopAnswer.drop
              : StopAnswer.carryOn
        : await askToKeep(context, done);
    if (!mounted) return false;
    switch (answer) {
      case StopAnswer.keep:
        _end(done);
      case StopAnswer.drop:
        _drop();
      case StopAnswer.carryOn || null:
        if (wasRunning) _resume();
        return false;
    }
    return true;
  }

  @override
  Widget build(BuildContext context) {
    final p = context.colors;
    final inset = MediaQuery.paddingOf(context);
    final text = MediaQuery.textScalerOf(context).scale(16) / 16;
    final studying =
        _stage == FocusStage.running || _stage == FocusStage.paused;
    return PopScope(
      canPop: !studying,
      onPopInvokedWithResult: (popped, _) async {
        if (popped || !await _stop() || !context.mounted) return;
        if (_saved case final s? when _stage == FocusStage.done) {
          final day = context.fmt.dayInline(s.at);
          Toast.show(context, '${Fmt.minutes(s.minutes)} added to $day');
        }
        Navigator.pop(context);
      },
      child: Scaffold(
        backgroundColor: p.hill,
        // Nobody types here. A keyboard belongs to a page on top of this one.
        resizeToAvoidBottomInset: false,
        body: LayoutBuilder(
          builder: (context, box) {
            final size = box.biggest;
            final top = inset.top;
            // Large text needs more of the hill and leaves less sky.
            final need = 372 * math.min(text, 1.5);
            final double horizon = (size.height - need - inset.bottom).clamp(
              math.min<double>(size.height * .3, 250),
              size.height * .56,
            );
            final arc = SunArc(
              width: size.width,
              top: math.min(top + 92, horizon - 80),
              horizon: horizon,
              inset: math.max(44, size.width / 2 - 300),
            );
            return ListenableBuilder(
              listenable: _scene,
              child: Positioned(
                left: 0,
                right: 0,
                top: horizon + 30,
                bottom: 0,
                child: FocusHill(
                  stage: _stage,
                  minutes: _minutes,
                  subjectId: _subjectId,
                  secondsLeft: _secondsLeft,
                  endsAt: () => _timer.endsAt,
                  saved: _saved,
                  onMinutes: _choose,
                  onSubject: (id) => setState(() => _subjectId = id),
                  onStart: _start,
                  onPause: _pause,
                  onResume: _resume,
                  onStop: _stop,
                  onAgain: _again,
                ),
              ),
              builder: (context, hill) {
                final t = _t;
                final sky = SkyColors.at(t, dark: p.isDark);
                return AnnotatedRegion<SystemUiOverlayStyle>(
                  value: overlayFor(sky.brightness).copyWith(
                    systemNavigationBarIconBrightness: Brightness.light,
                  ),
                  child: Stack(
                    children: [
                      Positioned.fill(
                        child: RepaintBoundary(
                          child: CustomPaint(
                            painter: SkyPainter(
                              t: t,
                              arc: arc,
                              hill: p.hill,
                              hillShade: p.hillShade,
                              dark: p.isDark,
                              breath: (_clouds * 15) % 1,
                              drift: (_clouds + .3) % 1,
                              sunRadius: 34,
                              // Its shadow would fall across the time left.
                              showSundial: false,
                            ),
                          ),
                        ),
                      ),
                      _bar(top, sky.ink, studying),
                      hill!,
                    ],
                  ),
                );
              },
            );
          },
        ),
      ),
    );
  }

  Widget _bar(double top, Color ink, bool studying) => Positioned(
    top: top + 5,
    left: 6,
    right: 8,
    child: Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        RoundButton(
          icon: Symbols.arrow_back_rounded,
          label: 'Back',
          color: ink,
          onTap: () => Navigator.maybePop(context),
        ),
        AnimatedOpacity(
          duration: context.motion(Motion.base),
          opacity: studying ? 0 : 1,
          child: IgnorePointer(
            ignoring: studying,
            child: ExcludeSemantics(
              excluding: studying,
              child: RoundButton(
                icon: Symbols.bar_chart_rounded,
                label: 'Your focus time',
                color: ink,
                onTap: () => showFocusHistory(
                  context,
                  context.read<SessionStore>().focusStudent.id,
                ),
              ),
            ),
          ),
        ),
      ],
    ),
  );
}
