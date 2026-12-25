import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:school_app/app/feature.dart';
import 'package:school_app/app/pages.dart';
import 'package:school_app/core/core.dart';
import 'package:school_app/data/data.dart';
import 'package:school_app/features/family/decline_sheet.dart';
import 'package:school_app/features/money/add_spending.dart';
import 'package:school_app/features/progress/planner_add.dart';

import '../support/harness.dart';

const _question = 'Leave without finishing?';

Future<void> _tap(WidgetTester tester, Finder finder) async {
  await tester.ensureVisible(finder.first);
  await settle(tester, 300);
  await tester.tap(finder.first);
  await settle(tester, 900);
}

Future<void> _back(WidgetTester tester) async {
  await tester.binding.handlePopRoute();
  await settle(tester, 900);
}

/// Opens [page] on top of another one, so that there is a way back.
Future<void> _open(
  WidgetTester tester,
  School school,
  Role role,
  void Function(BuildContext) open,
) async {
  useScreen(tester, Screens.phone);
  await pumpPage(
    tester,
    school,
    Builder(
      builder: (context) => Scaffold(
        body: Center(child: AppButton('Open', onPressed: () => open(context))),
      ),
    ),
    role: role,
  );
  await _tap(tester, find.text('Open'));
}

void Function(BuildContext) _page(Feature feature, [String? arg]) =>
    (context) => Navigator.push(
      context,
      MaterialPageRoute<void>(builder: (_) => appPages.build(feature, arg)),
    );

void main() {
  setUpAll(loadAppFonts);

  group('a sheet with writing in it asks before it closes:', () {
    final sheets = <String, (Role, void Function(BuildContext, School))>{
      'why time off is declined': (
        Role.teacher,
        (context, s) =>
            askWhyNot(context, s.leave.forApprover(Cast.okafor).first),
      ),
      'something bought': (
        Role.accountant,
        (context, s) => showAddSpending(context),
      ),
      'a task': (
        Role.student,
        (context, s) => editTask(context, s.learning.tasksFor(Cast.maya).first),
      ),
    };
    for (final MapEntry(key: name, value: (role, open)) in sheets.entries) {
      testWidgets(name, (tester) async {
        final s = demoSchool();
        await _open(tester, s, role, (context) => open(context, s));
        await _back(tester);
        expect(find.text(_question), findsNothing);
        expect(find.byType(TextField), findsNothing);

        await _tap(tester, find.text('Open'));
        await tester.enterText(find.byType(TextField).first, 'Half a sentence');
        await settle(tester, 300);
        await _back(tester);
        expect(find.text(_question), findsOneWidget);
        await _tap(tester, find.text('Keep writing'));
        expect(find.text('Half a sentence'), findsOneWidget);
        await _back(tester);
        await _tap(tester, find.text('Leave'));
        expect(find.byType(TextField), findsNothing);
        expect(tester.takeException(), isNull);
      });
    }
  });

  testWidgets('a phone number that is half typed is not lost', (tester) async {
    final s = demoSchool();
    await _open(tester, s, Role.parent, _page(Feature.profile));
    await _tap(tester, find.text('Change phone'));
    await tester.enterText(find.byType(TextField), '555 01');
    await settle(tester, 300);
    await _back(tester);
    expect(find.text(_question), findsOneWidget);
  });

  testWidgets('a reason for coming in late asks only while it counts', (
    tester,
  ) async {
    final s = demoSchool();
    await _open(tester, s, Role.frontDesk, _page(Feature.lateLog));
    await _tap(tester, find.text('Log a late arrival'));
    await tester.enterText(find.byType(TextField), 'Ibrahim');
    await settle(tester, 500);
    await _tap(tester, find.textContaining('Ishaan Ibrahim'));
    await _tap(tester, find.text('Something else'));
    await tester.enterText(find.byType(TextField), 'The road was closed');
    await settle(tester, 300);
    await _back(tester);
    expect(find.text(_question), findsOneWidget);
    await _tap(tester, find.text('Keep writing'));
    // One of the usual reasons takes its place.
    await _tap(tester, find.text('Traffic'));
    await _back(tester);
    expect(find.text(_question), findsNothing);
    expect(find.text('Traffic'), findsNothing);
  });

  testWidgets('a note about an applicant is safe once it is saved', (
    tester,
  ) async {
    final s = demoSchool();
    final a = s.admissions.applicants.first;
    await _open(tester, s, Role.admin, _page(Feature.admissions, a.id));
    await tester.ensureVisible(find.byType(TextField));
    await tester.enterText(find.byType(TextField), 'Call back on Friday');
    await settle(tester, 500);
    await _back(tester);
    expect(find.text(_question), findsOneWidget);
    await _tap(tester, find.text('Keep writing'));
    await _tap(tester, find.text('Save note'));
    await _back(tester);
    expect(find.text(_question), findsNothing);
    expect(find.text('Open'), findsOneWidget);
    expect(s.admissions.applicants.first.note, 'Call back on Friday');
  });

  testWidgets('two open rows ask one question', (tester) async {
    final s = demoSchool();
    await _open(tester, s, Role.admin, _page(Feature.school));
    final info = s.directory.info;
    await _tap(tester, find.text(info.phone));
    await tester.enterText(find.byType(TextField).last, '+1 555 0199');
    await settle(tester, 300);
    await _tap(tester, find.text(info.address));
    await settle(tester, 300);
    await tester.enterText(find.byType(TextField).first, '1 New Road');
    await settle(tester, 300);
    expect(find.byType(TextField), findsNWidgets(2));
    await _back(tester);
    expect(find.text(_question), findsOneWidget);
    await _tap(tester, find.text('Keep writing'));
    expect(find.text(_question), findsNothing);
    // One row saved leaves the other to ask.
    await _tap(tester, find.text('Save'));
    await _back(tester);
    expect(find.text(_question), findsOneWidget);
    await _tap(tester, find.text('Leave'));
    expect(find.text('Open'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('a bus check that has been started is not thrown away', (
    tester,
  ) async {
    final s = demoSchool();
    await _open(tester, s, Role.driver, _page(Feature.vehicleCheck));
    if (find.text('Check it again').evaluate().isNotEmpty) {
      await _tap(tester, find.text('Check it again'));
    }
    await _back(tester);
    expect(find.text(_question), findsNothing);

    await _tap(tester, find.text('Open'));
    if (find.text('Check it again').evaluate().isNotEmpty) {
      await _tap(tester, find.text('Check it again'));
    }
    await tester.enterText(find.byType(TextField).last, 'A wiper is loose');
    await settle(tester, 300);
    await _back(tester);
    expect(find.text(_question), findsOneWidget);
    expect(
      find.text('What you have checked so far will be lost.'),
      findsOneWidget,
    );
    await _tap(tester, find.text('Keep checking'));
    expect(find.text('A wiper is loose'), findsOneWidget);
    await _back(tester);
    await _tap(tester, find.text('Leave'));
    expect(find.text('Open'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
