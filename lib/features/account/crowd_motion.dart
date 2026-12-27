import 'dart:math' as math;

import 'package:flutter/scheduler.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/core.dart';
import 'crowd_plan.dart';
import 'spring.dart';

/// How one person in the crowd moves. Heights are in [CrowdFit.unit]s.
class Mover {
  /// How far they stand up from behind their hill.
  final lift = Spring(_hidden, stiffness: 360, damping: 23, fine: .05);

  /// How much of them has come up, from 0 to 1. Their name comes with them.
  final shown = ValueNotifier(0.0);

  /// How far they lean to the right, in degrees.
  final lean = Spring(0, stiffness: 210, damping: 17, fine: .02);
  final _raise = Spring(0, stiffness: 230, damping: 19, fine: .003);
  final _lookX = Spring(0, stiffness: 420, damping: 36, fine: .004);
  final _lookY = Spring(0, stiffness: 420, damping: 36, fine: .004);
  double _act = 1;
  bool _again = false;
  double _blink = 0;

  /// Where they look when nothing asks for their attention.
  Offset _glance = Offset.zero;

  /// How long until they show themselves, in seconds.
  double _wait = 0;

  static const _hidden = -104.0;

  /// How long they take over what they do when they are picked, in seconds.
  static const _acting = .95;

  bool get isHidden => lift.value < _hidden + 1;

  Pose get pose => Pose(
    look: Offset(_lookX.value, _lookY.value),
    blink: _blink,
    raise: _raise.value,
    act: _act,
  );

  late final _springs = [lift, lean, _raise, _lookX, _lookY];

  /// Does what they do from the start. If they are in the middle of it, they
  /// hurry to the end first.
  void _perform() => _act == 1 ? _act = 0 : _again = true;

  bool get _still => _act == 1 && _springs.every((s) => s.still);

  /// A little earlier than they stand, so that a nod does not dim it.
  void _show() =>
      shown.value = ((1 - lift.value / _hidden) * 1.25).clamp(0.0, 1.0);

  void _step(double seconds) {
    if (_wait > 0) {
      _wait -= seconds;
      if (_wait > 0) return;
    }
    for (final spring in _springs) {
      spring.step(seconds);
    }
    _show();
    _act = math.min(1, _act + seconds / _acting * (_again ? 4 : 1));
    if (_act == 1 && _again) {
      _act = 0;
      _again = false;
    }
  }

  void _jump() {
    for (final spring in _springs) {
      spring.jump();
    }
    _show();
    _wait = _blink = 0;
    _act = 1;
    _again = false;
  }
}

/// The colour of one person, running out over the land from where they stand.
class Flood {
  Flood(this.person, this.from);

  final int person;
  final Offset from;

  /// From 0 to 1, when it has reached every corner.
  double t = 0;

  static const _seconds = .62;
}

/// The sun that somebody had behind them, on its way down while it comes up
/// behind somebody else on another hill. It cannot go there in one piece: it
/// would be in front of one hill and behind the next.
class Sunset {
  Sunset(this.hill, this.x, this._height, double speed)
    : _speed = math.min(0, speed);

  final int hill;
  final double x;
  double _height;
  double _speed;

  static const _gravity = 9000.0;

  bool get _over => _height <= CrowdMotion._outOfSight;

  void _step(double seconds) {
    _speed -= _gravity * seconds;
    _height += _speed * seconds;
  }
}

/// Everything that moves in a crowd: who is up, who is picked, where the sun
/// stands and where everybody looks.
///
/// All of it hangs on springs instead of running along a timeline, so the next
/// tap can come at any moment and nothing jumps. Painters listen to it, and no
/// widget is built for a frame.
class CrowdMotion extends ChangeNotifier {
  /// Everybody has an hour of the day of their own in [hours]. Until somebody
  /// is picked it is [dawn].
  CrowdMotion({
    required TickerProvider vsync,
    required this.hours,
    this.dawn = 0,
  }) : people = [for (var i = 0; i < hours.length; i++) Mover()] {
    _ticker = vsync.createTicker(_tick);
  }

  final List<double> hours;
  final double dawn;
  final List<Mover> people;
  late final Ticker _ticker;
  Duration _last = Duration.zero;

