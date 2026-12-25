import 'package:flutter_test/flutter_test.dart';
import 'package:school_app/app/feature.dart';
import 'package:school_app/data/data.dart';

import '../support/harness.dart';
import '../support/page_steps.dart';

void main() {
  setUpAll(loadAppFonts);

  final today = dayOf(tuesday);
  final thursday = DateTime(2026, 3, 19);
  final friday = DateTime(2026, 3, 20);

  /// Time off that has its answer.
  String answered(
    School s,
    String person,
    String by,
    DateTime from,
    DateTime to, {
    bool approve = true,
  }) {
    s.leave.apply(
      personId: person,
      requestedBy: by,
      kind: LeaveKind.sick,
      from: from,
      to: to,
      reason: 'Flu',
    );
    final id = s.leave.madeBy(by).first.id;
    s.leave.decide(id, approve: approve);
    return id;
  }

  group('someone who is back early', () {
    for (final (who, by, feature) in [
      ('a teacher', Cast.okafor, Feature.leave),
      ('the principal', Cast.cho, Feature.approvals),
    ]) {
      testWidgets('ends their leave, said by $who', (tester) async {
        final s = demoSchool();
        final id = answered(s, Cast.okafor, Cast.okafor, today, friday);
        await openPage(tester, s, feature, as: by, arg: id);
        await press(tester, button('Back early'));
        await chooseDay(tester, thursday);
        await press(tester, button('Back early').last);

        expect(s.leave.request(id)!.backOn, thursday);
        expect(find.text('Back on Thursday 19 March'), findsOneWidget);
        // The other one reads it on the same letter.
        final (other, page) = by == Cast.cho
            ? (Cast.okafor, Feature.leave)
            : (Cast.cho, Feature.approvals);
        await openPage(tester, s, page, as: other, arg: id);
        expect(find.text('Back on Thursday 19 March'), findsOneWidget);
      });
    }

    testWidgets('is a child, and their parent says so', (tester) async {
      final s = demoSchool();
      final id = answered(s, Cast.maya, Cast.anita, today, friday);
      await openPage(tester, s, Feature.leave, as: Cast.anita, arg: id);
      await press(tester, button('Back early'));
      await chooseDay(tester, friday);
      await press(tester, button('Back early').last);
      expect(s.attendance.isExcused(Cast.maya, thursday), isTrue);
      expect(s.attendance.isExcused(Cast.maya, friday), isFalse);
    });

    testWidgets('finds the way there from Today', (tester) async {
      final s = demoSchool();
      answered(s, Cast.okafor, Cast.okafor, today, friday);
      await openPage(tester, s, Feature.today, as: Cast.okafor);
      await press(tester, find.text(Feature.leave.title));
      expect(button('Back early'), findsOneWidget);
    });
  });

  testWidgets('time off that is over cannot be changed', (tester) async {
    final (s, pass) = tickingSchool();
    final id = answered(s, Cast.okafor, Cast.okafor, today, thursday);
    pass(const Duration(days: 3));
    for (final (who, feature) in [
      (Cast.okafor, Feature.leave),
      (Cast.cho, Feature.approvals),
    ]) {
      await openPage(tester, s, feature, as: who, arg: id);
      expect(find.text('APPROVED'), findsOneWidget);
      expect(button('Back early'), findsNothing);
      expect(button('Cancel this time off'), findsNothing);
      expect(button('Decline after all'), findsNothing);
    }
  });

  testWidgets('approved time off can be cancelled before it starts', (
    tester,
  ) async {
    final s = demoSchool();
    final id = answered(s, Cast.okafor, Cast.okafor, thursday, friday);
    await openPage(tester, s, Feature.leave, as: Cast.okafor, arg: id);
    await press(tester, button('Cancel this time off'));
    await press(tester, button('Cancel this time off').last);
    expect(s.leave.request(id), isNull);
    expect(s.leave.staffAway(thursday), isEmpty);
  });

  group('an answer', () {
    testWidgets('can be changed later on its own page', (tester) async {
      final s = demoSchool();
      final id = answered(
        s,
        Cast.okafor,
        Cast.okafor,
        thursday,
        friday,
        approve: false,
      );
      await openPage(tester, s, Feature.approvals, as: Cast.cho, arg: id);
      await press(tester, button('Approve after all'));
      await press(tester, button('Approve'));
      expect(s.leave.request(id)!.status, LeaveStatus.approved);
      expect(find.text('You approved this'), findsWidgets);

      await press(tester, button('Decline after all'));
      await press(tester, button('Decline'));
      expect(s.leave.request(id)!.status, LeaveStatus.declined);
      expect(find.text('You declined this'), findsWidgets);
    });

    for (final calm in [false, true]) {
      testWidgets(
        'given by a slip is taken back at once${calm ? ', without motion' : ''}',
        (tester) async {
          final s = demoSchool();
          List<String> waiting() => [
            for (final r in s.leave.pendingFor(Cast.okafor)) r.id,
          ];
          final before = waiting();
          await openPage(
            tester,
            s,
            Feature.approvals,
            as: Cast.okafor,
            size: Screens.phone,
            calm: calm,
          );
          await press(tester, button('Approve'));
          expect(waiting(), hasLength(before.length - 1));
          await press(tester, find.text('Undo'), 600);
          expect(waiting(), before);
          expect(find.text('2 requests waiting'), findsOneWidget);
          // The letter is back in its place, and can be answered again.
          await press(tester, button('Approve'));
          await press(tester, button('Approve'));
          expect(waiting(), isEmpty);
        },
      );
    }

    testWidgets('is not stopped by a tap on the letter as it goes', (
      tester,
    ) async {
      final s = demoSchool();
      await openPage(
        tester,
        s,
        Feature.approvals,
        as: Cast.okafor,
        size: Screens.phone,
      );
      final top = find.text('Ayaan Morales').first;
      await tester.tap(button('Approve'));
      await tester.pump(const Duration(milliseconds: 60));
      await tester.tap(top);
      await settle(tester, 1200);
      expect(s.leave.pendingFor(Cast.okafor), hasLength(1));
    });

    testWidgets('is taken back while the next letter is on its way out', (
      tester,
    ) async {
      final s = demoSchool();
      await openPage(
        tester,
        s,
        Feature.approvals,
        as: Cast.okafor,
        size: Screens.phone,
      );
      await press(tester, button('Approve'));
      final next = s.leave.pendingFor(Cast.okafor).single.id;
      await tester.tap(button('Approve'));
      await tester.pump(const Duration(milliseconds: 60));
      await tester.tap(find.text('Undo'));
      await settle(tester, 1500);
      expect(s.leave.request(next)!.status, LeaveStatus.approved);
      expect(s.leave.pendingFor(Cast.okafor), hasLength(1));
      await press(tester, button('Approve'));
      expect(s.leave.pendingFor(Cast.okafor), isEmpty);
    });
  });
}
