import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:school_app/app/child_switch.dart';
import 'package:school_app/app/nav.dart';
import 'package:school_app/data/data.dart';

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

/// Opens the newest thing someone was told, the way a tap on it does.
Future<void> _openNews(WidgetTester tester, School school) =>
    _open(tester, school.inbox.forPerson(school.session.me.id).first.link!);

Homework _set(School school, {DateTime? due, String classId = '8B'}) =>
    school.homework.assign(
      classId: classId,
      subjectId: 'science',
      teacherId: Cast.okafor,
      title: 'Why the sky is blue',
      brief: 'Explain it to someone in Grade 5.',
      dueOn: due ?? school.clock.now.add(const Duration(days: 2)),
    );

Finder _marked(String score, String comment) =>
    find.bySemanticsLabel(RegExp('Marked $score. $comment'));

void main() {
  setUpAll(loadAppFonts);

  testWidgets('work handed in before a change of class can still be read', (
    tester,
  ) async {
    final school = await openApp(tester, Role.student, _reader);
    final homework = _set(school);
    school.homework.submit(
      homework.id,
      Cast.maya,
      text: 'Blue light scatters.',
    );
    school.directory.moveToClass(Cast.maya, '8A');

    await _open(tester, 'homework');
    await tester.tap(find.text('Handed in'));
    await settle(tester, 900);
    await tester.tap(find.text(homework.title));
    await settle(tester, 1200);
    expect(find.text('Handed in to Mr Okafor'), findsOneWidget);
    await _back(tester);

    school.homework.returnWork(
      homework.id,
      Cast.maya,
      score: 18,
      comment: 'Lovely.',
    );
    await _openNews(tester, school);
    expect(_marked('18 out of 20', 'Lovely.'), findsOneWidget);
    await _signIn(tester, school, Cast.anita);
    await _openNews(tester, school);
    expect(_marked('18 out of 20', 'Lovely.'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('news about a child opens the work of that child', (
    tester,
  ) async {
    final school = await openApp(tester, Role.parent, _reader);
    school.directory.moveToClass(Cast.leo, '8B');
    final homework = _set(school);
    for (final (child, score) in [(Cast.leo, 15.0), (Cast.maya, 12.0)]) {
      school.homework
        ..submit(homework.id, child, text: 'Sunlight is every colour.')
        ..returnWork(homework.id, child, score: score, comment: 'Well done.');
    }
    final news = school.inbox.forPerson(Cast.anita).take(2).toList();
    expect(news.map((a) => a.title), [
      "Maya's homework came back",
      "Leo's homework came back",
    ]);
    expect(school.session.focusStudent.id, Cast.maya);

    await _open(tester, news.last.link!);
    expect(_marked('15 out of 20', 'Well done.'), findsOneWidget);
    expect(find.textContaining('for Leo'), findsOneWidget);
    // Read now, and the one about the other child is not.
    final after = school.inbox.forPerson(Cast.anita).take(2).toList();
    expect(after.map((a) => a.read), [false, true]);

    // The other child has it too, and is a tap away.
    await shot(tester, 'two-children');
    await _press(
      tester,
      find.descendant(
        of: find.descendant(of: topPage, matching: find.byType(ChildSwitch)),
        matching: find.text('Maya'),
      ),
    );
    expect(_marked('12 out of 20', 'Well done.'), findsOneWidget);
    expect(school.session.focusStudent.id, Cast.maya);
    expect(tester.takeException(), isNull);
  });

  testWidgets('homework only one child has offers no other child', (
    tester,
  ) async {
    final school = await openApp(tester, Role.parent, _reader);
    school.session.pickChild(Cast.leo);
    await _open(tester, 'homework:hw-8b-spa/${Cast.maya}');
    expect(find.text('Handed in to Ms Moreno'), findsOneWidget);
    expect(
      find.descendant(of: topPage, matching: find.text('Leo')),
      findsNothing,
    );
    // Back on the list, it is still about the child just read about.
    await _back(tester);
    expect(school.session.focusStudent.id, Cast.maya);

    // Not theirs, or not a child of this parent.
    await _open(tester, 'homework:hw-8b-spa/${Cast.leo}');
    expect(find.text('That homework is gone'), findsOneWidget);
    await _back(tester);
    final other = school.directory
        .studentsIn('8B')
        .firstWhere((s) => s.id != Cast.maya);
    await _open(tester, 'homework:hw-8b-spa/${other.id}');
    expect(find.text('That homework is gone'), findsOneWidget);
  });

  testWidgets('reading marks from the list settles the news about them', (
    tester,
  ) async {
    final school = await openApp(tester, Role.parent, _reader);
    AppAlert news() => school.inbox
        .forPerson(Cast.anita)
        .firstWhere((a) => a.title == "Maya's homework came back");
    expect(news().read, isFalse);
    await _open(tester, 'homework');
    await tester.tap(find.text('Marked'));
    await settle(tester, 900);
    await tester.tap(find.text('Food web of a rock pool'));
    await settle(tester, 900);
    expect(_marked('18 out of 20', 'Lovely chain'), findsOneWidget);
    expect(news().read, isTrue);
  });
}
