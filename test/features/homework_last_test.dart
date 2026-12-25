import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:school_app/app/child_switch.dart';
import 'package:school_app/app/nav.dart';
import 'package:school_app/data/data.dart';
import 'package:school_app/features/homework/bits.dart';
import 'package:school_app/features/homework/marked_sheet.dart';
import 'package:school_app/features/homework/marking_sheet.dart';
import 'package:school_app/features/homework/score_ruler.dart';
import 'package:school_app/features/homework/set_form.dart';

import '../crawl/crawl.dart';
import '../support/harness.dart';
import '../support/photos.dart';

const _phone = Reader('a phone', Screens.phone);
const _small = Reader('a small phone', Screens.small, top: 20, bottom: 0);
const _calm = Reader('motion off', Screens.phone, calm: true);

NavigatorState _navigator(WidgetTester tester) =>
    tester.state<NavigatorState>(find.byType(Navigator).last);

Future<void> _open(WidgetTester tester, String link) async {
  _navigator(tester).context.openLink(link);
  await settle(tester, 1200);
}

Future<void> _show(WidgetTester tester, Finder what) async {
  await Scrollable.ensureVisible(tester.element(what), alignment: .5);
  await tester.pump();
}

Future<void> _press(WidgetTester tester, Finder what) async {
  await _show(tester, what);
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

  group('two children in one class: picking the other on the page', () {
    late School school;
    late Homework homework;

    /// Anita has both in 8B, and has looked at this homework for each.
    Future<void> prepare(WidgetTester tester) async {
      school = await openApp(tester, Role.parent, _phone);
      school.directory.moveToClass(Cast.leo, '8B');
      homework = _set(school);
      for (final child in [Cast.maya, Cast.leo]) {
        school.homework.markSeen(homework.id, child, Cast.anita);
      }
    }

    String page(String child) => 'homework:${homework.id}/$child';
    List<String?> unread() => [
      for (final a in school.inbox.forPerson(Cast.anita))
        if (!a.read && a.link!.startsWith('homework:${homework.id}/')) a.link,
    ];
    Future<void> pick(WidgetTester tester, String name) => tester.tap(
      find.descendant(
        of: find.descendant(of: topPage, matching: find.byType(ChildSwitch)),
        matching: find.text(name),
      ),
    );

    testWidgets('slides it over and settles the news of their marks', (
      tester,
    ) async {
      await prepare(tester);
      for (final child in [Cast.maya, Cast.leo]) {
        school.homework
          ..submit(homework.id, child, text: 'Because of the air.')
          ..returnWork(homework.id, child, score: 15);
      }
      await _open(tester, page(Cast.maya));
      expect(unread(), [page(Cast.leo)]);
      double left() => tester.getTopLeft(find.byType(MarkedSheet)).dx;
      final rest = left();

      // Leo comes after Maya, so his page comes in from the right.
      await pick(tester, 'Leo');
      await tester.pump();
      expect(left(), greaterThan(rest));
      await settle(tester, 400);
      expect(left(), rest);
      expect(find.text('Leo Fernandes'), findsWidgets);
      expect(unread(), isEmpty);
    });

    testWidgets('settles news of a page that was opened before', (
      tester,
    ) async {
      await prepare(tester);
      school.homework.change(
        homework.id,
        title: homework.title,
        brief: homework.brief,
        dueOn: DateTime(2026, 3, 24, 9, 5),
        points: homework.points,
        minutes: homework.minutes,
      );
      expect(unread(), unorderedEquals([page(Cast.maya), page(Cast.leo)]));
      await _open(tester, page(Cast.leo));
      expect(unread(), [page(Cast.maya)]);
      await pick(tester, 'Maya');
      await settle(tester, 400);
      expect(unread(), isEmpty);
    });
  });

  group('the second half of a double tap', () {
    /// How long people take between the two, in milliseconds.
    const gaps = [60, 120, 200, 280];

    Future<void> twice(WidgetTester tester, Offset at, int gap) async {
      await tester.tapAt(at);
      for (var ms = 0; ms < gap; ms += 20) {
        await tester.pump(const Duration(milliseconds: 20));
      }
      await tester.tapAt(at);
      await settle(tester, 500);
    }

    for (final reader in const [_phone, _small, _calm]) {
      testWidgets('leaves no mark on the next stack: ${reader.name}', (
        tester,
      ) async {
        final school = await openApp(tester, Role.teacher, reader);
        final store = school.homework;
        // One page each, with nothing else waiting in between.
        for (final work in store.toMark(Cast.okafor)) {
          store.returnWork(work.homeworkId, work.studentId, score: 10);
        }
        for (final _ in [0, ...gaps]) {
          store.submit(
            _set(school).id,
            Cast.maya,
            text: 'It is because of the air. ' * 40,
          );
        }
        List<PenStroke> marks() =>
            tester.widget<MarkingSheet>(find.byType(MarkingSheet)).strokes;

        final first = store.toMark(Cast.okafor).first;
        await _open(tester, 'marking:${first.homeworkId}');
        for (final gap in gaps) {
          await _press(tester, find.byType(ScoreRuler));
          await tester.tap(find.text('Return to Maya'));
          await settle(tester, 1800);
          final next = find.textContaining('Mark 8B, ');
          await _show(tester, next);
          await twice(tester, tester.getCenter(next), gap);
          expect(marks(), isEmpty, reason: '$gap ms');
          // A moment later the page is ready for one.
          final page = tester.getTopLeft(find.byType(MarkingSheet));
          await tester.tapAt(page + const Offset(140, 200));
          await settle(tester, 300);
          expect(marks(), hasLength(1));
        }
      });
    }

    testWidgets('neither starts the marks over nor skips them', (tester) async {
      final school = await openApp(tester, Role.student, _phone);
      final homework = _set(school);
      school.homework
        ..submit(homework.id, Cast.maya, text: 'It is because of the air.')
        ..returnWork(
          homework.id,
          Cast.maya,
          score: 12,
          comment: 'Good start. Say which colour bounces most, and why.',
        );
      await _open(tester, 'homework:${homework.id}');
      final skip = find.text('Skip to the end');
      final again = find.text('Play again');
      for (final gap in gaps) {
        await twice(tester, tester.getCenter(skip), gap);
        expect(again, findsOneWidget, reason: 'skipped, $gap ms');
        await twice(tester, tester.getCenter(again), gap);
        expect(skip, findsOneWidget, reason: 'played again, $gap ms');
      }
    });
  });

  for (final reader in const [_phone, _small]) {
    testWidgets('the buttons on a photo keep apart: ${reader.name}', (
      tester,
    ) async {
      final file = await photoOfWork(tester);
      final data = base64Encode(file.readAsBytesSync());
      final school = await openApp(tester, Role.student, reader);
      // From one line cut out of a page to a page held upright.
      for (final shape in const [10.0, 5.0, 2.5, 16 / 9, 4 / 3, 3 / 4]) {
        final homework = _set(school);
        school.homework.saveDraft(
          homework.id,
          Cast.maya,
          photo: WorkPhoto(data, shape: shape),
        );
        await _open(tester, 'homework:${homework.id}');
        final remove = tester.getRect(roundButton('Remove the photo'));
        final closer = tester.getRect(roundButton('Look closer at the photo'));
        expect(
          remove.inflate(9).overlaps(closer),
          isFalse,
          reason: '$shape: $remove and $closer',
        );
        _navigator(tester).pop();
        await settle(tester, 700);
      }
    });
  }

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
