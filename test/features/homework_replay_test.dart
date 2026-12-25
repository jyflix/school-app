import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:school_app/app/nav.dart';
import 'package:school_app/data/data.dart';
import 'package:school_app/data/seed/seed_learning.dart' show demoHomework;
import 'package:school_app/features/homework/marked_sheet.dart';
import 'package:school_app/features/homework/pen_moves.dart';
import 'package:school_app/features/homework/sheet_layout.dart';
import 'package:school_app/features/homework/teacher_marks.dart';

import '../crawl/crawl.dart';
import '../support/harness.dart';

const _reader = Reader('a phone', Screens.phone);
const _small = Reader('a small phone', Screens.small, top: 20, bottom: 0);
const _web = 'homework:hw-8b-web';

Future<void> _open(WidgetTester tester, String link, [int ms = 700]) async {
  final context = tester
      .state<NavigatorState>(find.byType(Navigator).last)
      .context;
  context.openLink(link);
  await settle(tester, ms);
}

Future<void> _back(WidgetTester tester) async {
  // A page takes no taps while it is still on its way in.
  await settle(tester, 400);
  await tester.tap(roundButton('Back'));
  await settle(tester, 700);
}

Future<void> _signIn(WidgetTester tester, School school, String who) async {
  school.session.signInAs(who);
  await settle(tester, 1500);
}

final _skip = find.text('Skip to the end');
final _again = find.text('Play again');

/// How long it takes until the score is there with its ring.
Future<int> _untilTheScore(WidgetTester tester) async {
  final pen =
      tester
              .widget<CustomPaint>(
                find.byWidgetPredicate(
                  (w) =>
                      w is CustomPaint && w.foregroundPainter is MarksPainter,
                ),
              )
              .foregroundPainter!
          as MarksPainter;
  const step = 50;
  for (var ms = step; ms < 20000; ms += step) {
    await tester.pump(const Duration(milliseconds: step));
    // From there the pen goes on to a star beside it or to the comment below.
    final at = pen.marks.areaAt(pen.animation.value);
    final foot = pen.marks.foot.top;
    if (at.top > foot + 80 || at.top > foot && at.left > 100) return ms;
  }
  fail('No score was written');
}

/// The words of [text] and the room their letters take up on the page.
Map<String, Rect> _letters(String text) {
  final page = SheetLayout(text);
  addTearDown(page.dispose);
  final lines = page.words.computeLineMetrics();
  return {
    for (final word in RegExp(r'\S+').allMatches(text))
      for (final box in page.words.getBoxesForSelection(
        TextSelection(baseOffset: word.start, extentOffset: word.end),
      ))
        '${word[0]} (${word.start})': () {
          final line = lines[(box.top + 5) ~/ SheetLayout.pitch];
          return Rect.fromLTRB(
            box.left,
            line.baseline - 12,
            box.right,
            line.baseline + 4,
          ).shift(const Offset(SheetLayout.left, SheetLayout.top));
        }(),
  };
}

/// Everywhere the middle of the pen went.
List<Offset> _ink(PenStroke stroke) => [
  for (final line in strokePath(stroke, SheetLayout.width).computeMetrics())
    for (var at = 0.0; at <= line.length; at++)
      line.getTangentForOffset(at)!.position,
];

void main() {
  setUpAll(loadAppFonts);

  testWidgets('marks write themselves once for everyone who reads them', (
    tester,
  ) async {
    final school = await openApp(tester, Role.student, _reader);
    Future<void> expectReplay(String link) async {
      await _open(tester, link);
      expect(_skip, findsOneWidget);
      await settle(tester, 8000);
      expect(_again, findsOneWidget);
      await _back(tester);
      // From now on everything is there at once.
      await _open(tester, link, 300);
      expect(_skip, findsNothing);
      expect(_again, findsOneWidget);
      await _back(tester);
    }

    await expectReplay(_web);
    await _signIn(tester, school, Cast.anita);
    await expectReplay('$_web/${Cast.maya}');

    // The teacher knows what they wrote.
    await _signIn(tester, school, Cast.okafor);
    await _open(tester, 'marking:hw-8b-web/${Cast.maya}');
    expect(find.byType(MarkedSheet), findsOneWidget);
    expect(_skip, findsNothing);
    expect(_again, findsNothing);
    await _back(tester);

    // New marks are news again.
    school.homework.returnWork(
      'hw-8b-web',
      Cast.maya,
      score: 19,
      comment: 'You are right about the winkles too.',
    );
    await _signIn(tester, school, Cast.maya);
    await expectReplay(_web);
    expect(tester.takeException(), isNull);
  });

  testWidgets('what was written can be seen being written again', (
    tester,
  ) async {
    final school = await openApp(tester, Role.student, _reader);
    school.homework.markSeen('hw-8b-web', Cast.maya, Cast.maya);
    await _open(tester, _web);
    await Scrollable.ensureVisible(tester.element(_again), alignment: .8);
    await tester.pump();
    await tester.tap(_again);
    await settle(tester, 400);
    expect(_skip, findsOneWidget);
    await settle(tester, 8000);
    expect(_again, findsOneWidget);
  });

  testWidgets('nobody waits long for the score', (tester) async {
    final school = await openApp(tester, Role.student, _reader);
    final lines = [
      for (var i = 0; i < 40; i++)
        PenStroke([.1, .1 + i * .02, .5, .11 + i * .02, .9, .1 + i * .02]),
    ];
    school.homework
      ..submit('hw-8b-math', Cast.maya, text: 'All of them, on one page.')
      ..returnWork(
        'hw-8b-math',
        Cast.maya,
        score: 7,
        comment: 'We will go through these together.',
        strokes: lines,
      );
    for (final id in ['hw-8b-web', 'hw-8b-geo', 'hw-8b-com', 'hw-8b-math']) {
      await _open(tester, 'homework:$id', 0);
      await tester.pump();
      expect(await _untilTheScore(tester), inInclusiveRange(1500, 3200));
      await _back(tester);
    }
  });

  testWidgets('a tap on the page skips to the score', (tester) async {
    await openApp(tester, Role.student, _small);
    await _open(tester, _web);
    final score = find.bySemanticsLabel(RegExp('Marked 18 out of 20'));
    expect(tester.getRect(score).bottom, greaterThan(Screens.small.height));
    await tester.tapAt(
      tester.getRect(find.byType(MarkedSheet)).topCenter + const Offset(0, 120),
    );
    await settle(tester, 700);
    expect(_again, findsOneWidget);
    expect(tester.getRect(score).bottom, lessThan(Screens.small.height));

    // It is a page to read again, so another tap does nothing.
    await tester.tapAt(tester.getCenter(find.byType(MarkedSheet)));
    await settle(tester, 400);
    expect(_again, findsOneWidget);
  });

  test('the pen of the demo teachers never runs through a word', () {
    final students = demoSchool().directory.students;
    final through = <String>{};
    // What has been marked depends on the day the demo is opened.
    for (var day = 0; day < 7; day++) {
      final demo = demoHomework(addDays(tuesday, day), students);
      for (final work in demo.submissions) {
        if (work.strokes.isEmpty) continue;
        final letters = _letters(work.text);
        for (final at in work.strokes.expand(_ink)) {
          for (final MapEntry(key: word, value: room) in letters.entries) {
            if (room.contains(at)) through.add('${work.id}: $word');
          }
        }
      }
    }
    expect(through, isEmpty);
  });
}