  /// Goes up when somebody blinks, which is nothing to the sky and the land.
  final blinks = ValueNotifier(0);

  /// For someone who asked for less movement everything is where it is going at
  /// once.
  bool get calm => _calm;
  bool _calm = false;
  set calm(bool value) {
    if (_calm == value) return;
    _calm = value;
    if (!value) return;
    _finger = _pressed = _eager = null;
    _jump();
    notifyListeners();
  }

  CrowdPlan? _plan;
  bool _here = false;
  int? _picked;
  int? _pressed;
  Offset? _finger;

  /// Who shows what they do without being asked.
  int? _eager;
  int _turn = 0;

  int? get picked => _picked;

  /// The time of day.
  double get hour => _hour.value;
  late final _hour = Spring(dawn, stiffness: 44, damping: 13, fine: .0005);

  /// Whose colour the land has, under the [floods] that are still running.
  int? get land => _land;
  int? _land;
  final floods = <Flood>[];

  static const _proud = 18.0;
  static const _shy = -4.0;
  static const _keen = 6.0;

  /// How far people lean away from someone next to them who is picked.
  static const _aside = 2.4;

  static const _outOfSight = -CrowdPlan.sunSize - 6;

  int _sunHill = 0;
  final _sunX = Spring(0, stiffness: 110, damping: 20, fine: .1);
  final _sunHeight = Spring(
    _outOfSight,
    stiffness: 230,
    damping: 21,
    fine: .05,
  );

  final _sunsets = <Sunset>[];

  /// Like the small sun in the tab bar it hops over to its next place.
  double _hopFrom = 0;
  double _hopHigh = 0;

  double get _hop => math.sin(_hopGone * math.pi) * _hopHigh;

  /// How fast that takes it up.
  double get _hopSpeed {
    final way = _sunX.target - _hopFrom;
    final gone = _hopGone;
    if (way == 0 || gone == 1 || gone == 0 && _sunX.speed * way < 0) return 0;
    return math.cos(gone * math.pi) * math.pi * _hopHigh * _sunX.speed / way;
  }

  double get _hopGone {
    final way = _sunX.target - _hopFrom;
    return way == 0 ? 0 : ((_sunX.value - _hopFrom) / way).clamp(0.0, 1.0);
  }

  bool get _sunIsUp => _sunHeight.value > _outOfSight;

  /// Where the sun is behind the one who is picked.
  Offset get sun => _over(_sunHill, _sunX.value, _sunHeight.value + _hop);

  /// Where there is a sun behind hill [i].
  Iterable<Offset> sunsBehind(int i) sync* {
    for (final it in _sunsets) {
      if (it.hill == i) yield _over(i, it.x, it._height);
    }
    if (_sunIsUp && _sunHill == i) yield sun;
  }

  Offset _over(int hill, double x, double height) =>
      Offset(x, _plan!.hills[hill].at(x) - height * _plan!.unit);

  /// What the rings in the sky are around.
  Offset get light => Offset(_lightX.value, _lightY.value);
  final _lightX = Spring(0, stiffness: 78, damping: 17, fine: .1);
  final _lightY = Spring(0, stiffness: 78, damping: 17, fine: .1);

  late final _springs = [_hour, _sunX, _sunHeight, _lightX, _lightY];

  /// Tells it where everybody stands. When that changes, the sun and its light
  /// are simply there too.
  void arrange(CrowdPlan plan) {
    if (plan == _plan) return;
    _plan = plan;
    _drain(floods.length);
    if (calm) return _jump();
    _placeSun();
    _wake();
  }

  /// Everybody comes up, one after another. If somebody is [picked] already,
  /// the land is theirs: they are there from the start, and the others hurry.
  void arrive({int? picked}) {
    if (_here) return;
    _here = true;
    _picked = _land = picked;
    for (final (i, person) in people.indexed) {
      // Here and there, and not simply from left to right.
      person._wait = _scattered(i + 1) * (picked == null ? .36 : .16);
    }
    if (picked != null) {
      _hour.jump(hours[picked]);
      people[picked]
        .._wait = 0
        ..lift.jump(_proud)
        .._raise.jump(1)
        .._show();
    }
    _go();
  }

