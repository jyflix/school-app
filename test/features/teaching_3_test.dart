import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:school_app/app/nav.dart';
import 'package:school_app/app/pages.dart';
import 'package:school_app/core/core.dart';
import 'package:school_app/data/data.dart';
import 'package:school_app/features/teaching/gradebook_parts.dart';
import 'package:school_app/features/teaching/merit_grid.dart';
import 'package:school_app/features/teaching/merit_panel.dart';

import '../support/harness.dart';

void main() {
  setUpAll(loadAppFonts);

  Future<School> open(
    WidgetTester tester,
    Feature feature,
    String? arg, {
    School? school,
    Role role = Role.teacher,
    Size size = Screens.phone,
    bool calm = false,
  }) async {
    final s = school ?? demoSchool();
    useScreen(tester, size);
    await pumpPage(
      tester,
      s,
      appPages.build(feature, arg),
      role: role,
      calm: calm,
    );
    await settle(tester);
    return s;
  }

  /// A few frames at the speed a phone draws them, with a picture of each.
  Future<void> film(WidgetTester tester, String name, int pictures) async {
    for (var i = 0; i < pictures; i++) {
      for (var k = 0; k < 6; k++) {
        await tester.pump(const Duration(milliseconds: 16));
      }
      await shot(tester, '$name-$i');
    }
  }

  group('the gradebook', () {
    const paper = 'ex-unit2-8B-science';
    const ravi = 'stu-146';
    const tessa = 'stu-147';
    const rania = 'stu-148';

    Future<void> type(WidgetTester tester, String digits) async {
      for (final d in digits.split('')) {
        await tester.tap(
          find.descendant(of: find.byType(Keypad), matching: find.text(d)),
        );
        await tester.pump(const Duration(milliseconds: 60));
      }
    }

    Finder typingFor(String name) =>
        find.descendant(of: find.byType(MarkKeypad), matching: find.text(name));

    testWidgets('three marks in a row, and one that is too high', (
      tester,
    ) async {
      final s = await open(tester, Feature.gradebook, null);
      expect(find.text('10'), findsNothing); // An odometer, digit by digit.
      expect(find.text('left to mark'), findsOneWidget);
      await tester.tap(find.text('Enter the last 10'));
      await settle(tester, 800);
      expect(typingFor('Maya Fernandes'), findsOneWidget);
      await shot(tester, 'gradebook-1-keypad');

      await type(tester, '94');
      await film(tester, 'gradebook-land', 6);
      await settle(tester, 900);
      expect(s.exams.mark(paper, Cast.maya), 94);
      expect(typingFor('Ravi Bakker'), findsOneWidget);

      // 10 is allowed, 105 is not, and what was typed stays.
      await type(tester, '105');
      await film(tester, 'gradebook-refuse', 3);
      await settle(tester, 700);
      expect(find.text('The most is 100'), findsOneWidget);
      expect(s.exams.mark(paper, ravi), isNull);
      expect(typingFor('Ravi Bakker'), findsOneWidget);
      await tester.tap(find.byIcon(Symbols.backspace_rounded));
      await tester.tap(find.byIcon(Symbols.backspace_rounded));
      await tester.pump();
      expect(find.text('The most is 100'), findsNothing);
      await type(tester, '76');
      await settle(tester, 900);
      expect(s.exams.mark(paper, ravi), 76);

      // One digit could be the start of two, so Next finishes it.
      await type(tester, '8');
      expect(s.exams.mark(paper, tessa), isNull);
      await tester.tap(roundButton('Next student'));
      await settle(tester, 900);
      expect(s.exams.mark(paper, tessa), 8);
      expect(typingFor('Rania Qureshi'), findsOneWidget);
      await shot(tester, 'gradebook-2-three-in');
      expect(tester.takeException(), isNull);
    });

    testWidgets('absent leaves it blank and moves on', (tester) async {
      final s = await open(tester, Feature.gradebook, paper);
      await tester.tap(find.text('Enter the last 10'));
      await settle(tester, 800);
      await tester.tap(find.text('Absent'));
      await settle(tester, 800);
      expect(s.exams.mark(paper, Cast.maya), isNull);
      expect(typingFor('Ravi Bakker'), findsOneWidget);
    });

    testWidgets('nothing typed is lost by looking elsewhere', (tester) async {
      final s = await open(tester, Feature.gradebook, paper);
      await tester.tap(find.text('Enter the last 10'));
      await settle(tester, 800);
      await type(tester, '9');
      await tester.tap(find.text('Done'));
      await settle(tester, 800);
      expect(find.byType(Keypad), findsNothing);
      expect(s.exams.mark(paper, Cast.maya), 9);
    });

    testWidgets('going over marks already there takes them in order', (
      tester,
    ) async {
      final s = await open(tester, Feature.gradebook, paper);
      final kofi = find.text('Kofi Mbatha');
      await tester.ensureVisible(kofi);
      await tester.tap(kofi);
      await settle(tester, 800);
      await type(tester, '85');
      await settle(tester, 800);
      expect(s.exams.mark(paper, 'stu-136'), 85);
      expect(typingFor('Nina Usman'), findsOneWidget);
    });

    testWidgets('says so when the last mark is in', (tester) async {
      final s = demoSchool();
      for (final x in s.directory.studentsIn('8B')) {
        if (x.id != rania && s.exams.mark(paper, x.id) == null) {
          s.exams.setMark(paper, x.id, 70);
        }
      }
      await open(tester, Feature.gradebook, paper, school: s);
      await tester.tap(find.text('Enter the last 1'));
      await settle(tester, 800);
      await type(tester, '71');
      await settle(tester, 1200);
      await shot(tester, 'gradebook-3-all-in');
      expect(find.byType(Keypad), findsNothing);
      expect(find.text('All 20 marks are in'), findsOneWidget);
    });

    testWidgets('a released mark asks before it changes', (tester) async {
      const released = 'ex-mid-8B-science';
      final s = await open(tester, Feature.gradebook, released);
      expect(find.textContaining('Released.'), findsOneWidget);
      final before = s.exams.mark(released, 'stu-136');
      final kofi = find.text('Kofi Mbatha');
      await tester.ensureVisible(kofi);
      await tester.tap(kofi);
      await settle(tester, 700);
      await tester.tap(find.text('Cancel'));
      await settle(tester, 700);
      expect(find.byType(Keypad), findsNothing);
      expect(s.exams.mark(released, 'stu-136'), before);

      await tester.tap(kofi);
      await settle(tester, 700);
      await tester.tap(find.text('Change the mark'));
      await settle(tester, 900);
      await type(tester, '88');
      await settle(tester, 900);
      expect(s.exams.mark(released, 'stu-136'), 88);
      // One at a time: the keypad does not run on to the next student.
      expect(find.byType(Keypad), findsNothing);
    });

    testWidgets('another exam and another class', (tester) async {
      await open(tester, Feature.gradebook, null);
      await tester.tap(find.text('Unit test 2'));
      await settle(tester, 800);
      await tester.tap(find.text('Final exams'));
      await settle(tester, 900);
      expect(find.text('8B sits this Wed 1 Apr'), findsOneWidget);
      await tester.tap(find.text('Final exams'));
      await settle(tester, 800);
      await tester.tap(find.text('Unit test 2'));
      await settle(tester, 900);
      await tester.tap(find.text('7A'));
      await settle(tester, 900);
      expect(find.text('Enter marks for 7A'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    testWidgets('typing fits a small screen with large text', (tester) async {
      useScreen(tester, Screens.small);
      for (final calm in [false, true]) {
        final s = demoSchool();
        await pumpPage(
          tester,
          s,
          KeyedSubtree(
            key: ValueKey(calm),
            child: appPages.build(Feature.gradebook, paper),
          ),
          role: Role.teacher,
          brightness: Brightness.dark,
          textScale: 1.6,
          calm: calm,
        );
        await settle(tester);
        await tester.tap(find.text('Enter the last 10'));
        await settle(tester, 900);
        if (!calm) await shot(tester, 'gradebook-small');
        await type(tester, '94');
        await settle(tester, 900);
        expect(tester.takeException(), isNull);
        expect(s.exams.mark(paper, Cast.maya), 94);
      }
    });
  });

  group('merits', () {
    int shown(WidgetTester tester, String studentId) =>
        tester.widget<MeritGrid>(find.byType(MeritGrid)).points(studentId);

    testWidgets('to two students at once, then undone', (tester) async {
      final s = await open(tester, Feature.merits, null);
      final maya = s.recognition.pointsOf(Cast.maya);
      final lena = s.recognition.pointsOf('stu-145');
      await shot(tester, 'merits-1-class');
      await tester.tap(find.text('Maya'));
      await tester.tap(find.text('Lena'));
      await settle(tester, 900);
      expect(find.text('For Maya and Lena'), findsOneWidget);
      await tester.tap(find.text('Kindness'));
      await settle(tester, 600);
      await shot(tester, 'merits-2-ready');

      await tester.tap(find.text('Give them 5 points each'));
      await tester.pump(const Duration(milliseconds: 200));
      // Given at once, but the faces wait for their stars.
      expect(s.recognition.pointsOf(Cast.maya), maya + 5);
      expect(shown(tester, Cast.maya), maya);
      await film(tester, 'merits-stars', 10);
      await settle(tester, 900);
      expect(shown(tester, Cast.maya), maya + 5);
      expect(shown(tester, 'stu-145'), lena + 5);
      expect(s.inbox.forPerson(Cast.maya).first.title, '+5 for Maya');
      expect(find.text('Maya and Lena got 5 points each'), findsOneWidget);
      await shot(tester, 'merits-3-given');

      await tester.tap(find.text('Undo'));
      await settle(tester, 900);
      expect(s.recognition.pointsOf(Cast.maya), maya);
      expect(s.recognition.pointsOf('stu-145'), lena);
      expect(shown(tester, Cast.maya), maya);
      expect(tester.takeException(), isNull);
    });

    testWidgets('a second tap does not give them twice', (tester) async {
      final s = await open(tester, Feature.merits, Cast.maya);
      final before = s.recognition.givenBy(Cast.okafor).length;
      await tester.tap(find.text('Teamwork'));
      await settle(tester, 600);
      final give = find.text('Give 4 points to Maya');
      await tester.tap(give);
      await tester.pump(const Duration(milliseconds: 40));
      await tester.tap(give, warnIfMissed: false);
      await settle(tester, 2000);
      expect(s.recognition.givenBy(Cast.okafor), hasLength(before + 1));
    });

    testWidgets('nothing can be given before there is a reason', (
      tester,
    ) async {
      final s = await open(tester, Feature.merits, Cast.maya);
      final before = s.recognition.givenBy(Cast.okafor).length;
      await tester.tap(find.text('Choose a reason'), warnIfMissed: false);
      await settle(tester, 600);
      expect(s.recognition.givenBy(Cast.okafor), hasLength(before));
    });

    testWidgets('a reminder takes points away without stars', (tester) async {
      final s = await open(tester, Feature.merits, Cast.maya);
      final before = s.recognition.pointsOf(Cast.maya);
      await tester.tap(find.text('Needs a reminder'));
      await settle(tester, 600);
      await tester.tap(find.text('Take 2 points from Maya'));
      await settle(tester, 700);
      expect(s.recognition.pointsOf(Cast.maya), before - 2);
      expect(shown(tester, Cast.maya), before - 2);
      expect(find.text('Maya lost 2 points'), findsOneWidget);
    });

    testWidgets('a whole class, with motion turned off', (tester) async {
      final s = await open(tester, Feature.merits, null, calm: true);
      final before = s.recognition.pointsOf('stu-155');
      await tester.tap(find.text('7A'));
      await settle(tester, 300);
      await tester.tap(find.text('Choose all'));
      await settle(tester, 300);
      expect(find.text('For 20 students'), findsOneWidget);
      await tester.tap(find.text('Great question'));
      await settle(tester, 300);
      await tester.tap(find.text('Give them 3 points each'));
      await settle(tester, 300);
      expect(find.text('20 students got 3 points each'), findsOneWidget);
      expect(find.text('Who is it for?'), findsOneWidget);
      for (final x in s.directory.studentsIn('7A')) {
        expect(s.recognition.meritsFor(x.id).first.points, 3);
      }
      // Nobody in another class was touched.
      expect(s.recognition.pointsOf('stu-155'), before);
      expect(tester.takeException(), isNull);
    });

    testWidgets('an admin can find anyone by name', (tester) async {
      await open(tester, Feature.merits, null, role: Role.admin);
      expect(find.text('Nothing yet'), findsOneWidget);
      await tester.tap(roundButton('Find a student'));
      await settle(tester, 900);
      await tester.enterText(find.byType(TextField), 'maya fern');
      await settle(tester, 400);
      await tester.tap(find.text('Maya Fernandes'));
      await settle(tester, 1200);
      expect(find.text('For Maya'), findsOneWidget);
    });

    testWidgets('choosing fits a small screen with large text', (tester) async {
      useScreen(tester, Screens.small);
      for (final calm in [false, true]) {
        await pumpPage(
          tester,
          demoSchool(),
          KeyedSubtree(
            key: ValueKey(calm),
            child: appPages.build(Feature.merits, Cast.maya),
          ),
          role: Role.teacher,
          brightness: Brightness.dark,
          textScale: 1.6,
          calm: calm,
        );
        await settle(tester);
        // Reasons slide sideways here, so bring this one into view.
        final reason = find.descendant(
          of: find.byType(MeritPanel),
          matching: find.text('Great question'),
        );
        await tester.ensureVisible(reason);
        await tester.pump();
        await tester.tap(reason);
        await settle(tester, 600);
        if (!calm) await shot(tester, 'merits-small');
        expect(find.byType(MeritPanel), findsOneWidget);
        await tester.tap(find.text('Give 3 points to Maya'));
        // Long enough for the message to leave before the second round.
        await settle(tester, 7000);
        expect(find.text('Undo'), findsNothing);
        expect(tester.takeException(), isNull);
      }
    });
  });
}
