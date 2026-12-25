import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:school_app/app/app.dart';
import 'package:school_app/app/nav.dart';
import 'package:school_app/core/core.dart';
import 'package:school_app/data/data.dart';

import '../support/harness.dart';

/// A page that is one big button, so there is something to press everywhere.
class _Asker extends StatefulWidget {
  const _Asker();

  @override
  State<_Asker> createState() => _AskerState();
}

class _AskerState extends State<_Asker> {
  final answers = <bool>[];
  var presses = 0;

  Future<void> _ask() async {
    presses++;
    final yes = await confirm(
      context,
      title: 'Really?',
      message: 'This cannot be undone.',
      action: 'Yes',
      cancel: 'No',
    );
    answers.add(yes);
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    body: GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: _ask,
      child: const SizedBox.expand(),
    ),
  );
}

void main() {
  setUpAll(loadAppFonts);

  Future<void> twice(WidgetTester tester, Offset at, int gap) async {
    await tester.tapAt(at);
    for (var ms = 0; ms < gap; ms += 20) {
      await tester.pump(const Duration(milliseconds: 20));
    }
    await tester.tapAt(at);
    await settle(tester, 900);
  }

  for (final calm in [false, true]) {
    final motion = calm ? 'off' : 'on';

    Future<_AskerState> open(WidgetTester tester) async {
      useScreen(tester, Screens.phone);
      await pumpPage(tester, demoSchool(), const _Asker(), calm: calm);
      await settle(tester, 300);
      return tester.state(find.byType(_Asker));
    }

    testWidgets('a double tap does not answer its own question, motion '
        '$motion', (tester) async {
      final page = await open(tester);
      await tester.tapAt(const Offset(195, 200));
      await settle(tester, 900);
      final places = [
        tester.getCenter(find.text('Yes')),
        tester.getCenter(find.text('No')),
        const Offset(195, 200),
      ];
      await tester.tap(find.text('No'));
      await settle(tester, 900);
      page.answers.clear();

      for (final at in places) {
        for (final gap in [60, 160, 300]) {
          await twice(tester, at, gap);
          expect(find.text('Really?'), findsOneWidget, reason: '$at, $gap ms');
          expect(page.answers, isEmpty, reason: '$at, $gap ms');
          await tester.tap(find.text('No'));
          await settle(tester, 900);
          expect(page.answers, [false]);
          page.answers.clear();
        }
      }
    });

    testWidgets('a double tap on an answer presses nothing under the sheet, '
        'motion $motion', (tester) async {
      final page = await open(tester);
      for (final (answer, value) in [('Yes', true), ('No', false)]) {
        for (final gap in [60, 160, 300]) {
          page.presses = 0;
          await tester.tapAt(const Offset(195, 200));
          await settle(tester, 900);
          await twice(tester, tester.getCenter(find.text(answer)), gap);
          expect(page.answers, [value]);
          expect(page.presses, 1, reason: '$answer, $gap ms');
          expect(find.text('Really?'), findsNothing);
          page.answers.clear();
        }
      }
    });

    testWidgets('a tap beside the sheet closes it as soon as it stands, '
        'motion $motion', (tester) async {
      final page = await open(tester);
      await tester.tapAt(const Offset(195, 200));
      await settle(tester, 400);
      await tester.tapAt(const Offset(195, 100));
      await settle(tester, 900);
      expect(page.answers, [false]);
    });
  }

  testWidgets('homework is not taken back by a double tap', (tester) async {
    // On this phone the question opens with its answer right under the finger.
    useScreen(tester, Screens.small, top: 20, bottom: 0);
    tester.platformDispatcher.textScaleFactorTestValue = 1.6;
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    final s = demoSchool();
    s.session
      ..signInAs(Cast.okafor)
      ..learnSun()
      ..setReduceMotion(on: true);
    await tester.pumpWidget(SundialApp(school: s));
    await settle(tester, 900);
    final set = s.homework.assign(
      classId: '8B',
      subjectId: 'science',
      teacherId: Cast.okafor,
      title: 'Why the sky is blue',
      brief: 'Explain it to someone in Grade 5.',
      dueOn: s.clock.now.add(const Duration(days: 2)),
      points: 20,
    );
    tester
        .state<NavigatorState>(find.byType(Navigator).last)
        .context
        .open(Feature.homework, arg: set.id);
    await settle(tester, 900);
    final list = tester
        .state<ScrollableState>(find.byType(Scrollable).hitTestable().first)
        .position;
    list.jumpTo(list.maxScrollExtent);
    await settle(tester, 400);
    await twice(
      tester,
      tester.getCenter(find.text('Take this homework back')),
      160,
    );
    expect(find.text('Take this homework back?'), findsOneWidget);
    expect(s.homework.find(set.id), isNotNull);
  });
}
