import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import 'package:school_app/app/app.dart';
import 'package:school_app/app/nav.dart';
import 'package:school_app/app/shell.dart';
import 'package:school_app/core/core.dart';
import 'package:school_app/data/data.dart';
import 'package:school_app/features/account/crowd.dart';
import 'package:school_app/features/account/welcome_fit.dart';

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

  /// Lets time pass in steps as short as on a phone.
  Future<void> smoothly(WidgetTester tester, int time) async {
    for (var ms = 0; ms < time; ms += 20) {
      await tester.pump(const Duration(milliseconds: 20));
    }
  }

  Future<void> twice(WidgetTester tester, Offset at, int gap) async {
    await tester.tapAt(at);
    await smoothly(tester, gap);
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
      await smoothly(tester, 400);
      await tester.tapAt(const Offset(195, 100));
      await settle(tester, 900);
      expect(page.answers, [false]);
    });
  }

  for (final calm in [false, true]) {
    testWidgets('a double tap that changes who you are presses nothing in the '
        'next app, motion ${calm ? 'off' : 'on'}', (tester) async {
      for (final (i, role) in Role.values.indexed) {
        final gap = [60, 160, 300][i % 3];
        useScreen(tester, Screens.phone);
        final s = demoSchool();
        s.session
          ..setReduceMotion(on: calm)
          ..learnSun();
        await tester.pumpWidget(SundialApp(key: UniqueKey(), school: s));
        await settle(tester, 3600);
        final changed = <String>{};
        for (final store in s.stores) {
          if (store == s.session) continue;
          store.addListener(() => changed.add(store.key));
        }

        /// Only the app of [now], as it opens.
        void expectUntouched(Role now) {
          final reason = 'to ${role.name}, $gap ms';
          expect(s.session.role, now, reason: reason);
          expect(find.byType(RoleShell).hitTestable(), findsOneWidget);
          expect(find.byType(BottomSheet), findsNothing, reason: reason);
          final tab = tester.element(find.byType(RoleShell)).read<CurrentTab>();
          expect(tab.value, Feature.today, reason: reason);
          expect(changed, isEmpty, reason: reason);
        }

        await tester.tap(find.text(role.label));
        await settle(tester, 900);
        await tester.tap(find.text(WelcomeWords.goAs(role)));
        await settle(tester, 900);
        await twice(
          tester,
          tester.getCenter(find.widgetWithText(AppButton, 'Sign in')),
          gap,
        );
        expectUntouched(role);

        final next = Role.values[(i + 3) % Role.values.length];
        await tester.tap(find.byType(Avatar).first);
        await settle(tester, 900);
        final person = find.descendant(
          of: find.byType(Crowd),
          matching: find.text(next.label),
        );
        await twice(tester, tester.getCenter(person), gap);
        await settle(tester, 600);
        expectUntouched(next);

        await tester.tap(find.byType(Avatar).first);
        await settle(tester, 900);
        await twice(tester, tester.getCenter(find.text('Sign out')), gap);
        expect(s.session.isSignedIn, isFalse);
        await settle(tester, 3000);
        expect(tester.widget<Crowd>(find.byType(Crowd)).picked, isNull);
      }
    });
  }

  for (final calm in [false, true]) {
    testWidgets('a double tap presses nothing in an app that took a slow phone '
        'a while to build, motion ${calm ? 'off' : 'on'}', (tester) async {
      useScreen(tester, Screens.phone);
      final s = demoSchool()..session.setReduceMotion(on: calm);
      await tester.pumpWidget(SundialApp(school: s));
      await settle(tester, 3600);
      await tester.tap(find.text(Role.accountant.label));
      await settle(tester, 900);
      await tester.tap(find.text(WelcomeWords.goAs(Role.accountant)));
      await settle(tester, 900);
      final button = tester.getCenter(
        find.widgetWithText(AppButton, 'Sign in'),
      );
      await tester.tapAt(button);
      await tester.pump();
      expect(s.session.isSignedIn, isTrue);
      await tester.pump(const Duration(milliseconds: 600));
      await tester.tapAt(button);
      await settle(tester, 1500);
      expect(find.byType(RoleShell).hitTestable(), findsOneWidget);
      expect(find.byType(BottomSheet), findsNothing);
      expect(s.session.changedDemo, isFalse);
      // And soon it answers again.
      await tester.tap(find.byType(Avatar).first);
      await settle(tester, 900);
      expect(find.byType(BottomSheet), findsOneWidget);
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
