import 'dart:async';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:school_app/app/app.dart';
import 'package:school_app/app/nav.dart';
import 'package:school_app/core/core.dart';
import 'package:school_app/data/data.dart';
import 'package:school_app/features/desks/lateness.dart';
import 'package:school_app/features/progress/attendance_class.dart';
import 'package:school_app/features/progress/report_sheet.dart';

import '../support/harness.dart';
import '../support/page_steps.dart';

void main() {
  setUpAll(loadAppFonts);
  late School s;
  setUp(() => s = demoSchool());

  group('a parent whose children have all left', () {
    setUp(
      () => s.directory
        ..setActive(Cast.maya, active: false)
        ..setActive(Cast.leo, active: false),
    );

    testWidgets('comes back through one of them', (tester) async {
      await openPage(tester, s, Feature.people, as: Cast.cho, arg: Cast.anita);
      expect(button('Bring them back'), findsNothing);
      await press(tester, find.text('Leo Fernandes'));
      await press(tester, button('Bring them back'));
      expect(s.directory.person(Cast.anita).active, isTrue);

      s.session.signInAs(Cast.anita);
      await tester.pumpWidget(const SizedBox());
      await tester.pumpWidget(SundialApp(school: s));
      await settle(tester, 1500);
      expect(tester.takeException(), isNull);
    });

    testWidgets('has pages that open if they were let back in without one', (
      tester,
    ) async {
      final anita = s.directory.guardian(Cast.anita);
      s.directory.updatePerson(anita.copyWith(leftOn: () => null));
      s.session.signInAs(Cast.anita);
      useScreen(tester, Screens.phone);
      await tester.pumpWidget(SundialApp(school: s));
      await settle(tester, 1500);
      for (final tab in ['Child', 'Fees', 'Chat', 'More']) {
        await tester.tap(find.text(tab).last);
        await settle(tester, 900);
        expect(tester.takeException(), isNull, reason: tab);
      }
    });
  });

  group('while its page closes, nothing is said to be missing of', () {
    for (final (what, feature, id, way, sure, missing) in [
      (
        'a club',
        Feature.clubs,
        'cl-garden',
        button('Close the club'),
        'Close the club',
        'This club is not running',
      ),
      (
        'an event',
        Feature.calendar,
        'ev-fair',
        roundButton('Remove event'),
        'Remove',
        'This event was removed',
      ),
      (
        'a notice',
        Feature.notices,
        'nt-fair',
        roundButton('Take down'),
        'Take it down',
        'This notice was taken down',
      ),
      (
        'an applicant',
        Feature.admissions,
        'app-2',
        button('Take off the list'),
        'Take off the list',
        'Not on the list any more',
      ),
    ]) {
      testWidgets(what, (tester) async {
        bool there() => switch (feature) {
          Feature.clubs => s.community.clubs.any((c) => c.id == id),
          Feature.calendar => s.community.event(id) != null,
          Feature.notices => s.community.notice(id) != null,
          _ => s.admissions.applicants.any((a) => a.id == id),
        };
        await openPage(tester, s, feature, as: Cast.cho);
        unawaited(
          tester.element(find.byType(PageFrame)).open(feature, arg: id),
        );
        await settle(tester);
        await press(tester, way);
        await tester.tap(button(sure).last);
        for (var ms = 0; ms < 900; ms += 30) {
          await tester.pump(const Duration(milliseconds: 30));
          expect(find.text(missing), findsNothing, reason: '$ms ms');
        }
        expect(there(), isFalse);
      });
    }
  });

  group('what was for the class a student was in', () {
    const class8B = Audience(
      roles: {Role.student, Role.parent},
      classIds: {'8B'},
    );
    late Notice notice;
    late SchoolEvent event;
    setUp(() {
      notice = s.community.post(
        title: 'Bring a clean jar',
        body: 'We are growing crystals.',
        authorId: Cast.okafor,
        audience: class8B,
      );
      event = s.community.createEvent(
        title: 'Class picnic',
        about: 'Bring something to share.',
        kind: EventKind.trip,
        startsAt: DateTime(2026, 3, 20, 12),
        endsAt: DateTime(2026, 3, 20, 14),
        place: 'Lower field',
        createdBy: Cast.okafor,
        audience: class8B,
      );
      s.community.reply(event.id, Cast.maya, Rsvp.going);
    });

    testWidgets('is not said to be gone', (tester) async {
      s.directory.moveToClass(Cast.maya, '8A');
      for (final (feature, id) in [
        (Feature.notices, notice.id),
        (Feature.calendar, event.id),
      ]) {
        await openPage(tester, s, feature, as: Cast.maya, arg: id);
        expect(find.textContaining('8B'), findsOneWidget);
        expect(find.textContaining(RegExp('taken down|removed')), findsNothing);
      }
    });

    testWidgets('does not count on them any more', (tester) async {
      await openPage(
        tester,
        s,
        Feature.calendar,
        as: Cast.okafor,
        arg: event.id,
      );
      expect(find.text('1 going'), findsOneWidget);
      s.directory.moveToClass(Cast.maya, '8A');
      await settle(tester);
      expect(find.text('No replies yet.'), findsOneWidget);
      s.directory.moveToClass(Cast.maya, '8B');
      await settle(tester);
      expect(find.text('1 going'), findsOneWidget);
    });
  });

  group('a message in a group', () {
    late ChatThread group;
    setUp(() {
      group = s.chat.createGroup('Science fair', [
        Cast.okafor,
        Cast.maya,
        Cast.leo,
      ]);
      s.chat.send(group.id, Cast.okafor, 'Bring your boards');
    });

    testWidgets('is seen once everyone who is still there has read it', (
      tester,
    ) async {
      await openPage(tester, s, Feature.chat, as: Cast.okafor, arg: group.id);
      s.chat.markRead(group.id, Cast.maya);
      await settle(tester, 600);
      expect(find.text('Seen'), findsNothing);
      s.directory.setActive(Cast.leo, active: false);
      await settle(tester, 600);
      expect(find.text('Seen'), findsOneWidget);
    });

    testWidgets('is not said to be seen when they all left without a look', (
      tester,
    ) async {
      s.directory
        ..setActive(Cast.maya, active: false)
        ..setActive(Cast.leo, active: false);
      await openPage(tester, s, Feature.chat, as: Cast.okafor, arg: group.id);
      expect(find.text('Bring your boards'), findsOneWidget);
      expect(find.text('Seen'), findsNothing);
    });
  });

  testWidgets(
    'news of a question from someone who has left asks for no answer',
    (tester) async {
      s.directory.setActive(Cast.maya, active: false);
      await openPage(
        tester,
        s,
        Feature.questions,
        as: Cast.okafor,
        arg: 'ask-1',
      );
      expect(find.textContaining('Send to'), findsNothing);
      await press(tester, find.text('See all questions'));
      expect(find.text('2 waiting for an answer'), findsOneWidget);
    },
  );

  group('while a class has no class teacher, nobody is called that', () {
    setUp(() => s.directory.setActive(Cast.okafor, active: false));

    for (final (where, who, feature, arg) in [
      ('on the profile of a student', Cast.maya, Feature.profile, null),
      (
        'on their page for staff',
        Cast.petrov,
        Feature.studentProfile,
        Cast.maya,
      ),
    ]) {
      testWidgets(where, (tester) async {
        await openPage(
          tester,
          s,
          feature,
          as: who,
          arg: arg,
          size: const Size(390, 3200),
        );
        expect(find.text('Class teacher'), findsOneWidget);
        expect(find.text('Dr Cho'), findsNothing);
        expect(find.text('Dr Cho, for now'), findsOneWidget);
      });
    }

    testWidgets('at the front desk', (tester) async {
      await openPage(tester, s, Feature.lateLog, as: Cast.mbeki);
      final page = tester.element(find.byType(PageFrame));
      unawaited(showLateness(page, s.directory.student(Cast.maya)));
      await settle(tester, 900);
      expect(find.text('Dr Cho'), findsOneWidget);
      expect(find.text('Class teacher'), findsNothing);
      expect(find.text('Looks after 8B for now'), findsOneWidget);
    });

    for (final (reader, who) in [
      ('the principal', Cast.cho),
      ('a colleague', Cast.petrov),
    ]) {
      testWidgets('or asked for its register, as $reader sees it', (
        tester,
      ) async {
        s.session.signInAs(who);
        useScreen(tester, Screens.phone);
        await pumpPage(tester, s, const ClassAttendance(classId: '8B'));
        await settle(tester);
        expect(find.text('Not taken yet today'), findsOneWidget);
        expect(find.text('No class teacher'), findsOneWidget);
        expect(find.textContaining('Dr Cho'), findsNothing);
        expect(find.textContaining('Your 20 students'), findsNothing);
      });
    }

    testWidgets('on a printed report', (tester) async {
      await openPage(tester, s, Feature.reportCard, as: Cast.anita);
      final data = ReportCardData.of(
        tester.element(find.byType(PageFrame)),
        s.directory.student(Cast.maya),
        s.exams.exam('ex-mid'),
      );
      expect(data.principal, 'Dr Cho');
      expect(data.teacher, isNull);
    });

    testWidgets('to a student who has stormy days', (tester) async {
      final (s, wait) = tickingSchool();
      s.learning.logMood(Cast.maya, 1);
      wait(const Duration(days: 1));
      s.learning.logMood(Cast.maya, 1);
      s.directory.setActive(Cast.okafor, active: false);
      await openPage(tester, s, Feature.mood, as: Cast.maya);
      expect(find.text('2 stormy days in a row'), findsOneWidget);
      expect(find.textContaining('is your class teacher'), findsNothing);
      expect(button('Write to Dr Cho'), findsOneWidget);
    });
  });

  testWidgets('a copied message says so above the box to reply in', (
    tester,
  ) async {
    final messenger = tester.binding.defaultBinaryMessenger
      ..setMockMethodCallHandler(SystemChannels.platform, (_) async => null);
    addTearDown(
      () => messenger.setMockMethodCallHandler(SystemChannels.platform, null),
    );
    final thread = s.chat
        .threadsFor(Cast.maya)
        .firstWhere((t) => t.messages.last.senderId != Cast.maya);
    await openPage(
      tester,
      s,
      Feature.chat,
      as: Cast.maya,
      arg: thread.id,
      size: Screens.phone,
    );
    await tester.longPress(find.text(thread.messages.last.text));
    await settle(tester, 700);
    expect(
      tester.getRect(find.text('Message copied')).bottom,
      lessThan(tester.getRect(find.text('Thank you')).top),
    );
  });
}
