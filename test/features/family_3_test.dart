import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:school_app/app/nav.dart';
import 'package:school_app/app/pages.dart';
import 'package:school_app/data/data.dart';

import '../support/harness.dart';

Widget _page(Feature feature, [String? arg]) => appPages.build(feature, arg);

Future<void> _tap(WidgetTester tester, Finder what, {int wait = 700}) async {
  await tester.ensureVisible(what);
  await settle(tester, 300);
  await tester.tap(what);
  await settle(tester, wait);
}

Future<void> _frames(WidgetTester tester, String name, List<int> at) async {
  var passed = 0;
  for (final ms in at) {
    while (passed < ms) {
      final step = ms - passed < 50 ? ms - passed : 50;
      await tester.pump(Duration(milliseconds: step));
      passed += step;
    }
    await shot(tester, '$name-${ms.toString().padLeft(4, '0')}');
  }
}

/// The slot of a teacher at a time on the parents' evening.
MeetingSlot _slot(School school, String teacher, int hour, int minute) => school
    .family
    .slots(teacherId: teacher)
    .firstWhere((s) => s.startsAt == DateTime(2026, 3, 24, hour, minute));

/// Times a teacher still has, leaving out 4:20 when the parent is busy.
List<MeetingSlot> _free(School school, String teacher) => [
  for (final s in school.family.slots(teacherId: teacher))
    if (!s.isBooked && s.startsAt != DateTime(2026, 3, 24, 16, 20)) s,
];

String _time(MeetingSlot slot) =>
    '${slot.startsAt.hour - 12}:'
    '${slot.startsAt.minute.toString().padLeft(2, '0')} pm';

/// What a teacher's own sheet says about itself.
Finder _tally(
  School school,
  String teacher, {
  int moreBooked = 0,
  int off = 0,
}) {
  final slots = school.family.slots(teacherId: teacher);
  final booked = slots.where((s) => s.isBooked).length;
  return find.text(
    '${booked + moreBooked} families booked, '
    '${slots.length - booked - moreBooked - off} times free',
  );
}

