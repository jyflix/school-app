import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:school_app/app/nav.dart';
import 'package:school_app/data/data.dart';
import 'package:school_app/features/homework/bits.dart';
import 'package:school_app/features/homework/set_form.dart';

import '../crawl/crawl.dart';
import '../support/harness.dart';

const _phone = Reader('a phone', Screens.phone);

NavigatorState _navigator(WidgetTester tester) =>
    tester.state<NavigatorState>(find.byType(Navigator).last);

Future<void> _open(WidgetTester tester, String link) async {
  _navigator(tester).context.openLink(link);
  await settle(tester, 1200);
}

Future<void> _press(WidgetTester tester, Finder what) async {
  await Scrollable.ensureVisible(tester.element(what), alignment: .5);
  await tester.pump();
  await tester.tap(what);
  await settle(tester, 900);
}

Future<void> _signIn(WidgetTester tester, School school, String who) async {
  school.session.signInAs(who);
  await settle(tester, 1500);
}

Homework _set(School school, {String classId = '8B'}) => school.homework.assign(
  classId: classId,
  subjectId: 'science',
  teacherId: classId == '8B' ? Cast.okafor : Cast.diallo,
  title: 'Why the sky is blue',
  brief: 'Explain it to someone in Grade 5.',
  dueOn: DateTime(2026, 3, 19, 9, 5),
);

void main() {
  setUpAll(loadAppFonts);

  group('news of homework', () {
    testWidgets('leads somewhere, also after a change of class', (
      tester,
    ) async {
      final school = await openApp(tester, Role.student, _phone);
      final homework = _set(school);
      school.homework
        ..markSeen(homework.id, Cast.maya, Cast.anita)
        ..nudge(homework.id);
      school.directory.moveToClass(Cast.maya, '8A');
      for (final person in [Cast.maya, Cast.anita]) {
        await _signIn(tester, school, person);
        final news = [
          for (final a in school.inbox.forPerson(person))
            if (a.kind == AlertKind.homework || a.kind == AlertKind.grade) a,
        ];
        expect(news, isNotEmpty);
        for (final a in news) {
          await _open(tester, a.link!);
          expect(find.byType(GonePage), findsNothing, reason: a.title);
          _navigator(tester).pop();
          await settle(tester, 700);
        }
      }
    });

    testWidgets('that was taken back leads to the child it was for', (
      tester,
    ) async {
      final school = await openApp(tester, Role.parent, _phone);
      final homework = _set(school, classId: '5A');
      school.homework
        ..markSeen(homework.id, Cast.leo, Cast.anita)
        ..takeBack(homework.id);
      expect(school.session.focusStudent.id, Cast.maya);
      final news = school.inbox.forPerson(Cast.anita).first;
      expect(news.title, "Leo's Science homework was taken back");
      await _open(tester, news.link!);
      expect(school.session.focusStudent.id, Cast.leo);
      expect(
        find.descendant(of: topPage, matching: find.text('Leo Fernandes')),
        findsWidgets,
      );
    });
  });

  testWidgets('a form for homework that is taken back meanwhile says so', (
    tester,
  ) async {
    final school = await openApp(tester, Role.teacher, _phone);
    final homework = _set(school);
    await _open(tester, 'homework:${homework.id}');
    await _press(tester, find.text('Change this homework'));
    await tester.enterText(
      find.widgetWithText(TextField, homework.title),
      'Why the sky is dark at night',
    );
    await settle(tester, 300);
    // The message that it was set still has its Undo.
    school.homework.takeBack(homework.id);
    await settle(tester, 700);
    expect(
      find.descendant(
        of: topPage,
        matching: find.text('That homework is gone'),
      ),
      findsOneWidget,
    );
    expect(find.text('Save changes'), findsNothing);
    // There is nothing left to lose, so going back asks nothing.
    await _navigator(tester).maybePop();
    await settle(tester, 700);
    expect(find.byType(SetForm), findsNothing);
    expect(tester.takeException(), isNull);
  });
}
