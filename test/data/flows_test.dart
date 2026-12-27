import 'package:flutter_test/flutter_test.dart';
import 'package:school_app/data/data.dart';

import '../support/school.dart';

/// Titles of a person's newest notifications, newest first.
List<String> titles(School s, String person) => [
  for (final a in s.inbox.forPerson(person)) a.title,
];

void main() {
  late School s;
  setUp(() => s = demoSchool());

  group('homework', () {
    test('goes from teacher to student and back, and the parent hears', () {
      final h = s.homework.assign(
        classId: '8B',
        subjectId: 'science',
        teacherId: Cast.okafor,
        title: 'Draw a leaf',
        brief: 'Label five parts.',
        dueOn: s.clock.now.add(const Duration(days: 2)),
      );
      expect(titles(s, Cast.maya).first, 'New Science homework');
      expect(s.homework.openFor(Cast.maya).map((x) => x.id), contains(h.id));
      expect(s.homework.statusFor(h, Cast.maya), HomeworkStatus.todo);

      s.homework.saveDraft(h.id, Cast.maya, text: 'Stem');
      expect(s.homework.submissionsFor(h.id), isEmpty);
      s.homework.submit(h.id, Cast.maya, text: 'Stem, vein, tip, edge, pore');
      expect(titles(s, Cast.okafor).first, 'Maya Fernandes handed in work');
      expect(s.homework.toMark(Cast.okafor).last.homeworkId, h.id);

      s.homework.returnWork(
        h.id,
        Cast.maya,
        score: 19,
        comment: 'Neat labels',
        strokes: const [
          PenStroke([.1, .1, .2, .2]),
        ],
      );
      expect(s.homework.statusFor(h, Cast.maya), HomeworkStatus.returned);
      expect(titles(s, Cast.maya).first, 'Draw a leaf is marked');
      expect(
        s.inbox.forPerson(Cast.anita).first.body,
        'Draw a leaf: 19 out of 20.',
      );
      // Marked work cannot be edited afterwards.
      s.homework.saveDraft(h.id, Cast.maya, text: 'Changed');
      expect(
        s.homework.submission(h.id, Cast.maya)!.text,
        contains('Stem, vein'),
      );
    });

    test('becomes overdue on its own', () {
      final (school, advance) = tickingSchool();
      final h = school.homework.byId('hw-8b-math');
      expect(school.homework.statusFor(h, Cast.maya), HomeworkStatus.todo);
      advance(const Duration(hours: 8));
      expect(school.homework.statusFor(h, Cast.maya), HomeworkStatus.overdue);
    });
  });

  group('attendance', () {
    test('taking the register tells the right parents', () {
      final marks = s.attendance.suggested('8B', s.clock.today);
      expect(marks.values.toSet(), {AttendanceMark.present});
      s.attendance.take(
        classId: '8B',
        date: s.clock.today,
        marks: {...marks, Cast.maya: AttendanceMark.absent},
        by: Cast.okafor,
      );
      expect(titles(s, Cast.anita).first, 'Maya was marked absent today');
      expect(s.attendance.registersTaken(s.clock.today), 8);
      expect(s.attendance.streak(Cast.maya), 0);
    });

    test('approved leave excuses the student, even after the register', () {
      s.attendance.take(
        classId: '8B',
        date: s.clock.today,
        marks: {
          ...s.attendance.suggested('8B', s.clock.today),
          Cast.maya: AttendanceMark.absent,
        },
        by: Cast.okafor,
      );
      s.leave.apply(
        personId: Cast.maya,
        requestedBy: Cast.anita,
        kind: LeaveKind.sick,
        from: s.clock.today,
        to: addDays(s.clock.today, 1),
        reason: 'Fever',
      );
      final request = s.leave
          .pendingFor(Cast.okafor)
          .firstWhere((r) => r.personId == Cast.maya);
      expect(titles(s, Cast.okafor).first, contains('Leave request'));
      s.leave.decide(request.id, approve: true, reply: 'Get well soon');
      expect(
        s.attendance.markFor(Cast.maya, s.clock.today),
        AttendanceMark.excused,
      );
      expect(
        s.attendance.suggested('8B', addDays(s.clock.today, 1))[Cast.maya],
        AttendanceMark.excused,
      );
      expect(titles(s, Cast.anita).first.toLowerCase(), contains('approved'));
    });

    test('a late arrival at the desk changes the register', () {
      final student = s.directory
          .studentsIn('7A')
          .firstWhere(
            (x) =>
                s.attendance.markFor(x.id, s.clock.today) ==
                AttendanceMark.present,
          );
      s.frontDesk.logLate(student.id, 'Traffic');
      expect(
        s.attendance.markFor(student.id, s.clock.today),
        AttendanceMark.late,
      );
      expect(
        titles(s, student.guardianIds.first),
        contains('${student.firstName} arrived late'),
      );
    });
  });

  test('a teacher on leave opens cover, and the stand-in gets the lessons', () {
    final request = s.leave
        .pendingFor(Cast.cho)
        .firstWhere((r) => r.personId == Cast.costa);
    final before = s.timetable.covers.length;
    s.leave.decide(request.id, approve: true);
    final opened = s.timetable.covers.skip(before).toList();
    expect(opened, isNotEmpty);
    expect(s.timetable.teacherDay(Cast.costa, request.from), isEmpty);

    final cover = opened.first;
    final free = s.timetable.freeTeachers(cover.date, cover.slot);
    expect(free.map((t) => t.id), isNot(contains(Cast.costa)));
    final standIn = free.first;
    s.timetable.assignCover(cover.id, standIn.id);
    final lesson = s.timetable
        .teacherDay(standIn.id, cover.date)
        .firstWhere((l) => l.lesson.slot == cover.slot);
    expect(lesson.isCovered, isTrue);
    expect(lesson.lesson.classId, cover.classId);
    expect(titles(s, standIn.id).first, 'You are covering ${cover.classId}');
    // Someone already teaching then is no longer free.
    expect(
      s.timetable.freeTeachers(cover.date, cover.slot).map((t) => t.id),
      isNot(contains(standIn.id)),
    );
  });

  group('money', () {
    test('a payment clears the bill and tells the accountant', () {
      final bill = s.finance.unpaidFor(Cast.maya).first;
      final owed = s.finance.outstanding;
      final paidToday = s.finance.collectedOn(s.clock.today);
      final payment = s.finance.pay(
        bill.id,
        amount: bill.balance,
        method: PayMethod.card,
        by: Cast.anita,
      );
      expect(s.finance.invoice(bill.id)!.isPaid, isTrue);
      expect(s.finance.outstanding, owed - payment.amount);
      expect(s.finance.collectedOn(s.clock.today), paidToday + payment.amount);
      expect(s.inbox.forPerson(Cast.bell).first.kind, AlertKind.fee);
    });

    test('nobody can overpay', () {
      final bill = s.finance.unpaidFor(Cast.maya).first;
      final payment = s.finance.pay(
        bill.id,
        amount: bill.balance * 5,
        method: PayMethod.bank,
        by: Cast.anita,
      );
      expect(payment.amount, bill.balance);
      expect(s.finance.invoice(bill.id)!.balance, 0);
    });

    test('payroll pays everyone once', () {
      final month = DateTime(s.clock.now.year, s.clock.now.month);
      final due = s.finance.unpaidStaff(month);
      expect(due, isNotEmpty);
      expect(s.finance.runPayroll(month), hasLength(due.length));
      expect(s.finance.unpaidStaff(month), isEmpty);
      expect(s.finance.runPayroll(month), isEmpty);
      expect(s.finance.payslipsFor(Cast.okafor).first.month, month);
      expect(titles(s, Cast.okafor).first.toLowerCase(), contains('paid'));
    });

    test('issuing fees bills every student in the class', () {
      final before = s.finance.invoices(studentId: Cast.leo).length;
      final sent = s.finance.issue(
        title: 'Swimming',
        lines: const [InvoiceLine('Pool', 4500)],
        classIds: const ['5A'],
        dueOn: addDays(s.clock.today, 10),
      );
      expect(sent, hasLength(s.directory.studentsIn('5A').length));
      expect(s.finance.invoices(studentId: Cast.leo), hasLength(before + 1));
      expect(s.inbox.forPerson(Cast.anita).first.kind, AlertKind.fee);
    });
  });

  group('library', () {
    test('a returned book goes to the next reader in the queue', () {
      final loan = s.library.openLoans.firstWhere(
        (l) => l.bookId == 'bk-hound',
      );
      expect(s.library.available('bk-hound'), 0);
      s.library.returnBook(loan.id);
      expect(s.library.reservationOf('bk-hound', Cast.maya)!.ready, isTrue);
      expect(s.inbox.forPerson(Cast.maya).first.kind, AlertKind.library);
      // It is held for Maya, so nobody else can take it.
      expect(s.library.blockedReason('bk-hound', Cast.leo), isNotNull);
      expect(s.library.issue('bk-hound', Cast.maya), isNotNull);
      expect(s.library.reservationOf('bk-hound', Cast.maya), isNull);
    });

    test('renewing has a limit, and is refused when someone is waiting', () {
      final (s, wait) = tickingSchool();
      final candle = s.library
          .loansOf(Cast.maya)
          .firstWhere((l) => l.isOut && l.bookId == 'bk-candle');
      for (var i = 0; i < LibraryStore.maxRenewals; i++) {
        expect(s.library.renew(candle.id), isNull);
        wait(const Duration(days: 1));
      }
      expect(s.library.renew(candle.id), isNotNull);
      final hound = s.library.openLoans.firstWhere(
        (l) => l.bookId == 'bk-hound',
      );
      expect(s.library.renew(hound.id), isNotNull);
    });

    test('late books are charged', () {
      final late = s.library.overdue.first;
      expect(
        s.library.fineFor(late),
        late.daysLate(s.clock.now) * LibraryStore.finePerDay,
      );
    });
  });

  test('parents follow the bus home, stop by stop', () {
    final (school, advance) = tickingSchool(DateTime(2026, 3, 17, 14, 52));
    final t = school.transport;
    Trip now() => t.trip('north', TripRun.afternoon);
    t.start('north', TripRun.afternoon);
    expect(titles(school, Cast.anita).first, 'The bus home is boarding');
    t
      ..toggleBoarded(now(), Cast.maya)
      ..toggleBoarded(now(), Cast.leo);
    expect(titles(school, Cast.anita).first, 'Leo is on the bus');
    expect(t.stopsFor(now()).first.id, 'school');

    final home = school.directory.student(Cast.maya).stopId!;
    expect(t.minutesTo(now(), home), greaterThan(10));
    while (t.currentStop(now()).id != home) {
      t.depart(now());
      expect(now().moving, isTrue);
      advance(const Duration(seconds: TransportStore.legSeconds ~/ 2));
      expect(t.legProgress(now()), closeTo(.5, .01));
      advance(const Duration(seconds: TransportStore.legSeconds));
      t.arrive(now());
    }
    expect(titles(school, Cast.anita), contains('Bus is one stop away'));
    expect(t.minutesTo(now(), home), 0);
    t.toggleDropped(now(), Cast.maya);
    expect(titles(school, Cast.anita).first, 'Maya got off the bus');
    while (!t.isLastStop(now())) {
      t
        ..depart(now())
        ..arrive(now());
    }
    t.finish(now());
    expect(now().state, TripState.finished);
    expect(t.minutesTo(now(), home), isNull);
  });

  test('a gate pass only works once', () {
    final pass = s.frontDesk.createPass(
      studentId: Cast.leo,
      createdBy: Cast.anita,
      pickupBy: 'Rosa Fernandes',
      relation: 'Grandmother',
      pickupAt: s.clock.now.add(const Duration(hours: 2)),
      reason: 'Dentist',
    );
    expect(titles(s, Cast.mbeki).first, contains('pickup'));
    expect(s.frontDesk.verify(pass.code)!.id, pass.id);
    s.frontDesk.release(pass.id);
    expect(s.frontDesk.verify(pass.code), isNull);
    expect(s.frontDesk.pass(pass.id)!.state, PassState.used);
    expect(s.inbox.forPerson(Cast.anita).first.body, contains('Rosa'));
  });

  test('publishing exams reaches students and parents', () {
    expect(s.exams.published.map((e) => e.id), isNot(contains('ex-unit2')));
    s.exams.publish('ex-unit2');
    expect(s.exams.published.map((e) => e.id), contains('ex-unit2'));
    expect(s.inbox.forPerson(Cast.maya).first.kind, AlertKind.grade);
    expect(s.inbox.forPerson(Cast.anita).first.kind, AlertKind.grade);
    final report = s.exams.report(Cast.maya, 'ex-mid');
    expect(report, hasLength(DirectoryStore.examSubjects.length));
    for (final line in report) {
      expect(line.rank, inInclusiveRange(1, line.outOf));
    }
  });

  test('questions, notices, chat and polls reach the right people', () {
    s.learning.ask(
      studentId: Cast.maya,
      teacherId: Cast.okafor,
      subjectId: 'science',
      question: 'Do fish sleep?',
    );
    final q = s.learning.doubts(teacherId: Cast.okafor).first;
    expect(q.question, 'Do fish sleep?');
    s.learning.answer(q.id, 'Yes, with their eyes open.');
    expect(s.inbox.forPerson(Cast.maya).first.link, 'questions:${q.id}');

    final notice = s.community.post(
      title: 'Bring gloves',
      body: 'It is cold.',
      authorId: Cast.okafor,
      audience: const Audience(classIds: {'8B'}, roles: {Role.student}),
    );
    expect(
      s.community.noticesFor(Cast.maya).map((n) => n.id),
      contains(notice.id),
    );
    expect(
      s.community.noticesFor(Cast.leo).map((n) => n.id),
      isNot(contains(notice.id)),
    );
    expect(
      s.community.noticesFor(Cast.bell).map((n) => n.id),
      isNot(contains(notice.id)),
    );

    final thread = s.chat.openWith(Cast.anita, Cast.cho);
    s.chat.send(thread.id, Cast.anita, 'Thank you for the assembly');
    expect(s.chat.thread(thread.id)!.unreadFor(Cast.cho), 1);
    s.chat.markRead(thread.id, Cast.cho);
    expect(s.chat.thread(thread.id)!.unreadFor(Cast.cho), 0);

    final poll = s.community.pollsFor(Cast.maya).firstWhere(s.community.isOpen);
    s.community.vote(poll.id, Cast.maya, 1);
    s.community.vote(poll.id, Cast.maya, 2);
    final after = s.community
        .pollsFor(Cast.maya)
        .firstWhere((p) => p.id == poll.id);
    expect(after.votes[Cast.maya], 2);
  });

  test('meetings, consent, clubs, merits and lunch', () {
    final slot = s.family
        .slots(teacherId: Cast.okafor)
        .firstWhere((x) => !x.isBooked);
    expect(
      s.family.book(
        slot.id,
        guardianId: Cast.anita,
        studentId: Cast.maya,
        topic: 'Science fair',
      ),
      isTrue,
    );
    expect(
      s.family.book(
        slot.id,
        guardianId: s.directory.guardians.last.id,
        studentId: Cast.leo,
      ),
      isFalse,
    );
    expect(titles(s, Cast.okafor).first.toLowerCase(), contains('meeting'));

    final form = s.family.unsigned(Cast.maya).first;
    s.family.sign(
      form.id,
      studentId: Cast.maya,
      signedBy: Cast.anita,
      agreed: true,
      signature: const [
        [.1, .1, .2, .2],
      ],
    );
    expect(
      s.family.unsigned(Cast.maya).map((f) => f.id),
      isNot(contains(form.id)),
    );

    final full = s.community.clubs.firstWhere((c) => c.isFull);
    expect(s.community.toggleClub(full.id, Cast.maya, by: Cast.maya), isFalse);
    final open = s.community.clubs.firstWhere(
      (c) => !c.isFull && !c.memberIds.contains(Cast.maya),
    );
    expect(s.community.toggleClub(open.id, Cast.maya, by: Cast.maya), isTrue);

    final house = s.directory.student(Cast.maya).house;
    final points = s.recognition.pointsOf(Cast.maya);
    final racing = s.recognition.housePoints(house);
    s.recognition.award(
      studentId: Cast.maya,
      givenBy: Cast.okafor,
      points: 5,
      reason: 'Kindness',
    );
    expect(s.recognition.pointsOf(Cast.maya), points + 5);
    expect(s.recognition.housePoints(house), racing + 5);

    final balance = s.canteen.balance(Cast.maya);
    final dish = s.canteen.menuOn(s.clock.today).first;
    expect(s.canteen.order(Cast.maya, s.clock.today, [dish.id]), isNull);
    expect(s.canteen.balance(Cast.maya), balance - dish.price);
    s.canteen.cancelOrder(s.canteen.orderFor(Cast.maya, s.clock.today)!.id);
    expect(s.canteen.balance(Cast.maya), balance);
    // Tuesday is satay day, and Leo cannot have peanuts.
    expect(s.canteen.conflicts(s.canteen.dish('d-satay'), Cast.leo), [
      'Peanuts',
    ]);
    expect(
      s.canteen.order(Cast.leo, s.clock.today, ['d-satay']),
      'Satay noodles contains peanuts, which Leo is allergic to',
    );
    expect(s.canteen.orderFor(Cast.leo, s.clock.today), isNull);
    expect(s.canteen.order(Cast.maya, s.clock.today, const []), isNotNull);
  });

  test('an applicant becomes a student with a parent account', () {
    final before = s.directory.studentsIn('8A').length;
    final student = s.admissions.enrol('app-7', '8A')!;
    expect(s.directory.studentsIn('8A'), hasLength(before + 1));
    expect(student.roll, before + 1);
    final parent = s.directory.guardiansOf(student.id).single;
    final account = s.session.check(parent.email, SessionStore.demoPassword);
    s.session.signInAs(account.person!.id);
    expect(s.session.focusStudent.id, student.id);
    // Nobody can have been late or away before they came.
    expect(s.attendance.summary(student.id).days, 0);
    final monday = s.attendance.register('8A', DateTime(2026, 3, 16))!;
    expect(monday.marks, isNot(contains(student.id)));
    expect(monday.marks, hasLength(before));
  });
}
