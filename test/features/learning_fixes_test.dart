import 'package:flutter_test/flutter_test.dart';
import 'package:school_app/app/feature.dart';
import 'package:school_app/data/data.dart';
import 'package:school_app/features/learning/focus_timer.dart';
import 'package:school_app/features/learning/learning.dart';

import '../support/harness.dart';

void main() {
  setUpAll(loadAppFonts);

  Future<void> tapText(WidgetTester tester, String text, [int ms = 900]) async {
    await tester.ensureVisible(find.text(text).last);
    await tester.pump();
    await tester.tap(find.text(text).last);
    await settle(tester, ms);
  }

  group('focus', () {
    testWidgets('time that ran out yesterday counts for yesterday', (
      tester,
    ) async {
      useScreen(tester, Screens.phone);
      final (s, advance) = tickingSchool();
      await pumpPage(tester, s, learningPages[Feature.focus]!(null));
      await settle(tester, 1000);
      await tapText(tester, 'Start', 600);
      advance(const Duration(hours: 22));
      await settle(tester, 5000);
      expect(
        s.learning.focusFor(Cast.maya).first.finishedAt,
        tuesday.add(const Duration(minutes: 25)),
      );
      expect(find.text('minutes yesterday'), findsOneWidget);
      expect(
        s.learning.focusMinutes(Cast.maya, on: s.clock.today),
        0,
      );
    });

    test('time passes with the phone locked while the school rests', () {
      // In the evening the demo school shows a morning, and holds it still
      // while the app is out of sight.
      var phone = DateTime(2026, 3, 17, 20);
      final clock = SchoolClock(source: () => phone);
      final timer = FocusTimer(clock, const Duration(minutes: 25))..start();
      clock.rest();
      phone = phone.add(const Duration(minutes: 20));
      clock.wake();
      expect(timer.left, const Duration(minutes: 5));
      timer.pause();
      expect(timer.stoppedAt.isAfter(clock.now), isFalse);
    });
  });
}
