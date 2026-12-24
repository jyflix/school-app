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
}