  void pick(int i) {
    final plan = _plan!;
    final person = people[i].._wait = 0;
    if (i == _picked) {
      // Once more, with a hop.
      person.lift.speed += 210;
      _sunHeight.speed += 140;
    } else {
      _picked = i;
      final to = plan.spots[i];
      floods.add(Flood(i, to.feet));
      if (_sunIsUp) {
        // From where it is by now and at the speed it has, hop and all.
        _sunHeight
          ..value += _hop
          ..speed += _hopSpeed;
        _hopFrom = _sunX.value;
        if (_sunHill == to.hill) {
          _sunX.target = to.feet.dx;
          final far = (to.feet.dx - _hopFrom).abs() / plan.fit.pitch;
          // Only a small one to where it nearly is.
          _hopHigh = far < 1 ? 24 * far * far : 16 + 8 * math.min(3, far);
          _sunHeight.speed -= _hopSpeed;
        } else {
          _sunX.target = _hopFrom;
          _sunsets.add(
            Sunset(_sunHill, _hopFrom, _sunHeight.value, _sunHeight.speed),
          );
          _sunHeight.jump(_outOfSight);
        }
      }
    }
    if (person._act == 1 || i == _eager) person._perform();
    _eager = _pressed = null;
    _go();
  }

  /// Everybody hops, one after another, to say that they can be tapped.
  void beckon() {
    if (calm || !_here) return;
    for (final (i, person) in people.indexed) {
      if (person._wait > 0) continue;
      person
        .._wait = .001 + i * .04
        ..lift.speed += 260;
    }
    _go();
  }

  /// Follows a finger or a mouse. Whoever it comes [down] on ducks under it.
  void watch(Offset? at, {bool down = false}) {
    final plan = _plan;
    if (plan == null || calm) return;
    _finger = at;
    bool under(int i) => at != null && plan.spots[i].cell.contains(at);
    if (down) {
      _pressed = Iterable<int>.generate(people.length).where(under).firstOrNull;
    } else if (_pressed case final i? when !under(i)) {
      _pressed = null;
    }
    _go();
  }

  /// Now and then somebody blinks or looks aside. And as long as nobody has been
  /// picked, one after another cannot wait and shows what they do. [seconds]
  /// only has to go on.
  void idle(double seconds) {
    if (calm || !_here) return;
    var blinked = false;
    var moved = false;
    for (final (i, person) in people.indexed) {
      final since = (seconds + i * 1.73) % (4.6 + i % 3 * 1.1);
      // Three steps down and three up are enough for something this quick.
      final blink = since < .17
          ? (math.sin(since / .17 * math.pi) * 3).round() / 3
          : 0.0;
      if (blink != person._blink) {
        person._blink = blink;
        blinked = true;
      }
      final aside = (seconds + i * 2.9) % 10.7 < 1.2;
      final glance = aside ? Offset(i.isEven ? .85 : -.85, .1) : Offset.zero;
      if (glance != person._glance) {
        person._glance = glance;
        moved |= _picked == null && _finger == null;
      }
    }
    final turn = seconds ~/ 5.5;
    if (turn != _turn) {
      _turn = turn;
      if (_picked == null && _finger == null && !_ticker.isActive) {
        final next = (_scattered(turn) * people.length).floor();
        people[next]._perform();
        _eager = next;
        moved = true;
      }
    }
    if (moved) return _go();
    if (blinked) blinks.value++;
  }

  /// Before a long time without any [idle], everybody opens their eyes.
  void rest() {
    if (people.every((person) => person._blink == 0)) return;
    for (final person in people) {
      person._blink = 0;
    }
    blinks.value++;
  }

  /// The [i]th of any number of places from 0 to 1 that are far from the ones
  /// just before.
  static double _scattered(int i) => i * .618034 % 1;

  void _go() {
    _aim();
    if (!calm) return _wake();
    _jump();
    notifyListeners();
  }

  void _wake() {
    if (_ticker.isActive) return;
    _last = Duration.zero;
    _ticker.start();
  }

