import 'package:flutter/animation.dart';

import '../../data/data.dart';

/// Where the sun stands once [share] of the time has gone: high at the start,
/// on the hills at the end.
///
/// Between the blue of the day and the gold of the evening the sky is dull, so
/// the sun hurries through that part. It still sets exactly on time.
double sunAt(double share) {
  final hurry = Curves.easeInOut.transform(((share - .36) / .14).clamp(0, 1));
  return .5 + .5 * (share * .83 + hurry * .17);
}

/// A countdown that reads the clock instead of counting frames, so time still
/// passes while the phone is locked or the app is in the background.
///
/// It measures with the phone's own time. The school's time can stand still or
/// jump to the next morning while the app is away, and is only used to say when
/// the studying stopped.
class FocusTimer {
  FocusTimer(this._clock, this.length) : _left = length;

  final SchoolClock _clock;
  final Duration length;

  /// When it last started, while it is running.
  ({DateTime phone, DateTime school})? _since;

  /// What was left when it last stopped.
  Duration _left;

  late DateTime _stoppedAt;

  bool get isRunning => _since != null;

  Duration get left {
    final since = _since;
    if (since == null) return _left;
    final left = _left - _clock.phoneTime.difference(since.phone);
    return left.isNegative ? Duration.zero : left;
  }

  /// How much of the time has gone, 0 to 1.
  double get share => 1 - left.inMicroseconds / length.inMicroseconds;

  /// Whole minutes studied so far.
  int get minutesDone => (length - left).inMinutes;

  /// When it will be over if it is not paused again.
  DateTime get endsAt => _clock.now.add(left);

  /// When the studying stopped, for a timer that has been paused. If the time
  /// ran out while the app was away, that is earlier than when it came back.
  DateTime get stoppedAt => _stoppedAt;

  void start() => _since ??= (phone: _clock.phoneTime, school: _clock.now);

  void pause() {
    final since = _since;
    if (since == null) return;
    final now = _clock.now;
    final left = this.left;
    final stopped = since.school.add(_left - left);
    _stoppedAt = stopped.isAfter(now) ? now : stopped;
    _left = left;
    _since = null;
  }
}
