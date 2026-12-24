import 'dart:async';

import 'package:flutter/foundation.dart';

import 'models/json.dart';

/// The school's idea of "now".
///
/// Everything time-based reads this instead of [DateTime.now], for two reasons:
/// tests can freeze it, and the demo school can stay awake. Outside school hours
/// the demo clock runs as a school morning, so the app never opens on an empty
/// day. [useRealTime] turns that off.
///
/// The demo clock never goes back. Something sent at 10:30 one evening must not
/// lie in the future when the app opens again, so it goes on from there.
class SchoolClock extends ChangeNotifier {
  SchoolClock({DateTime Function()? source, this._realTime = false})
    : _source = source ?? DateTime.now {
    _realign();
  }

  /// A clock stuck at [moment]. Used by tests and screenshots.
  factory SchoolClock.fixed(DateTime moment) =>
      SchoolClock(source: () => moment, realTime: true);

  static const _opens = 7 * 60 + 30;
  static const _closes = 14 * 60 + 40;

  final DateTime Function() _source;
  bool _realTime;
  DateTime? _seen;
  Duration _offset = Duration.zero;
  Timer? _timer;

  DateTime get now => _source().add(_offset);
  DateTime get today => dayOf(now);
  int get minuteOfDay => now.hour * 60 + now.minute;

  /// The time on the phone. [now] can stand still or jump while the app is out
  /// of sight, so measure how long something takes with this.
  DateTime get phoneTime => _source();

  bool get useRealTime => _realTime;
  set useRealTime(bool value) {
    if (value == _realTime) return;
    _realTime = value;
    _realign();
    notifyListeners();
  }

  /// True when the clock is showing a simulated school morning.
  bool get isShifted => _offset != Duration.zero;

  /// Carries on from [moment], which is how far the app got last time.
  void continueFrom(DateTime moment) {
    if (_seen?.isAfter(moment) ?? false) return;
    _seen = moment;
    _realign();
  }

  /// Notes how far the app got as it goes out of sight.
  void rest() => _seen = now;

  /// Forgets how far the app got, for a school that starts afresh.
  void startOver() {
    _seen = null;
    _realign();
    notifyListeners();
  }

  /// Sets the clock again when the app comes back after a while.
  void wake() {
    _realign();
    notifyListeners();
  }

  void _realign() {
    _offset = Duration.zero;
    if (_realTime) return;
    final real = _source();
    var then = _inSchoolHours(real)
        ? real
        : _morning(isSchoolDay(real) ? real : nextSchoolDay(real));
    if (_seen case final seen? when seen.isAfter(then)) {
      then = _inSchoolHours(seen) ? seen : _morning(nextSchoolDay(seen));
    }
    _offset = then.difference(real);
  }

  static bool _inSchoolHours(DateTime t) {
    final minute = t.hour * 60 + t.minute;
    return isSchoolDay(t) && minute >= _opens && minute < _closes;
  }

  static DateTime _morning(DateTime day) =>
      DateTime(day.year, day.month, day.day, 10, 24);

  /// Starts notifying listeners every few seconds so countdowns stay fresh.
  void start() {
    _timer ??= Timer.periodic(
      const Duration(seconds: 5),
      (_) => notifyListeners(),
    );
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }
}
