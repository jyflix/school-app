import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:school_app/app/nav.dart';
import 'package:school_app/core/core.dart';
import 'package:school_app/data/data.dart';
import 'package:school_app/features/money/lunch_menu.dart';
import 'package:school_app/features/teaching/register_seat.dart';

import '../support/harness.dart';
import '../support/page_steps.dart';

final _tuesday = DateTime(2026, 3, 17);
final _wednesday = DateTime(2026, 3, 18);

void main() {
  setUpAll(loadAppFonts);

  /// Something on the menu of a day that a child may eat.
  Dish safe(School s, String student, DateTime day, [int n = 0]) => s.canteen
      .menuOn(day)
      .where((d) => s.canteen.conflicts(d, student).isEmpty)
      .elementAt(n);

  /// Follows a link from an empty page, that going back leads to. The mother of
  /// Maya and Leo has [picked] one of them.
  Future<void> follow(
    WidgetTester tester,
    School s,
    String link, {
    String as = Cast.anita,
    String picked = Cast.maya,
  }) async {
    s.session
      ..signInAs(as)
      ..pickChild(picked);
    useScreen(tester, const Size(390, 1700));
    await tester.pumpWidget(const SizedBox());
    late BuildContext page;
    await pumpPage(
      tester,
      s,
      Builder(
        builder: (context) {
          page = context;
          return const Scaffold(body: Text('Where it began'));
        },
      ),
    );
    page.openLink(link);
    await settle(tester, 1300);
  }

  testWidgets('a slip for both children opens for the one who is picked', (
    tester,
  ) async {
    final s = demoSchool();
    final slip = s.family.createForm(
      title: 'Photos on the school website',
      details: 'We would like to use class photos.',
      classIds: const ['5A', '8B'],
      dueOn: DateTime(2026, 3, 27),
      createdBy: Cast.cho,
    );
    void sign(String student) => s.family.sign(
      slip.id,
      studentId: student,
      signedBy: Cast.anita,
      agreed: true,
      signature: const [],
    );

    await follow(tester, s, 'consents:${slip.id}', picked: Cast.leo);
    expect(find.text('Sign for Leo'), findsOne);
    // Once Leo's is signed, it is the other one that still needs an answer.
    sign(Cast.leo);
    await follow(tester, s, 'consents:${slip.id}', picked: Cast.leo);
    expect(find.text('Sign for Maya'), findsOne);
    // With both signed it is about the child who is picked again.
    sign(Cast.maya);
    await follow(tester, s, 'consents:${slip.id}', picked: Cast.leo);
    expect(find.text('For Leo Fernandes, class 5A'), findsOne);
  });

  group('news about one child opens on that child', () {
    late School s;
    setUp(() => s = demoSchool());

    /// Where news to their mother leads.
    String link(String title) =>
        s.inbox.forPerson(Cast.anita).firstWhere((a) => a.title == title).link!;

    /// Sets the dates of an exam. Returns its id.
    String exam(List<String> classIds) {
      s.exams.schedule(
        name: 'Spring check',
        startsOn: DateTime(2026, 3, 25),
        startMinute: 9 * 60,
        minutes: 45,
        classIds: classIds,
        subjectIds: const ['math'],
      );
      return s.exams.exams.firstWhere((e) => e.name == 'Spring check').id;
    }

    testWidgets('when it is about exam dates', (tester) async {
      final id = exam(['5A']);
      await follow(tester, s, link('Spring check dates are out'));
      expect(s.session.focusStudent.id, Cast.leo);
      expect(find.text('Spring check'), findsOne);
      s.exams.move(
        id,
        startsOn: DateTime(2026, 3, 26),
        startMinute: 9 * 60,
        minutes: 45,
      );
      await follow(tester, s, link('New dates for Spring check'));
      expect(s.session.focusStudent.id, Cast.leo);
      s.exams.cancel(id);
      await follow(tester, s, link('Spring check cancelled'));
      expect(s.session.focusStudent.id, Cast.leo);
      expect(find.text('Spring check'), findsNothing);
    });

    testWidgets('when it is about results', (tester) async {
      final id = exam(['5A', '8B']);
      final paper = s.exams.papers(examId: id, classId: '5A').single;
      s.exams
        ..setMark(paper.id, Cast.leo, 70)
        ..publish(id);
      await follow(tester, s, link('Spring check results are out'));
      expect(s.session.focusStudent.id, Cast.leo);
      expect(find.text('Leo Fernandes'), findsOne);
      // With the mark gone it is about nobody, and says what it always did.
      s.exams.setMark(paper.id, Cast.leo, null);
      await follow(tester, s, 'reportCard:$id');
      expect(s.session.focusStudent.id, Cast.maya);
      expect(find.text('No marks for Spring check'), findsOne);
    });

    testWidgets('but not when it is about the one who is picked as well', (
      tester,
    ) async {
      final id = exam(['5A', '8B']);
      for (final p in s.exams.papers(examId: id)) {
        s.exams.setMark(p.id, p.classId == '5A' ? Cast.leo : Cast.maya, 70);
      }
      s.exams.publish(id);
      for (final child in [Cast.leo, Cast.maya]) {
        for (final title in ['dates are out', 'results are out']) {
          await follow(tester, s, link('Spring check $title'), picked: child);
          expect(s.session.focusStudent.id, child);
        }
      }
    });

    testWidgets('when it is about homework that was taken back', (
      tester,
    ) async {
      final homework = s.homework.assign(
        classId: '5A',
        subjectId: 'english',
        teacherId: Cast.okafor,
        title: 'Read chapter four',
        brief: 'Read it.',
        dueOn: DateTime(2026, 3, 20, 17),
      );
      s.homework
        ..markSeen(homework.id, Cast.leo, Cast.anita)
        ..takeBack(homework.id);
      await follow(tester, s, link("Leo's English homework was taken back"));
      expect(s.session.focusStudent.id, Cast.leo);
      expect(find.textContaining('Leo has'), findsOne);
    });

    testWidgets('when it is about a bill that was taken back', (tester) async {
      final bill = s.finance.unpaidFor(Cast.leo).firstWhere((i) => i.paid == 0);
      s.finance.takeBack([bill.id]);
      await follow(tester, s, link('Bill taken back'));
      expect(s.session.focusStudent.id, Cast.leo);
      expect(find.text('Left to pay'), findsOne);
      // The bills of a child who has left are among those of the other one.
      s.directory.setActive(Cast.leo, active: false);
      await follow(tester, s, link('Bill taken back'));
      expect(find.text('Left to pay'), findsOne);
    });
  });

  group('time off that is called off', () {
    final thursday = DateTime(2026, 3, 19);

    /// Wednesday off for Leo, which cancelled his lunch. The money for it has
    /// gone to another one since.
    (School, String) timeOff() {
      final s = demoSchool();
      expect(
        s.canteen.order(Cast.leo, _wednesday, [
          safe(s, Cast.leo, _wednesday).id,
        ]),
        isNull,
      );
      s.leave.apply(
        personId: Cast.leo,
        requestedBy: Cast.anita,
        kind: LeaveKind.family,
        from: _wednesday,
        to: _wednesday,
        reason: 'A wedding',
      );
      final id = s.leave.madeBy(Cast.anita).first.id;
      s.leave.decide(id, approve: true);
      expect(
        s.canteen.order(Cast.leo, thursday, [safe(s, Cast.leo, thursday).id]),
        isNull,
      );
      return (s, id);
    }

    testWidgets('does not promise a lunch that cannot be ordered', (
      tester,
    ) async {
      final (s, id) = timeOff();
      await openPage(tester, s, Feature.leave, as: Cast.anita, arg: id);
      await press(tester, button('Cancel this time off'));
      expect(find.textContaining('ordered again'), findsNothing);
      expect(
        find.textContaining(
          'Lunch on Wednesday 18 March is still cancelled. '
          'Not enough in the wallet.',
        ),
        findsOne,
      );
      await press(tester, button('Cancel this time off').last);
      expect(s.leave.request(id), isNull);
      expect(s.canteen.orderFor(Cast.leo, _wednesday), isNull);
    });

    testWidgets('promises it once there is money for it', (tester) async {
      final (s, id) = timeOff();
      s.canteen.topUp(Cast.leo, 2000, by: Cast.anita);
      await openPage(tester, s, Feature.leave, as: Cast.anita, arg: id);
      await press(tester, button('Cancel this time off'));
      expect(
        find.textContaining('Lunch on Wednesday 18 March is ordered again.'),
        findsOne,
      );
      await press(tester, button('Cancel this time off').last);
      expect(s.canteen.orderFor(Cast.leo, _wednesday), isNotNull);
    });
  });

  group('a mark on a register that is not saved yet', () {
    late School s;

    AttendanceMark seat(WidgetTester tester) => tester
        .widgetList<RegisterSeat>(find.byType(RegisterSeat))
        .singleWhere((w) => w.student.id == Cast.maya)
        .mark;

    /// Taps Maya's seat some times.
    Future<void> tap(WidgetTester tester, int times) async {
      for (var i = 0; i < times; i++) {
        await tester.tap(
          find.byWidgetPredicate(
            (w) => w is RegisterSeat && w.student.id == Cast.maya,
          ),
        );
        await settle(tester, 300);
      }
    }

    /// Time off for Maya that starts today, approved or still waiting.
    String timeOff({bool approve = true}) {
      s.leave.apply(
        personId: Cast.maya,
        requestedBy: Cast.anita,
        kind: LeaveKind.sick,
        from: _tuesday,
        to: _wednesday,
        reason: 'A fever',
      );
      final id = s.leave.madeBy(Cast.anita).first.id;
      if (approve) s.leave.decide(id, approve: true);
      return id;
    }

    Iterable<String> news() =>
        s.inbox.forPerson(Cast.anita).map((a) => a.title);

    setUp(() => s = demoSchool());

    testWidgets('gives way to time off that is approved', (tester) async {
      await follow(tester, s, 'register:8B', as: Cast.okafor);
      await tap(tester, 2);
      expect(seat(tester), AttendanceMark.absent);
      final id = timeOff();
      await settle(tester, 600);
      expect(seat(tester), AttendanceMark.excused);
      // Taken back, it is up to the teacher's own mark again.
      s.leave.reopen(id);
      await settle(tester, 600);
      expect(seat(tester), AttendanceMark.absent);
      s.leave.decide(id, approve: true);
      await settle(tester, 600);

      await press(tester, button('Save register'));
      expect(s.attendance.markFor(Cast.maya, _tuesday), AttendanceMark.excused);
      expect(news(), contains('Leave approved'));
      expect(news(), isNot(contains('Maya was marked absent today')));
    });

    testWidgets('gives way to an arrival at the front desk', (tester) async {
      await follow(tester, s, 'register:8B', as: Cast.okafor);
      await tap(tester, 2);
      s.frontDesk.logLate(Cast.maya, 'Overslept');
      await settle(tester, 600);
      expect(seat(tester), AttendanceMark.late);
      await press(tester, button('Save register'));
      expect(s.attendance.markFor(Cast.maya, _tuesday), AttendanceMark.late);
      expect(news(), isNot(contains('Maya was marked absent today')));
    });

    testWidgets('stays when the time off under it ends', (tester) async {
      final id = timeOff();
      await follow(tester, s, 'register:8B', as: Cast.okafor);
      expect(seat(tester), AttendanceMark.excused);
      // She came in after all, and late.
      await tap(tester, 2);
      expect(seat(tester), AttendanceMark.late);
      s.leave.comeBack(id, _tuesday, by: Cast.anita);
      await settle(tester, 600);
      expect(seat(tester), AttendanceMark.late);
    });

    testWidgets('is asked about on leaving only while it counts', (
      tester,
    ) async {
      Future<void> back() async {
        await tester.binding.handlePopRoute();
        await settle(tester, 900);
      }

      await follow(tester, s, 'register:8B', as: Cast.okafor);
      await tap(tester, 2);
      await back();
      expect(find.text('Leave without saving?'), findsOne);
      await press(tester, button('Stay'));
      timeOff();
      await settle(tester, 600);
      await back();
      expect(find.text('Leave without saving?'), findsNothing);
      expect(find.text('Where it began'), findsOne);
    });
  });

  testWidgets('a register taken on a later day says which day that was', (
    tester,
  ) async {
    final (s, forward) = tickingSchool();
    forward(const Duration(hours: 23));
    s.clock.wake();
    for (final day in [_tuesday, _wednesday]) {
      s.attendance.take(
        classId: '8B',
        date: day,
        marks: s.attendance.suggested('8B', day),
        by: Cast.okafor,
      );
    }
    await openPage(tester, s, Feature.register, as: Cast.okafor, arg: '8B');
    expect(find.text('9:24 am'), findsOne);
    await press(tester, find.text('17'), 1000);
    expect(find.text('Wed 9:24 am'), findsOne);
  });

  group('half a mark typed over one that families can see', () {
    const paper = 'ex-mid-8B-science';
    late School s;
    late double before;

    /// Asks to change Maya's mark, and types one digit of the new one.
    Future<void> typeOne(WidgetTester tester) async {
      s = demoSchool();
      before = s.exams.mark(paper, Cast.maya)!;
      await openPage(tester, s, Feature.gradebook, as: Cast.okafor, arg: paper);
      await press(tester, find.text('Maya Fernandes'));
      await press(tester, button('Change the mark'));
      await press(
        tester,
        find.descendant(of: find.byType(Keypad), matching: find.text('8')),
      );
    }

    Iterable<String> news() =>
        s.inbox.forPerson(Cast.anita).map((a) => a.title);

    for (final (how, leave)
        in <(String, Future<void> Function(WidgetTester tester))>[
          ('going back', (tester) => tester.binding.handlePopRoute()),
          (
            'tapping the row again',
            (tester) => press(tester, find.text('Maya Fernandes').first),
          ),
          (
            'going on to another student',
            (tester) async {
              await press(tester, find.text('Kofi Mbatha'));
              await press(tester, button('Change the mark'));
            },
          ),
          ('opening another class', (tester) => press(tester, find.text('7A'))),
        ]) {
      testWidgets('is given up by $how', (tester) async {
        await typeOne(tester);
        await leave(tester);
        await settle(tester, 900);
        expect(s.exams.mark(paper, Cast.maya), before);
        expect(news(), isNot(contains("Maya's Science mark has changed")));
      });
    }

    testWidgets('counts when the teacher says that it is done', (tester) async {
      await typeOne(tester);
      await press(tester, button('Done'));
      expect(s.exams.mark(paper, Cast.maya), 8);
      expect(news(), contains("Maya's Science mark has changed"));
    });
  });

  testWidgets('a child seen at the door is not said to be new to the class', (
    tester,
  ) async {
    final s = demoSchool();
    s.frontDesk.logLate(Cast.maya, 'Overslept');
    s.attendance.take(
      classId: '8B',
      date: _tuesday,
      marks: {
        ...s.attendance.suggested('8B', _tuesday),
        Cast.maya: AttendanceMark.absent,
      },
      by: Cast.okafor,
    );
    await openPage(tester, s, Feature.today, as: Cast.anita);
    expect(find.textContaining('joined the class'), findsNothing);
    expect(find.text('Came in at 10:24 am.'), findsOne);
  });

  group('a lunch that is only changed', () {
    final thursday = DateTime(2026, 3, 19);
    final money = Fmt(now: _tuesday, use24Hour: false, currency: r'$').money;
    late School s;
    late Dish first, second;

    Future<void> tap(WidgetTester tester, String text) =>
        press(tester, find.text(text), 900);

    /// Lunch for Maya, who has one dish ordered for tomorrow and now has two on
    /// the tray. The page is turned to the day after.
    Future<void> open(WidgetTester tester) async {
      s = demoSchool();
      first = safe(s, Cast.maya, _wednesday);
      second = safe(s, Cast.maya, _wednesday, 1);
      expect(s.canteen.order(Cast.maya, _wednesday, [first.id]), isNull);
      await openPage(
        tester,
        s,
        Feature.canteen,
        as: Cast.anita,
        arg: Cast.maya,
      );
      await tap(tester, '18');
      await tap(tester, second.name);
      await tap(tester, '19');
    }

    testWidgets('is not offered as a new one from another day', (tester) async {
      await open(tester);
      final price = money(first.price + second.price);
      await press(tester, find.text('Change lunch for tomorrow to $price'));
      expect(s.canteen.orderFor(Cast.maya, _wednesday)!.dishIds, [
        first.id,
        second.id,
      ]);
    });

    testWidgets('comes with others for what is still to pay', (tester) async {
      await open(tester);
      final before = s.canteen.balance(Cast.maya);
      final dish = safe(s, Cast.maya, thursday);
      await tap(tester, dish.name);
      final cost = second.price + dish.price;
      await press(tester, find.text('Order 2 lunches for ${money(cost)}'));
      expect(s.canteen.balance(Cast.maya), before - cost);
    });

    testWidgets('may give money back', (tester) async {
      await open(tester);
      // Tacos and corn for $5.90, and then without the tacos.
      expect(
        s.canteen.order(Cast.maya, thursday, ['d-taco', 'd-corn']),
        isNull,
      );
      await settle(tester, 600);
      final before = s.canteen.balance(Cast.maya);
      await tap(tester, s.canteen.dish('d-taco').name);
      await press(tester, find.text('Change 2 lunches'));
      expect(
        s.canteen.balance(Cast.maya),
        before - second.price + s.canteen.dish('d-taco').price,
      );
    });
  });

  testWidgets('the menu of one child never lies on that of the other', (
    tester,
  ) async {
    await openPage(
      tester,
      demoSchool(),
      Feature.canteen,
      as: Cast.anita,
      arg: Cast.leo,
    );
    await tester.tap(find.text('Maya'));
    for (var ms = 0; ms < 400; ms += 40) {
      await tester.pump(const Duration(milliseconds: 40));
      expect(find.byType(LunchMenu), findsOne, reason: '$ms ms');
    }
    // Days still fade into each other.
    await tester.tap(find.text('18'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 40));
    expect(find.byType(LunchMenu), findsExactly(2));
    await settle(tester, 600);
    expect(find.byType(LunchMenu), findsOne);
  });

  group('a lunch that is not ordered when orders close', () {
    late School s;
    late void Function(Duration) forward;

    /// Lunch for Maya, two minutes before orders close.
    Future<void> open(WidgetTester tester, [DateTime? day]) async {
      day ??= _tuesday;
      (s, forward) = tickingSchool(
        DateTime(day.year, day.month, day.day, 11, 38),
      );
      await openPage(
        tester,
        s,
        Feature.canteen,
        as: Cast.anita,
        arg: Cast.maya,
      );
    }

    Future<void> pass(WidgetTester tester, Duration time) async {
      forward(time);
      s.clock.wake();
      await settle(tester, 1000);
    }

    Future<void> tap(WidgetTester tester, String text) =>
        press(tester, find.text(text), 900);

    testWidgets('is spoken of on the day it was for', (tester) async {
      await open(tester);
      await tap(tester, safe(s, Cast.maya, _tuesday).name);
      expect(find.textContaining('Order lunch for'), findsOne);
      await pass(tester, const Duration(minutes: 2));
      // Today is still what they are looking at.
      expect(find.text('Order lunch'), findsNothing);
      expect(
        find.text(
          'Orders for today closed at 11:40 am, so Maya has no lunch today.',
        ),
        findsOne,
      );
      // Another day can be chosen.
      await tap(tester, '18');
      await tap(tester, safe(s, Cast.maya, _wednesday).name);
      expect(find.textContaining('Order lunch for'), findsOne);
      expect(find.textContaining('Maya has no lunch today.'), findsOne);
      // By the next morning it is old news, and there is a new menu.
      await pass(tester, const Duration(hours: 21));
      expect(find.textContaining('no lunch today'), findsNothing);
    });

    testWidgets('is not left out when others are ordered with it', (
      tester,
    ) async {
      await open(tester);
      await tap(tester, safe(s, Cast.maya, _tuesday).name);
      await tap(tester, '18');
      await tap(tester, safe(s, Cast.maya, _wednesday).name);
      expect(find.textContaining('Order 2 lunches for'), findsOne);
      await pass(tester, const Duration(minutes: 2));
      expect(find.textContaining('Maya has no lunch today.'), findsOne);
      await press(tester, find.textContaining('Order lunch for'));
      expect(s.canteen.orderFor(Cast.maya, _wednesday), isNotNull);
      expect(find.textContaining('Maya has no lunch today.'), findsOne);
    });

    testWidgets('may be for the other child, or a change', (tester) async {
      await open(tester);
      final first = safe(s, Cast.maya, _tuesday);
      expect(s.canteen.order(Cast.maya, _tuesday, [first.id]), isNull);
      await settle(tester, 600);
      await tap(tester, safe(s, Cast.maya, _tuesday, 1).name);
      await tap(tester, 'Leo');
      await tap(tester, safe(s, Cast.leo, _tuesday).name);
      await pass(tester, const Duration(minutes: 2));
      expect(
        find.text(
          'Orders for today closed at 11:40 am, so Leo has no lunch today '
          "and Maya's lunch stays as it was ordered.",
        ),
        findsOne,
      );
      expect(s.canteen.orderFor(Cast.maya, _tuesday)!.dishIds, [first.id]);
    });

    testWidgets('on a Friday turns to the next week', (tester) async {
      final friday = DateTime(2026, 3, 20);
      await open(tester, friday);
      await tap(tester, safe(s, Cast.maya, friday).name);
      await pass(tester, const Duration(minutes: 2));
      expect(find.textContaining('Maya has no lunch today.'), findsOne);
      await tap(tester, safe(s, Cast.maya, DateTime(2026, 3, 23)).name);
      expect(find.textContaining('Order lunch for'), findsOne);
    });

    testWidgets('and one that was only looked at is not', (tester) async {
      await open(tester);
      final dish = safe(s, Cast.maya, _tuesday).name;
      await tap(tester, dish);
      // Off the tray again.
      await tap(tester, dish);
      await pass(tester, const Duration(minutes: 2));
      expect(find.textContaining('no lunch today'), findsNothing);
    });
  });
}
