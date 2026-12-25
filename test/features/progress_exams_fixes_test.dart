import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:school_app/app/nav.dart';
import 'package:school_app/app/pages.dart';
import 'package:school_app/core/core.dart';
import 'package:school_app/data/data.dart';
import 'package:school_app/features/progress/exam_facts.dart';

import '../support/harness.dart';

void main() {
  setUpAll(loadAppFonts);

  Finder button(String label) =>
      find.byWidgetPredicate((w) => w is AppButton && w.label == label);

  Future<void> open(
    WidgetTester tester,
    School s,
    Feature feature, {
    required String as,
    String? arg,
    Size size = const Size(390, 1700),
    double textScale = 1,
    Brightness brightness = Brightness.light,
  }) async {
    s.session.signInAs(as);
    useScreen(tester, size);
    await tester.pumpWidget(const SizedBox());
    await pumpPage(
      tester,
      s,
      appPages.build(feature, arg),
      textScale: textScale,
      brightness: brightness,
    );
    await settle(tester);
  }

  Future<void> press(WidgetTester tester, Finder what, [int ms = 1200]) async {
    await tester.ensureVisible(what);
    await settle(tester, 300);
    await tester.tap(what);
    await settle(tester, ms);
  }

  /// Unit test 2 goes home while 16 papers have marks missing.
  School releasedEarly() => demoSchool()..exams.publish('ex-unit2');

  const looks = [
    ('light', Size(390, 1500), 1.0, Brightness.light),
    ('dark', Size(390, 1500), 1.0, Brightness.dark),
    ('small', Size(320, 3000), 1.6, Brightness.light),
  ];

  group('results that are out with marks missing', () {
    testWidgets('stay on the list of the teacher who has them to enter', (
      tester,
    ) async {
      final s = releasedEarly();
      final left = [
        for (final c in ['7A', '7B', '8A', '8B'])
          s.exams.marking(s.exams.paper('ex-unit2-$c-science')).left,
      ].reduce((a, b) => a + b);
      for (final (tag, size, scale, brightness) in looks) {
        await open(
          tester,
          s,
          Feature.exams,
          as: Cast.okafor,
          size: size,
          textScale: scale,
          brightness: brightness,
        );
        expect(find.text('$left'), findsOneWidget);
        expect(find.textContaining('Nothing to mark'), findsNothing);
        expect(
          find.textContaining(RegExp(r'^0 of \d+ marks in$')),
          findsNWidgets(3),
        );
        // Nobody did badly in a paper that has not been marked.
        expect(find.text('0%'), findsNothing);
        expect(tester.takeException(), isNull);
        await shot(tester, '18-teacher-$tag');
      }
    });

    testWidgets('still show the principal whom to ask', (tester) async {
      final s = releasedEarly();
      for (final (tag, size, scale, brightness) in looks) {
        await open(
          tester,
          s,
          Feature.exams,
          as: Cast.cho,
          size: size,
          textScale: scale,
          brightness: brightness,
        );
        expect(
          find.textContaining('16 papers still to be marked'),
          findsOneWidget,
        );
        await shot(tester, '18-principal-$tag');
        await press(tester, find.text('Unit test 2'), 2200);
        expect(find.text('Mr Okafor'), findsOneWidget);
        expect(button('Message'), findsNWidgets(3));
        expect(tester.takeException(), isNull);
        await shot(tester, '18-results-$tag');
      }
    });

    testWidgets('are filled in one after another, and each family hears once', (
      tester,
    ) async {
      final s = releasedEarly();
      const paper = 'ex-unit2-8B-science';
      final gaps = [
        for (final x in s.exams.sitting(s.exams.paper(paper)))
          if (s.exams.mark(paper, x.id) == null) x,
      ];
      await open(
        tester,
        s,
        Feature.gradebook,
        arg: paper,
        as: Cast.okafor,
        size: Screens.phone,
      );
      await press(tester, button('Enter the last ${gaps.length}'));
      for (final digits in ['64', '71']) {
        for (final d in digits.split('')) {
          await tester.tap(
            find.descendant(of: find.byType(Keypad), matching: find.text(d)),
          );
          await tester.pump();
        }
        await settle(tester, 900);
      }
      expect(s.exams.mark(paper, gaps[0].id), 64);
      expect(s.exams.mark(paper, gaps[1].id), 71);
      final news = s.inbox.forPerson(gaps[0].id);
      expect(
        news.where((a) => a.title == 'Your Science mark is in'),
        hasLength(1),
      );
      expect(tester.takeException(), isNull);
      await shot(tester, '18-gradebook');
    });
  });

  group('an exam nobody has sat yet', () {
    testWidgets('gets new dates from its own page', (tester) async {
      final s = demoSchool();
      await open(
        tester,
        s,
        Feature.exams,
        as: Cast.cho,
        size: const Size(390, 1500),
      );
      await press(tester, find.text('Final exams'), 2200);
      await press(tester, button('Change the dates'));
      // Its own papers are not in the way.
      expect(find.textContaining('already has'), findsNothing);
      await press(tester, find.text('Mon 30 Mar'));
      await chooseDay(tester, DateTime(2026, 3, 31));
      expect(find.textContaining('already has'), findsNothing);
      await shot(tester, '23-form');
      await press(tester, button('Change the dates').last);
      expect(find.text('Move Final exams?'), findsOneWidget);
      await shot(tester, '23-ask');
      await press(tester, button('Change the dates').last, 2200);
      expect(s.exams.exam('ex-final').startsOn, DateTime(2026, 3, 31));
      expect(find.textContaining('31 Mar to 8 Apr'), findsOneWidget);
      expect(
        s.inbox.forPerson(Cast.anita).first.title,
        'New dates for Final exams',
      );
      expect(tester.takeException(), isNull);
      await shot(tester, '23-moved');
    });

    testWidgets('can be cancelled, and its name and days are free again', (
      tester,
    ) async {
      final s = demoSchool();
      await open(
        tester,
        s,
        Feature.exams,
        as: Cast.cho,
        size: const Size(390, 1500),
      );
      await press(tester, find.text('Final exams'), 2200);
      await press(tester, button('Cancel this exam'));
      await press(tester, button('Keep it'));
      expect(s.exams.isAhead('ex-final'), isTrue);
      await press(tester, button('Cancel this exam'));
      await shot(tester, '23-cancel');
      await press(tester, button('Cancel this exam').last, 1500);
      expect(s.exams.exams.map((e) => e.name), isNot(contains('Final exams')));
      expect(find.text('No exams are scheduled.'), findsOneWidget);
      await shot(tester, '23-cancelled');

      await press(tester, button('Schedule exams'));
      await tester.enterText(find.byType(TextField), 'Final exams');
      await press(tester, find.text('8B'));
      await press(tester, find.text('Pick a day'));
      await chooseDay(tester, DateTime(2026, 3, 30));
      expect(find.textContaining('already'), findsNothing);
      expect(tester.takeException(), isNull);
    });

    testWidgets('offers neither once it has begun', (tester) async {
      final (s, wait) = tickingSchool();
      wait(DateTime(2026, 3, 30, 9, 30).difference(tuesday));
      await open(
        tester,
        s,
        Feature.exams,
        as: Cast.cho,
        size: const Size(390, 1500),
      );
      await press(tester, find.text('Final exams'), 2200);
      expect(button('Change the dates'), findsNothing);
      expect(button('Cancel this exam'), findsNothing);
    });
  });
}