  /// Everything is where it is going, now.
  void _jump() {
    _ticker.stop();
    _drain(floods.length);
    _placeSun();
    _hour.jump();
    for (final person in people) {
      person._jump();
    }
  }

  /// The sun is behind whoever is picked, now, and the light around it.
  void _placeSun() {
    if (_picked case final i? when _plan != null) {
      _sunHill = _plan!.spots[i].hill;
    }
    _sunsets.clear();
    _aim();
    for (final spring in [_sunX, _sunHeight, _lightX, _lightY]) {
      spring.jump();
    }
    _hopFrom = _sunX.value;
  }

  /// The first [count] floods are over, and the land has the last one's colour.
  void _drain(int count) {
    if (count == 0) return;
    _land = floods[count - 1].person;
    floods.removeRange(0, count);
  }

  /// Sends everything to where it belongs by now.
  void _aim() {
    final plan = _plan;
    if (plan == null) return;
    final picked = _picked;
    for (final (i, person) in people.indexed) {
      final height = switch (picked) {
        null => i == _eager ? _keen : 0.0,
        final picked => i == picked ? _proud : _shy,
      };
      person.lift.target = _here
          ? height - (i == _pressed ? 7 : 0)
          : Mover._hidden;
      person.lean.target =
          picked != null && !plan.fit.beside && _neighbours(plan, i, picked)
          ? (i < picked ? -_aside : _aside)
          : 0;
      person._raise.target = _here && (i == picked || i == _eager) ? 1 : 0;
      final look = _lookOf(plan, i);
      person._lookX.target = look.dx;
      person._lookY.target = look.dy;
    }
    if (picked == null) {
      // The glow before sunrise.
      _lightX.target = plan.width / 2;
      _lightY.target = plan.hills.first.crest + 18 * plan.unit;
      return;
    }
    final to = plan.spots[picked];
    _hour.target = hours[picked];
    final light = plan.sunBehind(picked);
    _lightX.target = light.dx;
    _lightY.target = light.dy;
    if (!_sunIsUp) {
      _sunHill = to.hill;
      _sunX.jump(_hopFrom = to.feet.dx);
    }
    _sunX.target = to.feet.dx;
    _sunHeight.target = CrowdPlan.sunHeight;
  }

  bool _neighbours(CrowdPlan plan, int a, int b) =>
      (a - b).abs() == 1 && plan.spots[a].row == plan.spots[b].row;

  Offset _headOf(CrowdPlan plan, int i) =>
      plan.spots[i].feet -
      Offset(0, (62 + (i == _picked ? _proud : 0)) * plan.unit);

  Offset _lookOf(CrowdPlan plan, int i) {
    final at =
        _finger ??
        switch ((_picked, _eager)) {
          (final picked?, _) when picked != i => _headOf(plan, picked),
          (null, final eager?) when _neighbours(plan, i, eager) => _headOf(
            plan,
            eager,
          ),
          _ => null,
        };
    if (at == null) return _picked == null ? people[i]._glance : Offset.zero;
    final way = (at - _headOf(plan, i)) / (plan.unit * 80);
    return way.distance > 1 ? way / way.distance : way;
  }

  void _tick(Duration now) {
    final seconds =
        (now - _last).inMicroseconds / Duration.microsecondsPerSecond;
    _last = now;
    for (final person in people) {
      person._step(seconds);
    }
    for (final spring in _springs) {
      spring.step(seconds);
    }
    for (final it in _sunsets) {
      it._step(seconds);
    }
    _sunsets.removeWhere((it) => it._over);
    for (final flood in floods) {
      flood.t = math.min(1, flood.t + seconds / Flood._seconds);
    }
    _drain(floods.lastIndexWhere((flood) => flood.t == 1) + 1);
    if (_eager case final i? when people[i]._act == 1) {
      _eager = null;
      _aim();
    }
    if (_sunsets.isEmpty &&
        floods.isEmpty &&
        people.every((p) => p._still) &&
        _springs.every((s) => s.still)) {
      _ticker.stop();
    }
    notifyListeners();
  }

  @override
  void dispose() {
    _ticker.dispose();
    blinks.dispose();
    for (final person in people) {
      person.shown.dispose();
    }
    super.dispose();
  }
}
