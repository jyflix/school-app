import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:school_app/app/feature.dart';
import 'package:school_app/core/core.dart';
import 'package:school_app/data/data.dart';
import 'package:school_app/features/learning/ask.dart';
import 'package:school_app/features/learning/focus_hill.dart';
import 'package:school_app/features/learning/focus_timer.dart';
import 'package:school_app/features/learning/learning.dart';
import 'package:school_app/features/learning/road_shape.dart';
import 'package:school_app/features/learning/road_unit.dart';
import 'package:school_app/features/learning/syllabus.dart';

import '../support/harness.dart';

/// The syllabus road, the focus timer, and questions to teachers.
void main() {
  setUpAll(loadAppFonts);

  Future<void> tapText(WidgetTester tester, String text, [int ms = 900]) async {
    await tester.ensureVisible(find.text(text).last);
    await tester.pump();
    await tester.tap(find.text(text).last);
    await settle(tester, ms);
  }

  group('syllabus', () {
    /// The big percentage, which rolls one digit at a time.
    Finder taught(int percent) =>
        find.byWidgetPredicate((w) => w is Odometer && w.text == '$percent');

    /// The first topic of 8B's course that has not been taught.
    String next(School s, String subject) {
      final unit = s.learning
          .unitsFor('8B', subject)
          .firstWhere((u) => u.doneTopics < u.topics.length);
      return unit.topics[unit.doneTopics];
    }

    List<LaidStop> stops(double width, {double unfolded = 0}) => [
      for (var i = 0; i < 5; i++)
        (
          at: Offset(i.isEven ? 30 : width - 30, 60 + i * (140 + unfolded)),
          bottom: 86 + i * (140 + unfolded) + unfolded,
          topics: [
            for (var t = 0; t < 3; t++)
              100 + i * (140 + unfolded) + t * unfolded / 3,
          ],
        ),
    ];

    test('every stop is on the road, at any width', () {
      for (final width in [280.0, 350.0, 600.0]) {
        for (final unfolded in [0.0, 150.0, 420.0]) {
          final laid = stops(width, unfolded: unfolded);
          final road = RoadShape(laid);
          for (final (i, stop) in laid.indexed) {
            final at = road.metric.getTangentForOffset(road.stopAt(i))!;
            expect((at.position - stop.at).distance, lessThan(1));
          }
          expect(road.metric.length, greaterThan(road.stopAt(4) - 1));
        }
      }
    });

    test('the sun only moves forward as topics are taught', () {
      for (final unfolded in [0.0, 150.0]) {
        final road = RoadShape(stops(350, unfolded: unfolded));
        var last = -1.0;
        for (var unit = 0; unit < 4; unit++) {
          for (var done = 0; done < 3; done++) {
            final at = road.lengthAt((unit: unit, done: done));
            expect(at, greaterThanOrEqualTo(last));
            last = at;
          }
        }
        expect(road.lengthAt((unit: 4, done: 0)), greaterThan(last));
      }
    });

    testWidgets('opens on where the class is', (tester) async {
      useScreen(tester, Screens.phone);
      final s = demoSchool();
      await pumpPage(tester, s, learningPages[Feature.syllabus]!(null));
      await settle(tester);
      int share(String subject) =>
          (s.learning.syllabusProgress('8B', subject) * 100).round();
      expect(find.text('Maths is on'), findsOneWidget);
      expect(taught(share('math')), findsOneWidget);
      expect(find.text('Next: ${next(s, 'math')}'), findsOneWidget);

      await tapText(tester, 'Science', 2200);
      expect(find.text('Science is on'), findsOneWidget);
      expect(taught(share('science')), findsOneWidget);
      expect(find.text('Next: ${next(s, 'science')}'), findsOneWidget);

      // Units unfold by tapping, and a student cannot tick anything.
      double tall() =>
          tester.getSize(find.widgetWithText(RoadUnit, 'Electricity')).height;
      final folded = tall();
      await tapText(tester, 'Electricity');
      expect(tall(), greaterThan(folded + 100));
      final topic = s.learning.unitsFor('8B', 'science')[2].topics.first;
      await tapText(tester, topic, 400);
      expect(s.learning.unitsFor('8B', 'science')[2].doneTopics, 0);
    });

    testWidgets('a parent follows each child', (tester) async {
      useScreen(tester, Screens.phone);
      final s = demoSchool();
      await pumpPage(
        tester,
        s,
        learningPages[Feature.syllabus]!(null),
        role: Role.parent,
      );
      await settle(tester);
      expect(find.text('Algebra'), findsWidgets);
      await tapText(tester, 'Leo', 2200);
      expect(find.text('Algebra'), findsNothing);
      expect(
        find.text(s.learning.unitsFor('5A', 'math').first.title),
        findsWidgets,
      );
      await shot(tester, 'light-syllabus-leo');
      expect(tester.takeException(), isNull);
    });

    testWidgets('a teacher ticks topics and the road moves on', (tester) async {
      useScreen(tester, Screens.phone);
      final s = demoSchool();
      final units = s.learning.unitsFor('8B', 'science');
      s.learning
        ..setTopicsDone(units[0].id, units[0].topics.length)
        ..setTopicsDone(units[1].id, units[1].topics.length - 1)
        ..setTopicsDone(units[2].id, 0);
      int share() =>
          (s.learning.syllabusProgress('8B', 'science') * 100).round();
      await pumpPage(
        tester,
        s,
        learningPages[Feature.syllabus]!(null),
        role: Role.teacher,
      );
      await settle(tester);
      await tapText(tester, 'Grade 8B', 2200);
      expect(find.text('Grade 8B is on'), findsOneWidget);
      expect(taught(share()), findsOneWidget);

      // The last topic of a unit, with the big button.
      await tester.tap(find.text('Mark “Pressure” as taught'));
      for (var i = 1; i <= 4; i++) {
        await settle(tester, 300);
        await shot(tester, 'road-on-$i');
      }
      await settle(tester);
      SyllabusUnit unit(String title) => s.learning
          .unitsFor('8B', 'science')
          .firstWhere((u) => u.title == title);
      expect(unit('Particles').status, UnitStatus.done);
      expect(find.text('Grade 8B starts next on'), findsOneWidget);
      expect(find.text('Electricity'), findsNWidgets(2));
      expect(taught(share()), findsOneWidget);

      // Units are taught in order.
      await tapText(tester, 'Forces and motion');
      await tapText(tester, 'Speed');
      expect(unit('Forces and motion').doneTopics, 0);
      expect(
        find.text('Finish Electricity before starting Forces and motion'),
        findsOneWidget,
      );
      await settle(tester, 6000);

      // Two at once, then back with "Undo".
      final topics = unit('Electricity').topics;
      await tapText(tester, topics[1]);
      expect(unit('Electricity').doneTopics, 2);
      expect(find.text('2 topics marked as taught'), findsOneWidget);
      await tapText(tester, 'Undo');
      expect(unit('Electricity').doneTopics, 0);

      // One at a time, and back again by the same tap.
      await tapText(tester, topics[0]);
      expect(unit('Electricity').doneTopics, 1);
      await tapText(tester, topics[0]);
      expect(unit('Electricity').doneTopics, 0);
      expect(tester.takeException(), isNull);
    });

    testWidgets('a whole course taught, on a small screen', (tester) async {
      useScreen(tester, Screens.small);
      final s = demoSchool();
      for (final u in s.learning.unitsFor('8B', 'math')) {
        s.learning.setTopicsDone(u.id, u.topics.length);
      }
      await pumpPage(
        tester,
        s,
        const SyllabusPage(subjectId: 'math'),
        textScale: 1.6,
      );
      await settle(tester);
      expect(find.text('Maths has finished'), findsOneWidget);
      expect(taught(100), findsOneWidget);
      await tester.ensureVisible(find.text('Exam'));
      await settle(tester, 400);
      await shot(tester, 'small-syllabus-end');
      expect(tester.takeException(), isNull);
    });
  });

  group('focus timer', () {
    test('reads the clock and not the frames', () {
      var now = DateTime(2026, 3, 17, 10);
      final clock = SchoolClock(source: () => now, realTime: true);
      final timer = FocusTimer(clock, const Duration(minutes: 25))..start();
      now = now.add(const Duration(minutes: 10));
      expect(timer.left, const Duration(minutes: 15));
      expect(timer.share, closeTo(.4, .001));
      timer.pause();
      now = now.add(const Duration(hours: 1));
      expect(timer.minutesDone, 10);
      timer.start();
      expect(timer.endsAt, now.add(const Duration(minutes: 15)));
      now = now.add(const Duration(hours: 1));
      expect(timer.left, Duration.zero);
      expect(timer.share, 1);
    });

    test('the sun only ever sinks, and sets exactly on time', () {
      expect(sunAt(0), .5);
      expect(sunAt(1), 1);
      for (var i = 0; i < 100; i++) {
        expect(sunAt((i + 1) / 100), greaterThan(sunAt(i / 100)));
      }
    });

    Future<(School, void Function(Duration))> open(
      WidgetTester tester, {
      bool calm = false,
    }) async {
      useScreen(tester, Screens.phone);
      final (s, advance) = tickingSchool();
      await pumpPage(
        tester,
        s,
        learningPages[Feature.focus]!(null),
        calm: calm,
      );
      await settle(tester, 1000);
      return (s, advance);
    }

    double sun(WidgetTester tester) => tester
        .widgetList<CustomPaint>(find.byType(CustomPaint))
        .map((c) => c.painter)
        .whereType<SkyPainter>()
        .first
        .t;

    for (final calm in [false, true]) {
      testWidgets('a session logs once at sunset${calm ? ', calm' : ''}', (
        tester,
      ) async {
        final (s, advance) = await open(tester, calm: calm);
        final before = s.learning.focusFor(Cast.maya).length;
        await tapText(tester, '15 min', 300);
        expect(find.text('15:00'), findsOneWidget);
        expect(find.text('Sunset at 10:39 am'), findsOneWidget);
        await tapText(tester, 'Spanish', 300);
        await tapText(tester, 'Start', 600);
        expect(sun(tester), closeTo(.5, .01));

        advance(const Duration(minutes: 6));
        await settle(tester, 300);
        expect(find.text('09:00'), findsOneWidget);
        expect(sun(tester), closeTo(sunAt(6 / 15), .001));

        // The app was away for longer than was left.
        advance(const Duration(minutes: 30));
        await settle(tester, 5000);
        final after = s.learning.focusFor(Cast.maya);
        expect(after, hasLength(before + 1));
        expect(after.first.minutes, 15);
        expect(after.first.subjectId, 'spanish');
        expect(find.text('15 min of Spanish done'), findsOneWidget);
        expect(find.text('minutes today'), findsOneWidget);
        expect(sun(tester), greaterThan(1.1));

        advance(const Duration(minutes: 5));
        await settle(tester, 1000);
        expect(s.learning.focusFor(Cast.maya), hasLength(before + 1));

        // A new day, ready to go again.
        await tapText(tester, 'Go again', 3200);
        expect(find.text('15:00'), findsOneWidget);
        expect(sun(tester), closeTo(.5, .001));
      });
    }

    testWidgets('pausing holds the sun where it is', (tester) async {
      final (s, advance) = await open(tester);
      await tapText(tester, 'Start', 600);
      advance(const Duration(minutes: 5));
      await settle(tester, 300);
      await tapText(tester, 'Pause', 600);
      expect(find.text('Paused'), findsOneWidget);
      expect(find.text('20:00'), findsOneWidget);
      final held = sun(tester);
      advance(const Duration(hours: 2));
      await settle(tester, 1000);
      expect(find.text('20:00'), findsOneWidget);
      expect(sun(tester), held);
      await tapText(tester, 'Carry on', 600);
      advance(const Duration(minutes: 1));
      await settle(tester, 300);
      expect(find.text('19:00'), findsOneWidget);
      expect(find.text('Sunset at 12:49 pm'), findsOneWidget);
    });

    testWidgets('stopping early offers to keep what was done', (tester) async {
      final (s, advance) = await open(tester);
      final before = s.learning.focusFor(Cast.maya).length;

      // Under five minutes there is nothing to keep.
      await tapText(tester, 'Start', 600);
      advance(const Duration(minutes: 3));
      await settle(tester, 300);
      await tapText(tester, 'Stop', 900);
      expect(find.text('Stop now?'), findsOneWidget);
      await tapText(tester, 'Carry on', 900);
      expect(find.text('22:00'), findsOneWidget);
      expect(find.text('Pause'), findsOneWidget);

      advance(const Duration(minutes: 9));
      await settle(tester, 300);
      await tapText(tester, 'Stop', 900);
      expect(find.text('Stop here?'), findsOneWidget);
      await shot(tester, 'light-focus-stop');
      // The time spent deciding does not count.
      advance(const Duration(minutes: 8));
      await tapText(tester, 'Stop and keep 12 min', 5000);
      final kept = s.learning.focusFor(Cast.maya);
      expect(kept, hasLength(before + 1));
      expect(kept.first.minutes, 12);
      expect(find.text('12 min done'), findsOneWidget);
    });

    testWidgets('leaving half way asks too, and drops it if told to', (
      tester,
    ) async {
      final (s, advance) = await open(tester);
      final before = s.learning.focusFor(Cast.maya).length;
      await tapText(tester, 'Start', 600);
      advance(const Duration(minutes: 7));
      await settle(tester, 300);
      await tester.tap(roundButton('Back'));
      await settle(tester, 900);
      await tapText(tester, 'Stop without keeping it', 1500);
      expect(s.learning.focusFor(Cast.maya), hasLength(before));
    });

    testWidgets('leaving and keeping it says so on the page before', (
      tester,
    ) async {
      useScreen(tester, Screens.phone);
      final (s, advance) = tickingSchool();
      await pumpPage(tester, s, learningPages[Feature.learn]!(null));
      await settle(tester);
      expect(find.text('Study by a sunset'), findsOneWidget);
      await tapText(tester, 'Focus timer', 1200);
      await tapText(tester, 'Start', 600);
      advance(const Duration(minutes: 7));
      await settle(tester, 300);
      await tester.tap(roundButton('Back'));
      await settle(tester, 900);
      await tapText(tester, 'Stop and keep 7 min', 1500);
      expect(find.text('7 min added to today'), findsOneWidget);
      expect(find.text('7 min today'), findsOneWidget);
      expect(s.learning.focusFor(Cast.maya).first.minutes, 7);
    });

    testWidgets('the week can be looked up before starting', (tester) async {
      await open(tester);
      await tester.tap(roundButton('Your focus time'));
      await settle(tester);
      expect(find.text('1 h 40 min of focus'), findsOneWidget);
      expect(find.byType(BarChart), findsOneWidget);
      await shot(tester, 'light-focus-week');
      expect(tester.takeException(), isNull);
    });

    testWidgets('everything can be reached on a small screen', (tester) async {
      useScreen(tester, Screens.small);
      final (s, advance) = tickingSchool();
      await pumpPage(
        tester,
        s,
        learningPages[Feature.focus]!(null),
        textScale: 1.6,
      );
      await settle(tester, 1000);
      await tapText(tester, 'Science', 400);
      await tapText(tester, 'Start', 900);
      await shot(tester, 'small-focus-running');
      expect(find.text('Pause').hitTestable(), findsOneWidget);
      advance(const Duration(minutes: 26));
      await settle(tester, 5000);
      await shot(tester, 'small-focus-done');
      await tester.ensureVisible(find.text('Go again'));
      await tester.pump();
      expect(find.text('Go again').hitTestable(), findsOneWidget);
      expect(find.byType(FocusHill), findsOneWidget);
      expect(tester.takeException(), isNull);
    });
  });

  group('questions', () {
    testWidgets('asked, answered and found helpful, across two accounts', (
      tester,
    ) async {
      useScreen(tester, Screens.phone);
      final s = demoSchool();
      await pumpPage(tester, s, learningPages[Feature.questions]!(null));
      await settle(tester);
      final before = s.learning.doubts(studentId: Cast.maya).length;
      await tapText(tester, 'Ask a question');

      // It needs a subject and some words.
      await tapText(tester, 'Ask');
      expect(
        find.text('Choose a subject, so it goes to the right teacher'),
        findsOneWidget,
      );
      expect(find.text('Write your question first'), findsOneWidget);
      expect(s.learning.doubts(studentId: Cast.maya), hasLength(before));

      await tester.enterText(find.byType(TextField), 'Why does ice float?');
      await settle(tester, 300);
      await tapText(tester, 'Science');
      expect(find.text('Why does ice float?'), findsOneWidget);
      expect(find.text('Mr Okafor'), findsOneWidget);
      await shot(tester, 'light-ask-ready');
      await tapText(tester, 'Ask Mr Okafor', 2200);

      final asked = s.learning.doubts(studentId: Cast.maya).first;
      expect(asked.question, 'Why does ice float?');
      expect(asked.teacherId, Cast.okafor);
      expect(asked.subjectId, 'science');
      expect(find.textContaining('No answer yet.'), findsOneWidget);

      // The teacher: longest wait first, answered in place.
      await tester.pumpWidget(const SizedBox());
      s.session.signInAs(Cast.okafor);
      expect(
        s.inbox.forPerson(Cast.okafor).first.link,
        'questions:${asked.id}',
      );
      useScreen(tester, const Size(390, 1500));
      await pumpPage(
        tester,
        s,
        learningPages[Feature.questions]!(null),
        role: Role.teacher,
      );
      await settle(tester);
      expect(find.text('4 waiting for an answer'), findsOneWidget);
      final waiting = [
        'Can I use a lemon as the battery for my circuit homework?',
        'Is steam a gas or tiny drops? The book and the internet disagree.',
        'In the lab write-up, should I include the trial that went wrong?',
        'Why does ice float?',
      ];
      final tops = [
        for (final q in waiting) tester.getTopLeft(find.text(q)).dy,
      ];
      expect(tops, [...tops]..sort());

      await tester.tap(find.text('Answer').last);
      await settle(tester, 900);
      await tester.tap(find.text('Send to Maya').hitTestable());
      await settle(tester, 900);
      expect(find.text('Write an answer first').hitTestable(), findsOneWidget);
      expect(s.learning.doubt(asked.id)!.isAnswered, isFalse);

      final box = find.byType(TextField).hitTestable();
      await tester.enterText(box, 'Ice is less dense than water.');
      await settle(tester, 300);
      await shot(tester, 'light-teacher-answering');
      await tester.tap(find.text('Send to Maya').hitTestable());
      await settle(tester);
      expect(
        s.learning.doubt(asked.id)!.answer,
        'Ice is less dense than water.',
      );
      expect(find.text('3 waiting for an answer'), findsOneWidget);
      // The answer is where it was written.
      expect(find.text('Ice is less dense than water.'), findsOneWidget);
      await shot(tester, 'light-teacher-answered');

      // Back to the student.
      await tester.pumpWidget(const SizedBox());
      s.session.signInAs(Cast.maya);
      useScreen(tester, Screens.phone);
      await pumpPage(tester, s, learningPages[Feature.questions]!(asked.id));
      await settle(tester);
      expect(find.text('Ice is less dense than water.'), findsOneWidget);
      await tapText(tester, 'This helped');
      expect(s.learning.doubt(asked.id)!.helped, isTrue);
      await tapText(tester, 'This helped');
      expect(s.learning.doubt(asked.id)!.helped, isFalse);
      expect(tester.takeException(), isNull);
    });

    testWidgets('a teacher answers from a notification', (tester) async {
      useScreen(tester, Screens.phone);
      final s = demoSchool();
      await pumpPage(
        tester,
        s,
        learningPages[Feature.questions]!('ask-4'),
        role: Role.teacher,
      );
      await settle(tester);
      await tester.enterText(find.byType(TextField), 'Yes, try it.');
      await settle(tester, 300);
      await tapText(tester, 'Send to Emilia', 1500);
      expect(s.learning.doubt('ask-4')!.answer, 'Yes, try it.');
      expect(find.byType(TextField), findsNothing);
    });

    testWidgets('only the two people in it can open a question', (
      tester,
    ) async {
      useScreen(tester, Screens.phone);
      final s = demoSchool();
      // From another student, to the same teacher.
      await pumpPage(tester, s, learningPages[Feature.questions]!('ask-4'));
      await settle(tester);
      expect(find.text('This question is not here any more'), findsOneWidget);
    });

    testWidgets('a half-written question is not thrown away by accident', (
      tester,
    ) async {
      useScreen(tester, Screens.phone);
      final s = demoSchool();
      await pumpPage(tester, s, learningPages[Feature.questions]!(null));
      await settle(tester);
      await tapText(tester, 'Ask a question');
      await tester.enterText(find.byType(TextField), 'Hm');
      await settle(tester, 300);
      await tester.tap(roundButton('Back'));
      await settle(tester, 900);
      expect(find.text('Leave without asking?'), findsOneWidget);
      await tapText(tester, 'Throw it away');
      expect(find.byType(AskPage), findsNothing);
    });
  });
}
