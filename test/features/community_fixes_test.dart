import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:school_app/app/nav.dart';
import 'package:school_app/app/pages.dart';
import 'package:school_app/data/data.dart';
import 'package:school_app/features/community/new_event_page.dart';
import 'package:school_app/features/community/new_notice_page.dart';

import '../support/harness.dart';

Future<void> _tap(WidgetTester tester, Finder finder) async {
  await tester.ensureVisible(finder.first);
  await settle(tester, 300);
  await tester.tap(finder.first);
  await settle(tester, 900);
}

void main() {
  setUpAll(loadAppFonts);

  group('an event someone added for others', () {
    late School s;
    late SchoolEvent event;
    setUp(() {
      s = demoSchool();
      event = s.community.createEvent(
        title: 'Science club night',
        about: 'Bring a torch.',
        kind: EventKind.academic,
        startsAt: tuesday.add(const Duration(days: 1)),
        endsAt: tuesday.add(const Duration(days: 1, hours: 1)),
        place: 'Lab 2',
        createdBy: Cast.okafor,
        audience: const Audience(roles: {Role.student}, classIds: {'8B'}),
      );
      s.community.reply(event.id, Cast.maya, Rsvp.going);
    });

    testWidgets('opens for them, says who is coming, and can be removed', (
      tester,
    ) async {
      useScreen(tester, Screens.phone);
      await pumpPage(
        tester,
        s,
        appPages.build(Feature.calendar, event.id),
        role: Role.teacher,
      );
      await settle(tester);
      expect(find.text('Who is coming'), findsOneWidget);
      expect(find.text('Not going'), findsNothing);
      expect(find.text('1 going'), findsOneWidget);
      await shot(tester, 'event-own');
      await _tap(tester, roundButton('Remove event'));
      await _tap(tester, find.text('Remove'));
      expect(s.community.event(event.id), isNull);
    });

    for (final dark in [false, true]) {
      testWidgets('keeps its words whole in large text, dark: $dark', (
        tester,
      ) async {
        useScreen(tester, Screens.small);
        await pumpPage(
          tester,
          s,
          appPages.build(Feature.calendar, event.id),
          textScale: 1.6,
          brightness: dark ? Brightness.dark : Brightness.light,
        );
        await settle(tester);
        await shot(tester, 'event-small${dark ? '-dark' : ''}');
        final words = tester.renderObject<RenderBox>(find.text('Tomorrow'));
        expect(words.size.height, lessThan(60));
        expect(find.text('Are you coming?'), findsOneWidget);
      });
    }
  });

  testWidgets('a new event late in the day does not start in the past', (
    tester,
  ) async {
    useScreen(tester, Screens.phone);
    await pumpPage(
      tester,
      demoSchool(DateTime(2026, 3, 17, 15, 20)),
      const NewEventPage(),
      role: Role.teacher,
    );
    await settle(tester);
    expect(find.text('4:00 pm'), findsOneWidget);
    expect(find.text('5:00 pm'), findsOneWidget);
  });

  group('who something is for', () {
    late School s;
    setUp(() => s = demoSchool());

    Future<void> write(WidgetTester tester, Role role) async {
      useScreen(tester, Screens.phone);
      await pumpPage(
        tester,
        s,
        Builder(
          builder: (context) => TextButton(
            onPressed: () => context.push<void>(const NewNoticePage()),
            child: const Text('Write'),
          ),
        ),
        role: role,
      );
      await _tap(tester, find.text('Write'));
      final fields = find.byType(TextField);
      await tester.enterText(fields.at(0), 'Bring your boots');
      await tester.enterText(fields.at(1), 'We are going outside.');
    }

    Notice posted() => s.community
        .noticesFor(s.session.me.id)
        .firstWhere((n) => n.title == 'Bring your boots');

    testWidgets('starts on a teacher\'s own class', (tester) async {
      await write(tester, Role.teacher);
      await _tap(tester, find.text('Post notice'));
      expect(posted().audience.classIds, {'8B'});
    });

    testWidgets('no class chosen is not the whole school', (tester) async {
      await write(tester, Role.teacher);
      await _tap(tester, find.text('8B'));
      expect(find.textContaining('Reaches'), findsNothing);
      await shot(tester, 'notice-no-class');
      await _tap(tester, find.text('Post notice'));
      expect(find.text('Choose at least one class.'), findsWidgets);
      expect(
        s.community.noticesFor(Cast.okafor).map((n) => n.title),
        isNot(contains('Bring your boots')),
      );
    });

    testWidgets('the office can ask for some classes and must say which', (
      tester,
    ) async {
      await write(tester, Role.admin);
      await _tap(tester, find.text('Only some classes'));
      await _tap(tester, find.text('Post notice'));
      expect(
        s.community.noticesFor(Cast.cho).map((n) => n.title),
        isNot(contains('Bring your boots')),
      );
      await _tap(tester, find.text('8B'));
      await _tap(tester, find.text('Post notice'));
      expect(posted().audience.classIds, {'8B'});
      expect(
        s.community.noticesFor(Cast.leo).map((n) => n.title),
        isNot(contains('Bring your boots')),
      );
    });
  });

  group('lost and found at the front desk', () {
    for (final (size, scale, dark) in [
      (Screens.phone, 1.0, false),
      (Screens.phone, 1.0, true),
      (Screens.small, 1.6, false),
    ]) {
      testWidgets('hands a claimed thing over, $size, dark: $dark', (
        tester,
      ) async {
        final s = demoSchool();
        useScreen(tester, size);
        s.community.claim('lost-2', Cast.maya);
        final name = s.community.lostItems
            .firstWhere((i) => i.id == 'lost-2')
            .name;
        bool hangs() => s.community.lostItems.any((i) => i.id == 'lost-2');
        await pumpPage(
          tester,
          s,
          appPages.build(Feature.lostFound),
          role: Role.frontDesk,
          textScale: scale,
          brightness: dark ? Brightness.dark : Brightness.light,
        );
        await settle(tester);
        await _tap(tester, find.text(name));
        await shot(tester, 'lost-claimed-${size.width.toInt()}-$dark');
        await _tap(tester, find.text('Handed over'));
        expect(tester.takeException(), isNull);
        expect(hangs(), isFalse);
        await shot(tester, 'lost-handed-${size.width.toInt()}-$dark');
        await _tap(tester, find.text('Undo'));
        expect(hangs(), isTrue);

        await _tap(tester, find.text(name));
        await _tap(tester, find.text('Not theirs, put it back'));
        expect(
          s.community.lostItems.firstWhere((i) => i.id == 'lost-2').status,
          LostStatus.found,
        );
      });
    }

    testWidgets('nobody else can hand things over', (tester) async {
      final s = demoSchool();
      useScreen(tester, Screens.phone);
      s.community.claim('lost-2', Cast.leo);
      await pumpPage(tester, s, appPages.build(Feature.lostFound));
      await settle(tester);
      await _tap(tester, find.textContaining('hoodie'));
      expect(find.text('Handed over'), findsNothing);
      expect(find.text('Its owner'), findsOneWidget);
    });
  });

  group('where a student is', () {
    late School s;
    setUp(() => s = demoSchool());

    Future<void> open(WidgetTester tester, String viewer, String person) async {
      useScreen(tester, Screens.phone);
      s.session.signInAs(viewer);
      await pumpPage(tester, s, appPages.build(Feature.directory, person));
      await settle(tester);
    }

    void sick(String id) => s.frontDesk.logHealthVisit(
      studentId: id,
      complaint: 'Headache',
      care: 'Water.',
      outcome: CareOutcome.resting,
    );

    testWidgets('follows the sick bay, not the timetable', (tester) async {
      sick(Cast.maya);
      await open(tester, Cast.okafor, Cast.maya);
      expect(find.text('In the sick bay'), findsOneWidget);
      expect(find.textContaining(' until '), findsNothing);
      await shot(tester, 'person-sick');
    });

    testWidgets('follows the gate', (tester) async {
      final pass = s.frontDesk.createPass(
        studentId: Cast.maya,
        createdBy: Cast.anita,
        pickupBy: 'Rosa Fernandes',
        relation: 'Grandmother',
        pickupAt: tuesday,
        reason: 'Dentist.',
      );
      s.frontDesk.release(pass.id);
      await open(tester, Cast.okafor, Cast.maya);
      expect(find.text('Left at 10:24 am'), findsOneWidget);
    });

    testWidgets('is not for classmates when they are ill', (tester) async {
      final friend = s.directory
          .studentsIn('8B')
          .firstWhere((p) => p.id != Cast.maya);
      sick(friend.id);
      await open(tester, Cast.maya, friend.id);
      expect(find.textContaining('sick bay'), findsNothing);
      expect(find.textContaining(' until '), findsNothing);
    });
  });

  testWidgets('joining a club says when it really meets next', (tester) async {
    final s = demoSchool();
    final club = s.community.startClub(
      name: 'Kites',
      about: 'Bring string.',
      leadId: Cast.okafor,
      weekday: tuesday.weekday,
      time: 14 * 60 + 50,
      place: 'Lower field',
      capacity: 20,
    );
    useScreen(tester, Screens.phone);
    await pumpPage(tester, s, appPages.build(Feature.clubs, club.id));
    await settle(tester);
    await _tap(tester, find.text('Join the club'));
    expect(find.text('You are in. See you today at 2:50 pm.'), findsOneWidget);
    await shot(tester, 'club-joined');
  });

  testWidgets('staff are listed by last name', (tester) async {
    final s = demoSchool();
    useScreen(tester, const Size(390, 4000));
    await pumpPage(
      tester,
      s,
      appPages.build(Feature.directory),
      role: Role.admin,
    );
    await settle(tester);
    final names = [
      for (final p in s.directory.staffMembers)
        if (find.text(p.displayName).evaluate().isNotEmpty)
          (p.lastName, tester.getTopLeft(find.text(p.displayName).first).dy),
    ]..sort((a, b) => a.$2.compareTo(b.$2));
    expect(names.length, greaterThan(5));
    final last = [for (final n in names) n.$1];
    expect(last, [...last]..sort());
  });
}
