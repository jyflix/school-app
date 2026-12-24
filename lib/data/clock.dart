import 'dart:async';

import 'package:flutter/foundation.dart';

import 'models/json.dart';

/// The school's idea of "now".
///
/// Everything time-based reads this instead of [DateTime.now], for two reasons:
/// tests can freeze it, and the demo school can stay awake. Outside school hours
/// the demo clock runs as a school morning, so the app never opens on an empty
/// day. [useRealTime] turns that off.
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
  Duration _offset = Duration.zero;
  Timer? _timer;

  DateTime get now => _source().add(_offset);
  DateTime get today => dayOf(now);
  int get minuteOfDay => now.hour * 60 + now.minute;

  bool get useRealTime => _realTime;
  set useRealTime(bool value) {
    if (value == _realTime) return;
    _realTime = value;
    _realign();
    notifyListeners();
  }

  /// True when the clock is showing a simulated school morning.
  bool get isShifted => _offset != Duration.zero;

  void _realign() {
    _offset = Duration.zero;
    if (_realTime) return;
    final real = _source();
    final minute = real.hour * 60 + real.minute;
    if (isSchoolDay(real) && minute >= _opens && minute < _closes) return;
    final date = isSchoolDay(real) ? dayOf(real) : nextSchoolDay(real);
    final target = DateTime(date.year, date.month, date.day, 10, 24);
    _offset = target.difference(real);
  }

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
