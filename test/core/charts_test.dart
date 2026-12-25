import 'package:flutter_test/flutter_test.dart';
import 'package:school_app/core/core.dart';

void main() {
  test('an axis covers the values in a few friendly steps', () {
    for (final high in [1.0, 3.0, 9.0, 12.0, 37.5, 100.0, 4120.0, 98000.0]) {
      for (final whole in [false, true]) {
        final axis = niceAxis(0, high, whole: whole);
        final reason = 'up to $high, whole: $whole';
        expect(axis.low, 0, reason: reason);
        expect(axis.high, greaterThanOrEqualTo(high), reason: reason);
        expect(axis.high / axis.step, inInclusiveRange(1, 5), reason: reason);
      }
    }
  });

  test('a chart of things that are counted has whole steps', () {
    for (var high = 0; high <= 60; high++) {
      final step = niceAxis(0, high.toDouble(), whole: true).step;
      expect(step % 1, 0, reason: 'up to $high: $step');
    }
    expect(niceAxis(0, .3, whole: true).step, 1);
    // A percentage may still have a finer grid.
    expect(niceAxis(0, 1).step, .25);
  });
}
