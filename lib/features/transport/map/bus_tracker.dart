import 'dart:math' as math;

import 'package:flutter/scheduler.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../../core/core.dart';
import '../../../data/data.dart';

/// How far a trip has come, counted in stops: 2.4 is a little short of halfway
/// from the third stop to the fourth.
double stopsDone(TransportStore transport, Trip trip) => switch (trip.state) {
  TripState.waiting => 0,
  TripState.finished => transport.stopsFor(trip).length - 1,
  TripState.running when !trip.moving => trip.stopIndex.toDouble(),
  TripState.running => trip.stopIndex - 1 + transport.legProgress(trip),
};

/// Where a bus is drawn, frame by frame. See [BusTracker].
class BusMotion extends ChangeNotifier {
  BusMotion(this._stops);

  double _stops;
  double _speed = 0;
  double _beat = 0;

  /// Counted in stops, like [stopsDone].
  double get stops => _stops;

  /// Runs from 0 to 1 every couple of seconds while the bus is on the move.
  double get beat => _beat;

  void _jump(double to) {
    if (to == _stops && _speed == 0 && _beat == 0) return;
    _stops = to;
    _speed = 0;
    _beat = 0;
    notifyListeners();
  }

  bool _restsAt(double target) =>
      (target - _stops).abs() < .0004 && _speed.abs() < .0008;

  /// Eases towards [target] like a bus: it pulls away gently, keeps up, and
  /// slows into a stop without running past it.
  void _step(double target, double seconds) {
    const pull = 2 / .8;
    final gap = _stops - target;
    final push = (_speed + gap * pull) * seconds;
    final fade = math.exp(-pull * seconds);
    _speed = (_speed - push * pull) * fade;
    _stops = target + (gap + push) * fade;
    _beat = (_beat + seconds / 1.9) % 1;
    if (_restsAt(target)) {
      _stops = target;
      _speed = 0;
    }
    notifyListeners();
  }
}

/// Follows some trips and hands [builder] a [BusMotion] for each.
///
/// The school's clock only speaks up every few seconds, so between readings this
/// asks where the bus is on every frame and eases after the answer. It rests as
/// soon as the buses do. When motion is off the buses simply move to each new
/// reading.
class BusTracker extends StatefulWidget {
  const BusTracker({super.key, required this.trips, required this.builder});

  final List<Trip> trips;
  final Widget Function(BuildContext context, List<BusMotion> buses) builder;

  @override
  State<BusTracker> createState() => _BusTrackerState();
}

class _BusTrackerState extends State<BusTracker>
    with SingleTickerProviderStateMixin {
  late final Ticker _ticker = createTicker(_tick);
  Duration _last = Duration.zero;
  var _buses = <BusMotion>[];
  var _ids = <String>[];

  TransportStore get _transport => context.read<TransportStore>();

  @override
  void dispose() {
    _ticker.dispose();
    for (final b in _buses) {
      b.dispose();
    }
    super.dispose();
  }

  void _tick(Duration elapsed) {
    final seconds = (elapsed - _last).inMicroseconds / 1e6;
    _last = elapsed;
    if (seconds <= 0) return;
    var busy = false;
    for (final (i, trip) in widget.trips.indexed) {
      final target = stopsDone(_transport, trip);
      if (!_busy(trip, target, _buses[i])) continue;
      _buses[i]._step(target, seconds);
      busy = true;
    }
    if (!busy) _ticker.stop();
  }

  bool _busy(Trip trip, double target, BusMotion bus) =>
      (trip.moving && target < trip.stopIndex) || !bus._restsAt(target);

  /// Starts, stops or places the buses after anything changes.
  void _follow() {
    final ids = [for (final t in widget.trips) t.id];
    final targets = [for (final t in widget.trips) stopsDone(_transport, t)];
    if (!_same(ids)) {
      // Another bus altogether: show it where it is, without a drive over.
      final old = _buses;
      _ids = ids;
      _buses = [for (final t in targets) BusMotion(t)];
      WidgetsBinding.instance.addPostFrameCallback((_) {
        for (final b in old) {
          b.dispose();
        }
      });
    }
    if (context.calm) {
      _ticker.stop();
      for (final (i, b) in _buses.indexed) {
        b._jump(targets[i]);
      }
      return;
    }
    final busy = [
      for (final (i, t) in widget.trips.indexed)
        _busy(t, targets[i], _buses[i]),
    ].contains(true);
    if (busy && !_ticker.isActive) {
      _last = Duration.zero;
      _ticker.start();
    }
  }

  bool _same(List<String> ids) =>
      ids.length == _ids.length &&
      [for (final (i, id) in ids.indexed) id == _ids[i]].every((x) => x);

  @override
  Widget build(BuildContext context) {
    context.watch<SchoolClock>();
    context.watch<TransportStore>();
    _follow();
    return widget.builder(context, _buses);
  }
}
