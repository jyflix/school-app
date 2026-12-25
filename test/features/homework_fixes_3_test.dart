import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:school_app/app/nav.dart';
import 'package:school_app/core/core.dart';
import 'package:school_app/data/data.dart';
import 'package:school_app/features/homework/set_form.dart';

import '../crawl/crawl.dart';
import '../support/harness.dart';

const _reader = Reader('a phone', Screens.phone);

Future<void> _open(WidgetTester tester, String link) async {
  final context = tester
      .state<NavigatorState>(find.byType(Navigator).last)
      .context;
  context.openLink(link);
  await settle(tester, 1200);
}

Future<void> _back(WidgetTester tester) async {
  tester.state<NavigatorState>(find.byType(Navigator).last).pop();
  await settle(tester, 800);
}

Future<void> _signIn(WidgetTester tester, School school, String who) async {
  school.session.signInAs(who);
  await settle(tester, 1500);
}

Future<void> _press(WidgetTester tester, Finder what) async {
  // In the middle, clear of the bars at the top and the bottom.
  await Scrollable.ensureVisible(tester.element(what), alignment: .5);
  await tester.pump();
  await tester.tap(what);
  await settle(tester, 700);
}

Finder _field(String label) => find.descendant(
  of: find.byWidgetPredicate((w) => w is AppField && w.label == label),
  matching: find.byType(TextField),
);

/// Due the day after tomorrow, a Thursday.
Homework _set(School school) => school.homework.assign(
  classId: '8B',
  subjectId: 'science',
  teacherId: Cast.okafor,
  title: 'Why the sky is blu',
  brief: 'Explain it to someone in Grade 5.',
  dueOn: DateTime(2026, 3, 19, 9, 5),
);

