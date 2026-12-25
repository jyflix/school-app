import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:school_app/app/app.dart';
import 'package:school_app/app/nav.dart';
import 'package:school_app/app/pages.dart';
import 'package:school_app/core/core.dart';
import 'package:school_app/data/data.dart';
import 'package:school_app/features/account/id_card.dart';
import 'package:school_app/features/account/inbox.dart';
import 'package:school_app/features/account/profile.dart';
import 'package:school_app/features/account/student_today.dart';

import '../support/harness.dart';

void main() {
  setUpAll(loadAppFonts);

  group('phone number', () {
    Future<School> open(WidgetTester tester) async {
      useScreen(tester, Screens.phone);
      final s = demoSchool();
      await pumpPage(tester, s, const ProfilePage());
      await settle(tester);
      await tester.tap(find.text('Change phone'));
      await settle(tester, 900);
      return s;
    }

    testWidgets('saves and the page goes on', (tester) async {
      final s = await open(tester);
      await tester.enterText(find.byType(TextField), '555 0100 200');
      await tester.pump();
      await tester.tap(find.text('Save'));
      await settle(tester, 1200);
      expect(tester.takeException(), isNull);
      expect(s.directory.student(Cast.maya).phone, '555 0100 200');
      expect(find.text('555 0100 200'), findsOneWidget);
    });

    testWidgets('can be left without saving', (tester) async {
      final s = await open(tester);
      final before = s.directory.student(Cast.maya).phone;
      await tester.enterText(find.byType(TextField), '555 0100 200');
      await tester.tapAt(const Offset(195, 60));
      await settle(tester, 1200);
      expect(tester.takeException(), isNull);
      expect(s.directory.student(Cast.maya).phone, before);
    });
  });

  group('notifications', () {
    testWidgets('can be removed without a swipe', (tester) async {
      final semantics = tester.ensureSemantics();
      useScreen(tester, const Size(390, 1600));
      final s = demoSchool();
      await pumpPage(tester, s, const InboxPage());
      await settle(tester);
      final top = s.inbox.forPerson(Cast.maya).first;
      tester.semantics.customAction(
        find.semantics
            .byPredicate(
              (n) =>
                  !n.isMergedIntoParent &&
                  n.getSemanticsData().label.contains(top.title),
            )
            .first,
        const CustomSemanticsAction(label: 'Remove'),
      );
      await settle(tester, 600);
      expect(
        s.inbox.forPerson(Cast.maya).map((a) => a.id),
        isNot(contains(top.id)),
      );
      expect(tester.takeException(), isNull);
      semantics.dispose();
    });

    testWidgets('those that were read can be cleared, and put back', (
      tester,
    ) async {
      useScreen(tester, const Size(390, 1600));
      final s = demoSchool();
      s.session.signInAs(Cast.maya);
      s.inbox.markRead(s.inbox.forPerson(Cast.maya).first.id);
      final before = [for (final a in s.inbox.forPerson(Cast.maya)) a.id];
      final unread = s.inbox.unread(Cast.maya);
      await pumpPage(tester, s, const InboxPage());
      await settle(tester);
      await shot(tester, 'inbox');
      await tester.tap(find.text('Clear ${before.length - unread} read'));
      await settle(tester, 600);
      expect(s.inbox.forPerson(Cast.maya), hasLength(unread));
      expect(s.inbox.unread(Cast.maya), unread);
      await tester.tap(find.text('Undo'));
      await settle(tester, 600);
      expect([for (final a in s.inbox.forPerson(Cast.maya)) a.id], before);
    });
  });

  group('Later today', () {
    Future<School> at(
      WidgetTester tester,
      DateTime when, [
      void Function(School s)? first,
    ]) async {
      useScreen(tester, const Size(390, 2400));
      final s = demoSchool(when);
      first?.call(s);
      await pumpPage(tester, s, const StudentToday());
      await settle(tester);
      expect(tester.takeException(), isNull);
      return s;
    }

    DateTime day(int hour, int minute, {int date = 17}) =>
        DateTime(2026, 3, date, hour, minute);

    testWidgets('offers lunch until it is served', (tester) async {
      await at(tester, day(11, 39));
      expect(find.text('Order lunch'), findsOneWidget);
      await at(tester, day(11, 40));
      expect(find.text('Order lunch'), findsNothing);
    });

    testWidgets('shows what was ordered until lunch is over', (tester) async {
      useScreen(tester, const Size(390, 2400));
      final (s, wait) = tickingSchool(day(11, 0));
      s.canteen.order(Cast.maya, s.clock.today, [
        s.canteen
            .menuOn(s.clock.today)
            .firstWhere((d) => s.canteen.conflicts(d, Cast.maya).isEmpty)
            .id,
      ]);
      Future<void> look() async {
        await pumpPage(tester, s, StudentToday(key: UniqueKey()));
        await settle(tester);
      }

      wait(const Duration(hours: 1));
      await look();
      expect(find.text('Lunch at 11:40 am'), findsOneWidget);
      wait(const Duration(minutes: 75));
      await look();
      expect(find.text('Lunch at 11:40 am'), findsNothing);
    });

    testWidgets('is empty in the evening and at the weekend', (tester) async {
      await at(tester, day(20, 30));
      expect(find.text('Later today'), findsNothing);
      await at(tester, day(10, 24, date: 21));
      expect(find.text('Later today'), findsNothing);
    });

    testWidgets('drops the bus once they are off it', (tester) async {
      void ride(School s) {
        s.transport.start('north', TripRun.afternoon);
        final t = s.transport.trip('north', TripRun.afternoon);
        s.transport.toggleBoarded(t, Cast.maya);
      }

      final s = await at(tester, day(14, 50), ride);
      expect(find.text('On the way'), findsOneWidget);
      s.transport.toggleDropped(
        s.transport.trip('north', TripRun.afternoon),
        Cast.maya,
      );
      await settle(tester, 500);
      expect(find.text('On the way'), findsNothing);
    });

    testWidgets('says who is collecting them early', (tester) async {
      late GatePass pass;
      final s = await at(tester, day(10, 24), (s) {
        pass = s.frontDesk.createPass(
          studentId: Cast.maya,
          createdBy: Cast.anita,
          pickupBy: 'Rosa Fernandes',
          relation: 'Aunt',
          pickupAt: day(13, 0),
          reason: 'Dentist',
        );
      });
      expect(find.text('Leaving at 1:00 pm'), findsOneWidget);
      expect(
        find.text('Meet Rosa Fernandes at the front desk.'),
        findsOneWidget,
      );
      expect(find.textContaining(' bus'), findsNothing);
      s.frontDesk.release(pass.id);
      await settle(tester, 500);
      expect(find.text('Leaving at 1:00 pm'), findsNothing);
      expect(find.text('Later today'), findsNothing);
    });
  });

  group('ID card', () {
    testWidgets('stays in its place while it turns and tilts', (tester) async {
      useScreen(tester, Screens.phone);
      await pumpPage(tester, demoSchool(), const IdCardPage());
      await settle(tester);
      final place = tester.getRect(find.byType(Flip));

      /// Where all four corners of the visible side are on the screen.
      void inside(String when) {
        final box = tester.renderObject<RenderBox>(
          find
              .descendant(
                of: find.byType(Flip),
                matching: find.byType(AspectRatio),
              )
              .first,
        );
        final size = box.size;
        for (final corner in [
          Offset.zero,
          Offset(size.width, 0),
          Offset(0, size.height),
          Offset(size.width, size.height),
        ]) {
          final at = box.localToGlobal(corner);
          expect(place.inflate(.5).contains(at), isTrue, reason: '$when: $at');
        }
      }

      await tester.tap(find.text('Show the code'));
      for (var ms = 0; ms < 700; ms += 40) {
        await tester.pump(const Duration(milliseconds: 40));
        inside('$ms ms');
        if (ms % 120 == 0) await shot(tester, 'turn-$ms');
      }
      final g = await tester.startGesture(place.center);
      for (var i = 0; i < 8; i++) {
        await g.moveBy(const Offset(18, 18));
        await tester.pump(const Duration(milliseconds: 16));
        inside('tilt $i');
      }
      await shot(tester, 'tilt');
      await g.up();
      await settle(tester, 900);
      expect(tester.takeException(), isNull);
    });

    testWidgets('does not build the page again as it tilts', (tester) async {
      useScreen(tester, Screens.phone);
      await pumpPage(tester, demoSchool(), const IdCardPage());
      await settle(tester);
      final before = tester.widget(find.byType(PageFrame));
      final g = await tester.startGesture(tester.getCenter(find.byType(Flip)));
      await g.moveBy(const Offset(40, 10));
      await tester.pump();
      await g.moveBy(const Offset(40, 10));
      await tester.pump();
      await g.up();
      await settle(tester, 300);
      expect(tester.widget(find.byType(PageFrame)), same(before));
    });
  });

  testWidgets('a weather tapped on Today keeps the note of the day', (
    tester,
  ) async {
    useScreen(tester, const Size(390, 2400));
    final s = demoSchool()..session.signInAs(Cast.maya);
    s.session.learnSun();
    s.learning.logMood(Cast.maya, 2, note: 'Long day');
    await tester.pumpWidget(SundialApp(school: s));
    await settle(tester);
    await tester.tap(find.text('Sunny'));
    await settle(tester, 400);
    final entry = s.learning.moodOn(Cast.maya, s.clock.today)!;
    expect((entry.level, entry.note), (5, 'Long day'));
  });

  testWidgets('More counts the slips of all their children', (tester) async {
    useScreen(tester, const Size(390, 2400));
    final s = demoSchool();
    await pumpPage(
      tester,
      s,
      appPages.build(Feature.more, null),
      role: Role.parent,
    );
    await settle(tester);
    final all = [
      for (final c in s.directory.childrenOf(Cast.anita))
        ...s.family.unsigned(c.id),
    ].length;
    expect(all, greaterThan(s.family.unsigned(Cast.maya).length));
    expect(
      find.bySemanticsLabel('${Feature.consents.title}, $all to sign'),
      findsOneWidget,
    );
  });
}
