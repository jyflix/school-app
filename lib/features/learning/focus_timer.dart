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

  bool get isRunning => _endsAt != null;

  Duration get left {
    final left = _endsAt?.difference(_now()) ?? _left;
    return left.isNegative ? Duration.zero : left;
  }

  /// How much of the time has gone, 0 to 1.
  double get share => 1 - left.inMicroseconds / length.inMicroseconds;

  /// Whole minutes studied so far.
  int get minutesDone => (length - left).inMinutes;

  /// When it will be over if it is not paused again.
  DateTime get endsAt => _now().add(left);

  void start() => _endsAt ??= _now().add(_left);

  void pause() {
    _left = left;
    _endsAt = null;
  }
}