void main() {
  setUpAll(loadAppFonts);

  group('homework that is set', () {
    testWidgets('can be corrected, and only a new day is news', (tester) async {
      final school = await openApp(tester, Role.student, _reader);
      final homework = _set(school);
      Homework now() => school.homework.byId(homework.id);
      List<AppAlert> news(String who) => [
        for (final a in school.inbox.forPerson(who))
          if (a.title.startsWith('New day for')) a,
      ];
      // Maya and her mother have both opened it.
      await _open(tester, 'homework:${homework.id}');
      await _signIn(tester, school, Cast.anita);
      await _open(tester, 'homework:${homework.id}/${Cast.maya}');

      await _signIn(tester, school, Cast.okafor);
      await _open(tester, 'homework:${homework.id}');
      await _press(tester, find.text('Change this homework'));
      // The form it was set with, filled in.
      expect(find.byType(SetForm), findsOneWidget);
      expect(find.text('Grade 8B, Science'), findsWidgets);
      expect(find.text('Why the sky is blu'), findsWidgets);
      expect(find.text('Explain it to someone in Grade 5.'), findsOneWidget);
      expect(find.textContaining('By 9:05'), findsOneWidget);
      await shot(tester, 'change-form');
      await tester.enterText(_field('Title'), 'Why the sky is blue');
      await tester.tap(find.text('Save changes'));
      await settle(tester, 900);
      expect(now().title, 'Why the sky is blue');
      expect(now().dueOn, homework.dueOn);
      expect(find.byType(SetForm), findsNothing);
      expect(find.text('Why the sky is blue'), findsWidgets);
      expect(news(Cast.maya), isEmpty);
      expect(news(Cast.anita), isEmpty);

      await _press(tester, find.text('Change this homework'));
      await _press(tester, find.byType(DateField));
      await chooseDay(tester, DateTime(2026, 3, 24));
      expect(
        find.text('Students and parents who have seen it will be told.'),
        findsOneWidget,
      );
      await shot(tester, 'change-day');
      await tester.tap(find.text('Save changes'));
      await settle(tester, 900);
      expect(sameDay(now().dueOn, DateTime(2026, 3, 24)), isTrue);
      expect(news(Cast.maya).single.title, 'New day for Science homework');

      await _signIn(tester, school, Cast.anita);
      await _open(tester, news(Cast.anita).single.link!);
      expect(find.textContaining('Due Tue 24 Mar'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    testWidgets('can only be due later once some of it is in', (tester) async {
      final school = await openApp(tester, Role.teacher, _reader);
      final homework = _set(school);
      school.homework.submit(homework.id, Cast.maya, text: 'Blue scatters.');
      await _open(tester, 'homework:${homework.id}');
      expect(find.text('Take this homework back'), findsNothing);
      await _press(tester, find.text('Change this homework'));
      expect(
        find.text(
          'Some of 8B have handed it in, so the points stay and it can only be '
          'due later.',
        ),
        findsOneWidget,
      );
      expect(find.byType(CountField), findsNothing);
      await shot(tester, 'change-begun');
      await _press(tester, find.byType(DateField));
      // The day before cannot be picked. The calendar stays open.
      await chooseDay(tester, DateTime(2026, 3, 18));
      expect(find.byType(MonthGrid), findsOneWidget);
      await chooseDay(tester, DateTime(2026, 3, 20));
      await tester.tap(find.text('Save changes'));
      await settle(tester, 900);
      expect(
        sameDay(school.homework.byId(homework.id).dueOn, DateTime(2026, 3, 20)),
        isTrue,
      );
      expect(tester.takeException(), isNull);
    });

    testWidgets('can be taken back until someone hands it in', (tester) async {
      final school = await openApp(tester, Role.student, _reader);
      final homework = _set(school);
      await _open(tester, 'homework:${homework.id}');
      school.homework.saveDraft(homework.id, Cast.maya, text: 'Light is');

      await _signIn(tester, school, Cast.okafor);
      await _open(tester, 'homework');
      await _press(tester, find.text(homework.title));
      await _press(tester, find.text('Take this homework back'));
      await shot(tester, 'take-back');
      expect(
        find.textContaining('1 student has started, and what they wrote goes'),
        findsOneWidget,
      );
      await tester.tap(find.text('Keep it'));
      await settle(tester, 700);
      expect(school.homework.find(homework.id), isNotNull);
      await _press(tester, find.text('Take this homework back'));
      await tester.tap(find.text('Take it back'));
      for (var i = 0; i < 12; i++) {
        await tester.pump(const Duration(milliseconds: 80));
        // The page never says that its own homework is gone.
        expect(find.text('That homework is gone'), findsNothing);
      }
      await settle(tester, 900);
      expect(school.homework.find(homework.id), isNull);
      expect(find.text('Set by you'), findsOneWidget);
      expect(find.text(homework.title), findsNothing);
      expect(
        school.inbox.forPerson(Cast.maya).first.title,
        'Science homework was taken back',
      );
      expect(tester.takeException(), isNull);
    });

    testWidgets('can be undone straight away', (tester) async {
      final school = await openApp(tester, Role.teacher, _reader);
      final before = school.inbox.forPerson(Cast.maya).length;
      final set = school.homework.forTeacher(Cast.okafor).length;
      await _open(tester, 'homework');
      await tester.tap(find.text('Set homework'));
      await settle(tester, 900);
      await _press(tester, find.text('8B'));
      await tester.enterText(_field('Title'), 'Meant for 7A');
      await tester.enterText(_field('What to do'), 'Oh dear.');
      await settle(tester, 400);
      await tester.tap(find.text('Set for 8B'));
      await settle(tester, 700);
      expect(find.text('Set for 20 students in 8B'), findsOneWidget);
      expect(find.text('Meant for 7A'), findsOneWidget);
      await shot(tester, 'set-undo');
      await tester.tap(find.text('Undo'));
      await settle(tester, 700);
      expect(find.text('Meant for 7A'), findsNothing);
      expect(school.homework.forTeacher(Cast.okafor), hasLength(set));
      expect(school.inbox.forPerson(Cast.maya), hasLength(before));
    });
  });

  testWidgets('whoever gets the lessons has the homework that came with them', (
    tester,
  ) async {
    final school = await openApp(tester, Role.student, _reader);
    final homework = _set(school);
    school.homework.submit(homework.id, Cast.maya, text: 'Blue scatters.');
    school.directory.setActive(Cast.okafor, active: false);

    // Nobody has the lessons yet, and nobody is promised.
    await _open(tester, 'homework:${homework.id}');
    expect(find.text('Handed in'), findsOneWidget);
    expect(find.textContaining('Okafor'), findsNothing);
    expect(
      find.text(
        'Your next Science teacher will mark it, and you will see the marks '
        'here.',
      ),
      findsOneWidget,
    );
    await shot(tester, 'nobody-yet');
    await _back(tester);
    await _open(tester, 'homework');
    await tester.tap(find.text('Handed in'));
    await settle(tester, 900);
    expect(find.text('Handed in today'), findsOneWidget);
    await shot(tester, 'nobody-yet-list');

    for (final l in school.timetable.lessonsLeftBehind) {
      if (l.classId == '8B') {
        school.timetable.setLesson(l.copyWith(teacherId: Cast.reyes));
      }
    }
    final reyes = school.directory.nameOf(Cast.reyes);
    await settle(tester, 400);
    expect(find.text('With $reyes, handed in today'), findsOneWidget);

    await _signIn(tester, school, Cast.reyes);
    await _open(tester, 'homework');
    expect(find.text('Set by Mr Okafor'), findsOneWidget);
    await shot(tester, 'taken-over');
    await _press(tester, find.text(homework.title));
    expect(find.text('Mark 1 page'), findsOneWidget);
    await tester.tap(find.text('Mark 1 page'));
    await settle(tester, 1200);
    expect(find.text('Return to Maya'), findsOneWidget);
    school.homework.returnWork(
      homework.id,
      Cast.maya,
      score: 17,
      comment: 'Lovely.',
    );

    await _signIn(tester, school, Cast.maya);
    await _open(tester, 'homework:${homework.id}');
    expect(
      find.bySemanticsLabel(
        RegExp('Marked 17 out of 20. Lovely. $reyes, today'),
      ),
      findsOneWidget,
    );
    expect(tester.takeException(), isNull);
  });

  testWidgets('before a teacher is marked as left, it says where their homework '
      'goes', (tester) async {
    final school = await openApp(tester, Role.admin, _reader);
    const line =
        'Homework they have not marked goes to whoever teaches the class next.';
    for (final (who, some) in [(Cast.okafor, true), (Cast.brown, false)]) {
      expect(school.homework.toMark(who).isNotEmpty, some);
      await _open(tester, 'people:$who');
      await _press(tester, find.widgetWithText(AppButton, 'Mark as left'));
      expect(find.textContaining(line), some ? findsOneWidget : findsNothing);
      if (some) await shot(tester, 'leaving');
      await tester.tap(find.text('Cancel'));
      await settle(tester, 700);
      await _back(tester);
    }
  });

  testWidgets('a language keeps its capital', (tester) async {
    final school = await openApp(tester, Role.teacher, _reader);
    await _signIn(tester, school, Cast.moreno);
    await _open(tester, 'homework:new-8B');
    expect(find.textContaining('when their Spanish lesson'), findsOneWidget);
    await _press(tester, find.byType(DateField));
    // No Spanish on Mondays.
    final free = [
      for (var d = DateTime(2026, 3, 18); d.day < 28; d = addDays(d, 1))
        if (isSchoolDay(d) &&
            !school.timetable
                .classDay('8B', d)
                .any((l) => l.lesson.subjectId == 'spanish'))
          d,
    ].first;
    await chooseDay(tester, free);
    expect(find.textContaining('8B has no Spanish that day'), findsOneWidget);
  });
}
