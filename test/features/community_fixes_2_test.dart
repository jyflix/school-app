import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:school_app/app/nav.dart';
import 'package:school_app/app/pages.dart';
import 'package:school_app/data/data.dart';

import '../support/harness.dart';

Future<void> _open(
  WidgetTester tester,
  School s,
  Feature feature, {
  required String as,
  String? arg,
  Size size = Screens.phone,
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

/// The page as people see it: light, dark, and small with large text.
Future<void> _look(
  WidgetTester tester,
  School s,
  String name,
  Feature feature, {
  required String as,
  String? arg,
}) async {
  for (final (tag, size, scale, brightness) in [
    ('light', Screens.phone, 1.0, Brightness.light),
    ('dark', Screens.phone, 1.0, Brightness.dark),
    ('small', Screens.small, 1.6, Brightness.light),
  ]) {
    await _open(
      tester,
      s,
      feature,
      as: as,
      arg: arg,
      size: size,
      textScale: scale,
      brightness: brightness,
    );
    expect(tester.takeException(), isNull, reason: '$name $tag');
    await shot(tester, '$name-$tag');
  }
}

Future<void> _tap(WidgetTester tester, Finder finder) async {
  await tester.ensureVisible(finder.first);
  await settle(tester, 300);
  await tester.tap(finder.first);
  await settle(tester, 900);
}

void main() {
  setUpAll(loadAppFonts);
  late School s;
  setUp(() => s = demoSchool());

  group('once a teacher has left', () {
    setUp(() => s.directory.setActive(Cast.okafor, active: false));

    testWidgets('no page sends a family to them', (tester) async {
      s.session
        ..signInAs(Cast.anita)
        ..pickChild(Cast.maya);
      for (final f in [Feature.meetings, Feature.child, Feature.directory]) {
        await _open(tester, s, f, as: Cast.anita, size: const Size(390, 2600));
        // Merits he gave stay his.
        expect(find.text('Ms Solberg'), findsWidgets, reason: f.name);
        expect(find.text('Mr Okafor'), findsNothing, reason: f.name);
      }
      await _open(tester, s, Feature.questions, as: Cast.maya);
      await _tap(tester, find.text('Ask a question'));
      expect(find.text('Science'), findsNothing);
    });

    testWidgets('whoever stands in is not called the class teacher', (
      tester,
    ) async {
      for (final f in [Feature.child, Feature.directory]) {
        await _look(tester, s, 'stand-in-${f.name}', f, as: Cast.anita);
        expect(find.textContaining('Looks after 8B for now'), findsOneWidget);
        expect(find.textContaining('Class teacher'), findsNothing);
      }
    });

    testWidgets('an open question says who will answer it', (tester) async {
      s.directory.setActive(Cast.okafor, active: true);
      s.learning.ask(
        studentId: Cast.maya,
        teacherId: Cast.okafor,
        subjectId: 'science',
        question: 'Why is the sky blue?',
      );
      final id = s.learning.doubts(studentId: Cast.maya).first.id;
      s.directory.setActive(Cast.okafor, active: false);
      await _look(
        tester,
        s,
        'left-question',
        Feature.questions,
        as: Cast.maya,
        arg: id,
      );
      expect(find.textContaining('has left the school'), findsOneWidget);
      expect(find.textContaining('when Mr Okafor replies'), findsNothing);
    });
  });

  testWidgets('the principal hears that a day off calls meetings off', (
    tester,
  ) async {
    final slot = s.family.slots(teacherId: Cast.okafor).first;
    s.family.book(slot.id, guardianId: Cast.anita, studentId: Cast.maya);
    s.leave.apply(
      personId: Cast.okafor,
      requestedBy: Cast.okafor,
      kind: LeaveKind.family,
      from: slot.startsAt,
      to: slot.startsAt,
      reason: 'My sister is getting married.',
    );
    final id = s.leave.madeBy(Cast.okafor).first.id;
    await _look(
      tester,
      s,
      'leave-meetings',
      Feature.approvals,
      as: Cast.cho,
      arg: id,
    );
    final booked = s.family
        .slots(teacherId: Cast.okafor)
        .where((x) => x.isBooked)
        .length;
    expect(
      find.textContaining('$booked families have booked a meeting then'),
      findsOneWidget,
    );
  });

  testWidgets('news of a meeting that is off shows the child it was about', (
    tester,
  ) async {
    s.session
      ..signInAs(Cast.anita)
      ..pickChild(Cast.maya);
    s.directory.setActive(Cast.diallo, active: false);
    final news = s.inbox.forPerson(Cast.anita).first;
    expect(news.link, 'meetings:${Cast.leo}');
    await _look(
      tester,
      s,
      'left-meetings',
      Feature.meetings,
      as: Cast.anita,
      arg: Cast.leo,
    );
    expect(s.session.focusStudent.id, Cast.leo);
    expect(find.textContaining('Diallo'), findsNothing);
  });
}
