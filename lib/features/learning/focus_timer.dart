import 'package:flutter/animation.dart';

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
class FocusTimer {
  FocusTimer(this._now, this.length) : _left = length;

  final DateTime Function() _now;
  final Duration length;

  /// Set while it is running.
  DateTime? _endsAt;

  /// What was left when it last stopped.
  Duration _left;

  /// When the studying last stopped.
  late DateTime _stoppedAt;

  bool get isRunning => _endsAt != null;

  Duration get left {
    final left = _endsAt?.difference(_now()) ?? _left;
    return left.isNegative ? Duration.zero : left;
  }

  /// How much of the time has gone, 0 to 1.
  double get share => 1 - left.inMicroseconds / length.inMicroseconds;

  /// Whole minutes studied so far.
  int get minutesDone => (length - left).inMinutes;

  /// When it will be over if it is not paused again. Once the time is up, when
  /// that was.
  DateTime get endsAt => _endsAt ?? _now().add(_left);

  /// When the studying stopped, for a timer that is no longer running. Not when
  /// someone came back to a phone that had been put away.
  DateTime get stoppedAt => _stoppedAt;

  void start() => _endsAt ??= _now().add(_left);

  void pause() {
    final end = _endsAt;
    if (end == null) return;
    final now = _now();
    _left = left;
    _stoppedAt = end.isBefore(now) ? end : now;
    _endsAt = null;
  }
}
