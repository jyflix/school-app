import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:school_app/app/nav.dart';
import 'package:school_app/app/pages.dart';
import 'package:school_app/data/data.dart';

import '../support/harness.dart';

/// Buses, the front desk and the library, a while after the fact: what is still
/// said, and to whom.
void main() {
  setUpAll(loadAppFonts);

  Future<void> tap(WidgetTester tester, Finder finder, [int ms = 1200]) async {
    await tester.ensureVisible(finder.last);
    await settle(tester, 300);
    await tester.tap(finder.last);
    await settle(tester, ms);
  }

  /// Opens a page as [who], on a phone unless told otherwise.
  Future<void> open(
    WidgetTester tester,
    School s,
    Feature feature,
    String who, {
    String? arg,
    Size size = Screens.phone,
    double textScale = 1,
  }) async {
    useScreen(tester, size);
    s.session.signInAs(who);
    await pumpPage(
      tester,
      s,
      appPages.build(feature, arg),
      role: s.session.role,
      textScale: textScale,
    );
    await settle(tester);
  }

  List<String> titles(School s, String who) => [
    for (final a in s.inbox.forPerson(who)) a.title,
  ];

  group('a visit to the sick bay', () {
    late School s;
    late void Function(Duration) advance;
    void at(int hour, int minute) =>
        advance(DateTime(2026, 3, 17, hour, minute).difference(s.clock.now));

    setUp(() {
      (s, advance) = tickingSchool(DateTime(2026, 3, 17, 13, 40));
      s.frontDesk.logHealthVisit(
        studentId: Cast.leo,
        complaint: 'Stomach ache',
        care: 'Rest.',
        outcome: CareOutcome.resting,
      );
    });

    testWidgets('closed once the bus has the child is news to nobody', (
      tester,
    ) async {
      at(14, 52);
      final t = s.transport..start('north', TripRun.afternoon);
      t.tickOn(t.trip('north', TripRun.afternoon), Cast.leo);
      at(15, 30);
      final parent = titles(s, Cast.anita);
      final teacher = titles(s, Cast.diallo);
      await open(tester, s, Feature.health, Cast.mbeki);
      await tap(tester, find.text('Leo Fernandes').first);
      await tap(tester, find.text('Sent home'));

      final visit = s.frontDesk.healthVisits(studentId: Cast.leo).first;
      expect(visit.outcome, CareOutcome.sentHome);
      expect(titles(s, Cast.anita), parent);
      expect(titles(s, Cast.diallo), teacher);
      expect(t.whereabouts(Cast.leo), isA<OnBus>());
    });
  });
}
