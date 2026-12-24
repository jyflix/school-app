import 'package:flutter_test/flutter_test.dart';
import 'package:school_app/data/data.dart';

void main() {
  SchoolClock at(DateTime t, {bool real = false}) =>
      SchoolClock(source: () => t, realTime: real);

  test('runs at the real time during a school day', () {
    final t = DateTime(2026, 3, 17, 13, 5);
    expect(at(t).now, t);
    expect(at(t).isShifted, isFalse);
  });

  test('stays awake in the evening, at the weekend and before dawn', () {
    for (final (real, day) in [
      (DateTime(2026, 3, 17, 21), 17), // Tuesday evening
      (DateTime(2026, 3, 17, 5), 17),
      (DateTime(2026, 3, 21, 12), 23), // Saturday becomes Monday
      (DateTime(2026, 3, 22, 9), 23),
    ]) {
      final clock = at(real);
      expect(clock.now, DateTime(2026, 3, day, 10, 24), reason: '$real');
      expect(clock.isShifted, isTrue);
    }
  });

  test('shows the real time when asked to', () {
    final night = DateTime(2026, 3, 21, 23, 40);
    final clock = at(night)..useRealTime = true;
    expect(clock.now, night);
    clock.useRealTime = false;
    expect(clock.now.hour, 10);
  });

  test('keeps ticking while shifted', () {
    var real = DateTime(2026, 3, 21, 12);
    final clock = SchoolClock(source: () => real);
    final before = clock.now;
    real = real.add(const Duration(minutes: 3));
    expect(clock.now.difference(before), const Duration(minutes: 3));
  });

  test('never goes back to before what was already done', () {
    // Tuesday evening: opened at 8, used for six minutes, opened again at 9.
    var real = DateTime(2026, 3, 17, 20);
    final first = SchoolClock(source: () => real);
    real = DateTime(2026, 3, 17, 20, 6);
    final left = first.now;
    expect(left, DateTime(2026, 3, 17, 10, 30));
    real = DateTime(2026, 3, 17, 21);
    final again = SchoolClock(source: () => real)..continueFrom(left);
    expect(again.now, left);

    // Saturday already played Monday morning, up to 11:00.
    real = DateTime(2026, 3, 23, 8);
    final monday = SchoolClock(source: () => real)
      ..continueFrom(DateTime(2026, 3, 23, 11));
    expect(monday.now, DateTime(2026, 3, 23, 11));

    // A day played to its end goes on with the next morning.
    final late = SchoolClock(source: () => real)
      ..continueFrom(DateTime(2026, 3, 27, 16));
    expect(late.now, DateTime(2026, 3, 30, 10, 24));

    late.startOver();
    expect(late.now, real);
  });

  test('is set again when the app comes back', () {
    var real = DateTime(2026, 3, 17, 10);
    final clock = SchoolClock(source: () => real);
    void away(DateTime until) {
      clock.rest();
      real = until;
      clock.wake();
    }

    away(DateTime(2026, 3, 17, 20)); // the same evening
    expect(clock.now, DateTime(2026, 3, 17, 10, 24));
    away(DateTime(2026, 3, 18, 8)); // the next school day
    expect(clock.now, real);
    clock.useRealTime = true;
    away(DateTime(2026, 3, 18, 22));
    expect(clock.now, real);
  });
}