void main() {
  setUpAll(loadAppFonts);

  group('meetings for parents', () {
    testWidgets('a picked time flies up to Your meetings', (tester) async {
      useScreen(tester, Screens.phone);
      final school = demoSchool();
      await pumpPage(
        tester,
        school,
        _page(Feature.meetings),
        role: Role.parent,
      );
      await settle(tester);
      // The one already booked comes first, then the teachers.
      expect(find.text('About Leo. Reading at home'), findsOneWidget);

      await _tap(tester, find.text('Ms Solberg'));
      final free = school.family
          .slots(teacherId: Cast.solberg)
          .lastWhere((s) => !s.isBooked);
      final time =
          '${free.startsAt.hour - 12}:'
          '${free.startsAt.minute.toString().padLeft(2, '0')} pm';
      await _tap(tester, find.text(time));
      await shot(tester, 'meet-picked');
      await tester.enterText(
        find.widgetWithText(TextField, 'You can leave this empty'),
        'History project',
      );
      await settle(tester, 300);
      await tester.ensureVisible(find.text('Book $time'));
      await settle(tester, 300);
      await tester.tap(find.text('Book $time'));
      await tester.pump();
      await _frames(tester, 'fly', [100, 300, 450, 600, 800, 1600]);

      final slot = _slot(
        school,
        Cast.solberg,
        free.startsAt.hour,
        free.startsAt.minute,
      );
      expect(slot.guardianId, Cast.anita);
      expect(slot.studentId, Cast.maya);
      expect(find.text('About Maya. History project'), findsOneWidget);
      expect(find.text('Booked'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    testWidgets('a time someone else just took is refused kindly', (
      tester,
    ) async {
      useScreen(tester, const Size(390, 1300));
      final school = demoSchool();
      await pumpPage(
        tester,
        school,
        _page(Feature.meetings),
        role: Role.parent,
      );
      await settle(tester);
      final [wanted, ..., spare] = _free(school, Cast.okafor);
      final time = _time(wanted);
      await _tap(tester, find.text('Mr Okafor'));
      await _tap(tester, find.text(time).last);
      expect(find.text('Book $time'), findsOneWidget);

      final other = school.directory.guardians.firstWhere(
        (g) => g.id != Cast.anita && g.childIds.isNotEmpty,
      );
      expect(
        school.family.book(
          wanted.id,
          guardianId: other.id,
          studentId: other.childIds.first,
        ),
        isTrue,
      );
      await settle(tester, 700);
      expect(
        find.text('$time has just gone. Pick another time.'),
        findsOneWidget,
      );
      expect(find.text('Book $time'), findsNothing);
      expect(school.family.slots(guardianId: Cast.anita), hasLength(1));
      await shot(tester, 'meet-taken');

      // Another time still works.
      await _tap(tester, find.text(_time(spare)).last);
      expect(find.textContaining('has just gone'), findsNothing);
      await _tap(tester, find.text('Book ${_time(spare)}'), wait: 1800);
      expect(school.family.slots(guardianId: Cast.anita), hasLength(2));
    });

    testWidgets('a time that clashes with another meeting is crossed out', (
      tester,
    ) async {
      useScreen(tester, const Size(390, 1300));
      final school = demoSchool();
      await pumpPage(
        tester,
        school,
        _page(Feature.meetings),
        role: Role.parent,
      );
      await settle(tester);
      // Ms Diallo has this parent at 4:20, and this teacher is free then.
      final teacher = [
        for (final t in school.timetable.teachersOf('8B')) t.teacherId,
      ].firstWhere((id) => !_slot(school, id, 16, 20).isBooked);
      await _tap(tester, find.text(school.directory.nameOf(teacher)).first);
      final clash = find.text('4:20 pm').last;
      expect(
        tester.widget<Text>(clash).style!.decoration,
        TextDecoration.lineThrough,
      );
      await tester.ensureVisible(clash);
      await settle(tester, 300);
      await tester.tap(clash);
      await settle(tester, 500);
      expect(find.text('Book 4:20 pm'), findsNothing);
      expect(find.textContaining('crossed out'), findsOneWidget);
    });

    testWidgets('cancelling asks first and frees the time', (tester) async {
      useScreen(tester, Screens.phone);
      final school = demoSchool();
      await pumpPage(
        tester,
        school,
        _page(Feature.meetings),
        role: Role.parent,
      );
      await settle(tester);
      await _tap(tester, find.text('Cancel'));
      expect(find.text('Cancel this meeting?'), findsOneWidget);
      await _tap(tester, find.text('Keep it'));
      expect(school.family.slots(guardianId: Cast.anita), hasLength(1));

      await _tap(tester, find.text('Cancel'));
      await _tap(tester, find.text('Cancel meeting'), wait: 1200);
      expect(school.family.slots(guardianId: Cast.anita), isEmpty);
      expect(_slot(school, Cast.diallo, 16, 20).isBooked, isFalse);
      expect(
        find.text('None booked. Choose a teacher below to pick a time.'),
        findsOneWidget,
      );
      expect(
        school.inbox.forPerson(Cast.diallo).first.title,
        contains('Meeting'),
      );
    });

    testWidgets('a full teacher can be asked in a message', (tester) async {
      useScreen(tester, const Size(390, 1400));
      final school = demoSchool();
      await pumpPage(
        tester,
        school,
        _page(Feature.meetings),
        role: Role.parent,
      );
      await settle(tester);
      await _tap(tester, find.text('Mr Petrov'));
      expect(
        find.textContaining('Every time Mr Petrov offered'),
        findsOneWidget,
      );
      await _tap(tester, find.text('Message Mr Petrov'), wait: 1200);
      expect(
        find.descendant(
          of: find.byType(Scaffold).last,
          matching: find.text('Mr Petrov'),
        ),
        findsWidgets,
      );
      expect(find.text('Meetings'), findsNothing);
    });
  });

  group('meetings for teachers', () {
    testWidgets('a free time comes off the sheet, and Undo puts it back', (
      tester,
    ) async {
      useScreen(tester, const Size(390, 1100));
      final school = demoSchool();
      await pumpPage(
        tester,
        school,
        _page(Feature.meetings),
        role: Role.teacher,
      );
      await settle(tester);
      final before = _tally(school, Cast.okafor);
      final after = _tally(school, Cast.okafor, off: 1);
      expect(before, findsOneWidget);
      final time = _time(_free(school, Cast.okafor).first);
      await _tap(tester, roundButton('Take $time off the sheet'));
      expect(after, findsOneWidget);
      expect(school.family.slots(teacherId: Cast.okafor), hasLength(11));
      await _tap(tester, find.text('Undo'));
      expect(school.family.slots(teacherId: Cast.okafor), hasLength(12));
      expect(before, findsOneWidget);
    });

    testWidgets('cancelling a booking can send the reason in chat', (
      tester,
    ) async {
      useScreen(tester, const Size(390, 1100));
      final school = demoSchool();
      await pumpPage(
        tester,
        school,
        _page(Feature.meetings),
        role: Role.teacher,
      );
      await settle(tester);
      final slot = school.family
          .slots(teacherId: Cast.okafor)
          .firstWhere((s) => s.isBooked);
      final parent = slot.guardianId!;
      final after = _tally(school, Cast.okafor, moreBooked: -1, off: 1);
      await _tap(tester, find.text(school.directory.nameOf(parent)).first);
      await shot(tester, 'meeting-sheet');
      await _tap(tester, find.text('Cancel this meeting'));
      await _tap(tester, find.text('I am away that day.'));
      await shot(tester, 'meeting-cancel');
      await _tap(tester, find.text('Cancel the meeting'), wait: 1200);

      // They cannot make it, so nobody else is offered the time.
      expect(
        school.family.slots(teacherId: Cast.okafor).map((s) => s.id),
        isNot(contains(slot.id)),
      );
      final thread = school.chat.openWith(Cast.okafor, parent);
      expect(thread.messages.last.text, contains('I am away that day.'));
      expect(after, findsOneWidget);
    });

    testWidgets('offering times refuses an end before the start', (
      tester,
    ) async {
      useScreen(tester, const Size(390, 1100));
      final school = demoSchool();
      await pumpPage(
        tester,
        school,
        _page(Feature.meetings),
        role: Role.teacher,
      );
      await settle(tester);
      await _tap(tester, find.text('Offer times'), wait: 1300);

      Future<void> type(String field, String hour, String minute) async {
        await _tap(tester, find.text(field));
        await _tap(tester, find.byIcon(Icons.keyboard_outlined));
        final fields = find.descendant(
          of: find.byType(Dialog),
          matching: find.byType(TextField),
        );
        await tester.enterText(fields.at(0), hour);
        await tester.enterText(fields.at(1), minute);
        await _tap(tester, find.text('OK'));
      }

      // To, before From.
      await type('4:00 pm', '2', '50');
      expect(
        find.text('The end has to be later than the start.'),
        findsOneWidget,
      );
      await _tap(tester, find.text('Offer times').last);
      expect(school.family.slots(teacherId: Cast.okafor), hasLength(12));
      await shot(tester, 'offer-refused');

      await type('2:50 pm', '3', '45');
      await _tap(tester, find.text('15 min'));
      expect(find.text('3 new times on your sheet'), findsOneWidget);
      await _tap(tester, find.text('Offer 3 times'), wait: 1500);
      final mine = school.family.slots(teacherId: Cast.okafor);
      expect(mine, hasLength(15));
      expect(mine.first.startsAt, DateTime(2026, 3, 18, 15));
      expect(mine.first.minutes, 15);
      expect(find.text('Wednesday 18 March'), findsOneWidget);
    });
  });
}
