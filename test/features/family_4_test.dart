import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:school_app/app/nav.dart';
import 'package:school_app/app/pages.dart';
import 'package:school_app/core/core.dart';
import 'package:school_app/data/data.dart';
import 'package:school_app/features/family/slip_away.dart';

import '../support/harness.dart';

Widget _page(Feature feature, [String? arg]) => appPages.build(feature, arg);

Future<void> _tap(WidgetTester tester, Finder what, {int wait = 700}) async {
  await tester.ensureVisible(what);
  await settle(tester, 300);
  await tester.tap(what);
  await settle(tester, wait);
}

Future<void> _frames(WidgetTester tester, String name, List<int> at) async {
  var passed = 0;
  for (final ms in at) {
    while (passed < ms) {
      final step = ms - passed < 50 ? ms - passed : 50;
      await tester.pump(Duration(milliseconds: step));
      passed += step;
    }
    await shot(tester, '$name-${ms.toString().padLeft(4, '0')}');
  }
}

/// Writes something like "Anita" on the pad with one finger.
Future<void> _scribble(WidgetTester tester) async {
  await tester.ensureVisible(find.byType(PenPad));
  await settle(tester, 300);
  final pad = tester.getRect(find.byType(PenPad));
  Offset at(double x, double y) =>
      Offset(pad.left + pad.width * x, pad.top + pad.height * y);
  const strokes = [
    [(.1, .8), (.15, .5), (.2, .25), (.24, .5), (.28, .8)],
    [(.14, .62), (.2, .6), (.27, .6)],
    [
      (.34, .78), (.35, .58), (.39, .52), (.42, .6), (.43, .78), (.48, .74), //
      (.5, .58), (.52, .76), (.57, .72), (.6, .4), (.61, .76), (.66, .74),
      (.7, .58), (.74, .56), (.73, .74), (.78, .72), (.79, .56), (.82, .76),
      (.9, .66),
    ],
  ];
  for (final stroke in strokes) {
    final pen = await tester.startGesture(at(stroke.first.$1, stroke.first.$2));
    for (final (x, y) in stroke.skip(1)) {
      final to = at(x, y);
      await pen.moveTo(to);
      await tester.pump(const Duration(milliseconds: 16));
    }
    await pen.up();
    await tester.pump(const Duration(milliseconds: 30));
  }
}

Consent? _answer(School school, String form, String student) =>
    school.family.form(form)!.answerFor(student);

