import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:school_app/app/nav.dart';
import 'package:school_app/app/pages.dart';
import 'package:school_app/core/core.dart';
import 'package:school_app/data/data.dart';
import 'package:school_app/features/family/sick_bed.dart';

import '../support/harness.dart';

/// Four pages say where a child is: the principal's, the teacher's, Who is who
/// and the parent's Today. They must all give the same answer.
void main() {
  setUpAll(loadAppFonts);

  late School s;
  late void Function(Duration) advance;
  setUp(() => (s, advance) = tickingSchool(DateTime(2026, 3, 17, 9, 40)));

  void at(int hour, int minute) =>
      advance(DateTime(2026, 3, 17, hour, minute).difference(s.clock.now));
  void sick(CareOutcome outcome) => s.frontDesk.logHealthVisit(
    studentId: Cast.leo,
    complaint: 'Stomach ache',
    care: 'Water and rest.',
    outcome: outcome,
  );
  void outcome(CareOutcome outcome) => s.frontDesk.updateOutcome(
    s.frontDesk.healthVisits(studentId: Cast.leo).first.id,
    outcome,
  );
  void collect() => s.frontDesk.release(
    s.frontDesk
        .createPass(
          studentId: Cast.leo,
          createdBy: Cast.anita,
          pickupBy: 'Rosa Fernandes',
          relation: 'Aunt',
          pickupAt: s.clock.now,
          reason: 'Dentist.',
        )
        .id,
  );

  Future<void> open(
    WidgetTester tester,
    Feature feature,
    String who, {
    String? arg = Cast.leo,
  }) async {
    useScreen(tester, const Size(390, 1500));
    s.session.signInAs(who);
    if (who == Cast.anita) s.session.pickChild(Cast.leo);
    await tester.pumpWidget(const SizedBox());
    await pumpPage(
      tester,
      s,
      appPages.build(feature, arg),
      role: s.session.role,
    );
    await settle(tester, 1500);
    expect(tester.takeException(), isNull);
  }

  /// What the pages have in common, in the words of each.
  Future<void> everyoneReads(
    WidgetTester tester,
    String words, {
    Set<String> not = const {},
    String name = '',
  }) async {
    for (final (page, feature, who) in [
      ('principal', Feature.people, Cast.cho),
      ('teacher', Feature.studentProfile, Cast.diallo),
      ('directory', Feature.directory, Cast.diallo),
      ('parent', Feature.today, Cast.anita),
    ]) {
      await open(
        tester,
        feature,
        who,
        arg: feature == .today ? null : Cast.leo,
      );
      expect(find.textContaining(words), findsWidgets, reason: page);
      for (final n in not) {
        expect(find.textContaining(n), findsNothing, reason: page);
      }
      if (name.isNotEmpty) await shot(tester, '$name-$page');
    }
  }

  testWidgets('a child who was collected is not in a lesson', (tester) async {
    at(10, 24);
    collect();
    await everyoneReads(tester, 'Left at 10:24 am', name: 'where-collected');
  });

  testWidgets('a child collected from the sick bay is not in it any more', (
    tester,
  ) async {
    sick(CareOutcome.resting);
    await everyoneReads(tester, 'In the sick bay', name: 'where-sick');
    at(10, 24);
    collect();
    await everyoneReads(
      tester,
      'Left at 10:24 am',
      not: {'In the sick bay', 'Stomach ache'},
    );
  });

  testWidgets('a child is sent home when they are sent, not when they came', (
    tester,
  ) async {
    sick(CareOutcome.resting);
    at(11, 40);
    outcome(CareOutcome.sentHome);
    await everyoneReads(
      tester,
      'Sent home at 11:40 am',
      name: 'where-sent-home',
    );
  });

  testWidgets('a child who comes back is back everywhere', (tester) async {
    at(10, 24);
    collect();
    at(12, 44);
    s.frontDesk.logLate(Cast.leo, 'Appointment');
    for (final (feature, who) in [
      (Feature.people, Cast.cho),
      (Feature.studentProfile, Cast.diallo),
      (Feature.directory, Cast.diallo),
      (Feature.today, Cast.anita),
    ]) {
      await open(
        tester,
        feature,
        who,
        arg: feature == .today ? null : Cast.leo,
      );
      expect(find.textContaining('Left at'), findsNothing);
      await shot(tester, 'where-back-${feature.name}');
    }
    final trip = s.transport.trip('north', TripRun.afternoon);
    expect(
      s.transport.whyAway(trip, s.directory.student(Cast.leo)),
      isNull,
      reason: 'the driver expects them',
    );
  });

  testWidgets('a parent does not read that a child who is ill is in a lesson', (
    tester,
  ) async {
    await open(tester, Feature.today, Cast.anita, arg: null);
    expect(find.textContaining('Leo, now'), findsOneWidget);
    sick(CareOutcome.resting);
    await settle(tester);
    expect(find.textContaining('Leo, now'), findsNothing);
    expect(find.textContaining('5A, now'), findsOneWidget);
  });

  testWidgets('nobody is in school any more once they were sent home', (
    tester,
  ) async {
    sick(CareOutcome.sentHome);
    await open(tester, Feature.attendance, Cast.anita);
    expect(find.text('Leo is in school today'), findsNothing);
    expect(find.text('Leo was in school today'), findsOneWidget);
    await open(tester, Feature.leave, Cast.anita, arg: null);
    await tester.tap(find.text('Ask for time off').last);
    await settle(tester);
    expect(find.textContaining('Leo is in school today'), findsNothing);
  });

  group('the front desk', () {
    Future<void> tap(WidgetTester tester, Finder finder) async {
      await tester.ensureVisible(finder.last);
      await settle(tester, 300);
      await tester.tap(finder.last);
      await settle(tester, 1200);
    }

    testWidgets('has an empty bed once somebody was collected from it', (
      tester,
    ) async {
      String resting() => tester
          .widgetList<Stat>(find.byType(Stat))
          .firstWhere((x) => x.label == 'Sick bay')
          .value;
      await open(tester, Feature.today, Cast.mbeki, arg: null);
      final before = int.parse(resting());
      sick(CareOutcome.resting);
      await settle(tester);
      expect(resting(), '${before + 1}');
      collect();
      await settle(tester);
      expect(resting(), '$before');
      await open(tester, Feature.health, Cast.mbeki, arg: null);
      expect(find.widgetWithText(SickBed, 'Leo Fernandes'), findsNothing);
      expect(find.text('Resting'), findsNothing);
      await shot(tester, 'where-sick-bay');
    });

    testWidgets('logs a child who comes back, and can take that back', (
      tester,
    ) async {
      at(10, 24);
      collect();
      at(12, 44);
      await open(tester, Feature.lateLog, Cast.mbeki, arg: null);
      Future<void> comesIn() async {
        await tap(tester, find.text('Log a late arrival'));
        await tester.enterText(find.byType(EditableText).last, 'leo fern');
        await settle(tester, 400);
        await tap(tester, find.text('Leo Fernandes'));
      }

      await comesIn();
      expect(find.text('Left at 10:24 am with Rosa Fernandes.'), findsOne);
      expect(find.text('Why?'), findsNothing, reason: 'he is not late');
      await shot(tester, 'where-back-form');
      await tap(tester, find.text('Log Leo as back'));
      expect(find.text('Back after leaving'), findsOneWidget);
      await shot(tester, 'where-back-log');
      await tap(tester, find.text('Undo'));
      expect(find.text('Back after leaving'), findsNothing);
      expect(s.transport.whereabouts(Cast.leo), isA<Collected>());

      // The toast is gone by the time they notice.
      await comesIn();
      await tap(tester, find.text('Log Leo as back'));
      await settle(tester, 6000);
      await tap(tester, find.text('Leo Fernandes'));
      await tap(tester, find.text('Logged by mistake'));
      await tap(tester, find.text('Take off the log'));
      expect(find.text('Back after leaving'), findsNothing);
      expect(s.transport.whereabouts(Cast.leo), isA<Collected>());
    });
  });
}