void main() {
  setUpAll(loadAppFonts);

  group('slips for parents', () {
    testWidgets('signing dries the ink and folds the letter away', (
      tester,
    ) async {
      useScreen(tester, Screens.phone);
      final school = demoSchool();
      await pumpPage(
        tester,
        school,
        _page(Feature.consents),
        role: Role.parent,
      );
      await settle(tester);
      // Soonest first, whichever child it is about.
      expect(
        tester.getTopLeft(find.text('Grade 8 museum trip')).dy,
        lessThan(tester.getTopLeft(find.text('Grade 5 swimming week')).dy),
      );
      await _tap(tester, find.text('Grade 8 museum trip'), wait: 1300);
      await _tap(tester, find.text('I agree'));
      await _scribble(tester);
      await settle(tester, 400);
      await shot(tester, 'ink-0000');
      await tester.ensureVisible(find.text('Sign for Maya'));
      await settle(tester, 400);
      await tester.tap(find.text('Sign for Maya'));
      await tester.pump();
      await _frames(tester, 'ink', [
        250, 600, 1000, 1250, 1500, 1750, 2000, 2200, 2450, 2650, 3500, //
      ]);

      final answer = _answer(school, 'form-trip', Cast.maya)!;
      expect(answer.agreed, isTrue);
      expect(answer.signedBy, Cast.anita);
      expect(answer.signature, hasLength(3));
      expect(find.byType(SlipAway), findsNothing);
      expect(find.text('AGREED'), findsOneWidget);
      expect(
        find.text('Mr Whitlock knows that Maya may take part.'),
        findsOneWidget,
      );
      // The other child's slip is offered next.
      expect(find.text('Still to sign for Leo'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    testWidgets('an empty signature is refused kindly', (tester) async {
      useScreen(tester, const Size(390, 1100));
      final school = demoSchool();
      await pumpPage(
        tester,
        school,
        _page(Feature.consents, 'form-trip'),
        role: Role.parent,
      );
      await settle(tester);
      await _tap(tester, find.text('Sign for Maya'));
      expect(find.text('Tick one of the two boxes.'), findsOneWidget);
      expect(find.textContaining('Your signature is missing.'), findsOneWidget);
      await shot(tester, 'slip-refused');

      await _tap(tester, find.text('I agree'));
      expect(find.text('Tick one of the two boxes.'), findsNothing);
      // A stray touch is not a signature.
      await tester.tap(find.byType(PenPad));
      await settle(tester, 300);
      await _tap(tester, find.text('Sign for Maya'));
      expect(
        find.text('That is very short. Clear it and sign again.'),
        findsOneWidget,
      );
      expect(_answer(school, 'form-trip', Cast.maya), isNull);

      await _tap(tester, find.text('Clear'));
      await _scribble(tester);
      await settle(tester, 300);
      expect(find.textContaining('very short'), findsNothing);
      await _tap(tester, find.text('Sign for Maya'), wait: 3400);
      expect(_answer(school, 'form-trip', Cast.maya)!.agreed, isTrue);
    });

    testWidgets('saying no works too, and can be changed until it closes', (
      tester,
    ) async {
      useScreen(tester, const Size(390, 1500));
      final school = demoSchool();
      await pumpPage(
        tester,
        school,
        _page(Feature.consents, 'form-swim'),
        role: Role.parent,
      );
      await settle(tester);
      await _tap(tester, find.text('I do not agree'));
      // Anita signed another slip in February, so that can be used again.
      await _tap(tester, find.text('Use my last signature'), wait: 2600);
      await _tap(tester, find.text('Sign for Leo'), wait: 3400);
      expect(_answer(school, 'form-swim', Cast.leo)!.agreed, isFalse);
      expect(find.text('NOT AGREED'), findsOneWidget);
      expect(
        find.text('Ms Brown knows that you said no for Leo.'),
        findsOneWidget,
      );
      await shot(tester, 'slip-no');

      await _tap(tester, find.text('Change my answer'));
      await _tap(tester, find.text('Keep my answer'));
      expect(find.text('NOT AGREED'), findsOneWidget);
      await _tap(tester, find.text('Change my answer'));
      await _tap(tester, find.text('I agree'));
      await _scribble(tester);
      await _tap(tester, find.text('Sign for Leo'), wait: 3400);
      expect(_answer(school, 'form-swim', Cast.leo)!.agreed, isTrue);
      expect(tester.takeException(), isNull);
    });

    testWidgets('one slip about both children is answered for each', (
      tester,
    ) async {
      useScreen(tester, const Size(390, 1300));
      final school = demoSchool();
      final form = school.family.createForm(
        title: 'Theatre evening',
        details: 'A coach home at nine.',
        classIds: const ['5A', '8B'],
        dueOn: DateTime(2026, 3, 27),
        createdBy: Cast.cho,
      );
      await pumpPage(
        tester,
        school,
        _page(Feature.consents, form.id),
        role: Role.parent,
      );
      await settle(tester);
      await _tap(tester, find.text('I agree'));
      await _scribble(tester);
      await _tap(tester, find.text('Sign for Maya'), wait: 3400);
      expect(_answer(school, form.id, Cast.maya)!.agreed, isTrue);
      expect(_answer(school, form.id, Cast.leo), isNull);

      await _tap(tester, find.text('Leo').first);
      expect(find.text('Sign for Leo'), findsOneWidget);
      await _tap(tester, find.text('I do not agree'));
      await _scribble(tester);
      await _tap(tester, find.text('Sign for Leo'), wait: 3400);
      expect(_answer(school, form.id, Cast.leo)!.agreed, isFalse);
      expect(_answer(school, form.id, Cast.maya)!.agreed, isTrue);
    });

    testWidgets('with motion off, signing shows the answer at once', (
      tester,
    ) async {
      useScreen(tester, const Size(390, 1100));
      final school = demoSchool();
      await pumpPage(
        tester,
        school,
        _page(Feature.consents, 'form-trip'),
        role: Role.parent,
        calm: true,
      );
      await settle(tester, 300);
      await _tap(tester, find.text('I agree'), wait: 100);
      await _scribble(tester);
      await tester.tap(find.text('Sign for Maya'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 50));
      expect(find.byType(SlipAway), findsNothing);
      expect(find.text('AGREED'), findsOneWidget);
    });

    testWidgets('a slip that closed without an answer says so', (tester) async {
      useScreen(tester, const Size(390, 1100));
      final (school, advance) = tickingSchool();
      advance(const Duration(days: 6));
      await pumpPage(
        tester,
        school,
        _page(Feature.consents, 'form-trip'),
        role: Role.parent,
      );
      await settle(tester);
      expect(find.textContaining('This slip closed on'), findsOneWidget);
      expect(find.text('Sign for Maya'), findsNothing);
      await shot(tester, 'slip-closed');
    });

    testWidgets('a link to a slip that is gone says so', (tester) async {
      useScreen(tester, Screens.phone);
      await pumpPage(
        tester,
        demoSchool(),
        _page(Feature.consents, 'nothing-here'),
        role: Role.parent,
      );
      await settle(tester);
      expect(find.text('That slip is gone'), findsOneWidget);
    });
  });

  group('slips for staff', () {
    testWidgets('who has not answered, and one reminder', (tester) async {
      useScreen(tester, const Size(390, 1200));
      final school = demoSchool();
      await pumpPage(
        tester,
        school,
        _page(Feature.consents),
        role: Role.teacher,
      );
      await settle(tester);
      await _tap(tester, find.text('Grade 8 museum trip'), wait: 1300);
      expect(find.text('Maya Fernandes'), findsOneWidget);
      final waiting = school.family
          .unanswered('form-trip', classIds: ['8B'])
          .length;
      final before = school.inbox.forPerson(Cast.anita).length;
      await _tap(tester, find.text('Remind $waiting parents'));
      expect(find.text('Reminded $waiting parents just now'), findsOneWidget);
      final alerts = school.inbox.forPerson(Cast.anita);
      expect(alerts, hasLength(before + 1));
      expect(alerts.first.title, 'Still to sign: Grade 8 museum trip');
      expect(alerts.first.link, 'consents:form-trip');
      await shot(tester, 'replies-reminded');

      await _tap(tester, find.text('Agreed').last);
      expect(find.text('Maya Fernandes'), findsNothing);
      expect(find.byType(CustomPaint), findsWidgets);
      await shot(tester, 'replies-agreed');
      await _tap(tester, find.text('Declined').last);
      expect(find.text('Nobody has said no.'), findsOneWidget);
    });

    testWidgets('a new slip names what is missing, then reaches parents', (
      tester,
    ) async {
      useScreen(tester, const Size(390, 1500));
      final school = demoSchool();
      await pumpPage(
        tester,
        school,
        _page(Feature.consents),
        role: Role.teacher,
      );
      await settle(tester);
      await _tap(tester, find.text('New slip'), wait: 1300);
      await _tap(tester, find.text('Send to 20 parents'));
      expect(find.textContaining('Give it a title'), findsOneWidget);
      expect(find.text('Write what they are agreeing to.'), findsOneWidget);
      expect(find.text('Pick the last day to answer.'), findsOneWidget);
      final count = school.family.forms.length;

      await tester.enterText(find.byType(TextField).at(0), 'Pond visit');
      await tester.enterText(
        find.byType(TextField).at(1),
        'We walk to the pond on Friday. Bring boots.',
      );
      await settle(tester, 500);
      await _tap(tester, find.text('Pick a day'), wait: 900);
      await tester.tap(find.text('26').first);
      await settle(tester, 300);
      await _tap(tester, find.text('OK'), wait: 900);
      await shot(tester, 'new-slip-preview');
      await _tap(tester, find.text('Send to 20 parents'), wait: 1500);

      expect(school.family.forms, hasLength(count + 1));
      final form = school.family.forms.first;
      expect(form.title, 'Pond visit');
      expect(form.classIds, ['8B']);
      expect(form.dueOn, DateTime(2026, 3, 26));
      expect(form.createdBy, Cast.okafor);
      expect(school.family.unsigned(Cast.maya), contains(form));
      expect(find.text('Remind 20 parents'), findsOneWidget);
      await shot(tester, 'new-slip-sent');
    });

    testWidgets('links open what is theirs to see', (tester) async {
      useScreen(tester, Screens.phone);
      final school = demoSchool();
      await pumpPage(
        tester,
        school,
        _page(Feature.consents, 'form-swim'),
        role: Role.teacher,
      );
      await settle(tester);
      // Mr Okafor has no class on the swimming slip.
      expect(find.text('That slip is gone'), findsOneWidget);
    });
  });

  group('FamilyStore', () {
    test('unanswered lists who is still to reply, by class', () {
      final school = demoSchool();
      final waiting = school.family.unanswered('form-trip');
      expect(waiting.map((s) => s.id), contains(Cast.maya));
      expect({for (final s in waiting) s.classId}, {'8A', '8B'});
      expect(
        school.family.unanswered('form-trip', classIds: ['8A']),
        waiting.where((s) => s.classId == '8A'),
      );
      expect(school.family.unanswered('nothing-here'), isEmpty);
    });

    test('remind tells each family once and counts the students', () {
      final school = demoSchool();
      final form = school.family.createForm(
        title: 'Theatre evening',
        details: 'A coach home at nine.',
        classIds: const ['5A', '8B'],
        dueOn: DateTime(2026, 3, 27),
        createdBy: Cast.cho,
      );
      expect(school.family.forms.first.id, form.id);
      final students = [
        ...school.directory.studentsIn('5A'),
        ...school.directory.studentsIn('8B'),
      ];
      final before = school.inbox.forPerson(Cast.anita).length;
      expect(school.family.remind(form.id), students.length);
      // Two children in those classes, one reminder.
      expect(school.inbox.forPerson(Cast.anita), hasLength(before + 1));
      expect(
        school.family.remind(form.id, classIds: ['5A']),
        school.directory.studentsIn('5A').length,
      );
      expect(school.family.remind('nothing-here'), 0);

      // Nobody is left to remind once everyone has answered.
      for (final s in students) {
        school.family.sign(
          form.id,
          studentId: s.id,
          signedBy: s.guardianIds.first,
          agreed: true,
          signature: const [],
        );
      }
      expect(school.family.remind(form.id), 0);
    });
  });
}
