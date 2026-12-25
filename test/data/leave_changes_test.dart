import 'package:flutter_test/flutter_test.dart';
import 'package:school_app/data/data.dart';

import '../support/school.dart';

void main() {
  final wednesday = DateTime(2026, 3, 18);
  final thursday = DateTime(2026, 3, 19);
  final friday = DateTime(2026, 3, 20);

  late School s;
  late void Function(Duration) pass;
  setUp(() => (s, pass) = tickingSchool());

  /// Asks for time off, and answers when [approve] says how.
  String ask(
    String person,
    String by,
    DateTime from,
    DateTime to, {
    bool? approve,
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
    if (approve != null) s.leave.decide(id, approve: approve);
    return id;
  }

  /// The news someone has about a request, newest first.
  List<String> news(String person, String request) => [
    for (final a in s.inbox.forPerson(person))
      if (a.link == 'leave:$request' || (a.about ?? '').startsWith(request))
        a.title,
  ];

  /// Who stands in for Mr Okafor on a day, by lesson.
  Map<int, String?> standIns(DateTime day) => {
    for (final c in s.timetable.covers)
      if (c.absentTeacherId == Cast.okafor && sameDay(c.date, day))
        c.slot: c.coverTeacherId,
  };

  AttendanceMark? maya(DateTime day) => s.attendance.markFor(Cast.maya, day);

  /// Takes today's register for 8B, or corrects it, with [mark] for Maya.
  void mark(AttendanceMark mark) {
    final marks = {
      for (final x in s.directory.studentsIn('8B'))
        x.id: x.id == Cast.maya ? mark : AttendanceMark.present,
    };
    final register = s.attendance.register('8B', tuesday) == null
        ? s.attendance.take
        : s.attendance.correct;
    register(classId: '8B', date: tuesday, marks: marks, by: Cast.okafor);
  }

  void fillEveryLesson() {
    for (final c in [...s.timetable.covers]) {
      if (c.absentTeacherId != Cast.okafor) continue;
      s.timetable.assignCover(
        c.id,
        s.timetable.freeTeachers(c.date, c.slot).first.id,
      );
    }
  }

  group('a teacher who is back early', () {
    late String id;

    // Off from Tuesday to Friday, with a stand-in for every lesson. It is
    // Wednesday now, after school.
    setUp(() {
      id = ask(Cast.okafor, Cast.okafor, dayOf(tuesday), friday, approve: true);
      fillEveryLesson();
      pass(const Duration(days: 1, hours: 6));
    });

    test('has the lessons from then on again', () {
      final over = standIns(wednesday);
      expect(over.values, everyElement(isNotNull));
      expect(standIns(thursday), isNotEmpty);
      expect(s.leave.returnDays(s.leave.request(id)!), [thursday, friday]);

      s.leave.comeBack(id, thursday, by: Cast.okafor);
      expect(standIns(thursday), isEmpty);
      expect(standIns(friday), isEmpty);
      expect(standIns(wednesday), over, reason: 'that day is over');
      expect(
        s.timetable.teacherDay(Cast.okafor, thursday).length,
        s.timetable.weekly(teacherId: Cast.okafor, weekday: 4).length,
      );
      expect(s.leave.staffAway(wednesday), [s.directory.person(Cast.okafor)]);
      expect(s.leave.staffAway(thursday), isEmpty);
      expect(s.leave.request(id)!.schoolDays, 2);
    });

    test('tells the principal and every stand-in', () {
      final standing = {
        ...standIns(thursday).values,
        ...standIns(friday).values,
      };
      for (final t in standing) {
        s.inbox.markAllRead(t!);
      }
      s.leave.comeBack(id, thursday, by: Cast.okafor);
      expect(news(Cast.cho, id), [
        'Mr Okafor is back early',
        'Leave request for Mr Okafor',
      ]);
      expect(news(Cast.okafor, id), ['Leave approved']);
      for (final t in standing) {
        expect(s.inbox.unread(t!), 1, reason: t);
      }
    });

    test('hears it from the principal', () {
      s.leave.comeBack(id, friday, by: Cast.cho);
      expect(news(Cast.okafor, id).first, 'You are back on Friday 20 March');
      expect(news(Cast.cho, id), ['Leave request for Mr Okafor']);
      expect(standIns(thursday), isNotEmpty);
      expect(standIns(friday), isEmpty);
    });

    test('can come back earlier still, but not later', () {
      s.leave.comeBack(id, friday, by: Cast.okafor);
      s.leave.comeBack(id, thursday, by: Cast.okafor);
      expect(s.leave.request(id)!.backOn, thursday);
      s.leave.comeBack(id, friday, by: Cast.okafor);
      expect(s.leave.request(id)!.backOn, thursday);
      expect(
        news(Cast.cho, id).where((t) => t == 'Mr Okafor is back early'),
        hasLength(1),
        reason: 'only the last of it holds',
      );
    });

    test('is still back after a restart', () {
      s.leave.comeBack(id, thursday, by: Cast.okafor);
      final saved = s.leave.toJson();
      s.leave.restore(saved);
      expect(s.leave.request(id)!.backOn, thursday);
      expect(s.leave.staffAway(thursday), isEmpty);
    });

    test('can be off again afterwards', () {
      s.leave.comeBack(id, thursday, by: Cast.okafor);
      ask(Cast.okafor, Cast.okafor, friday, friday, approve: true);
      expect(s.leave.staffAway(thursday), isEmpty);
      expect(s.leave.staffAway(friday), [s.directory.person(Cast.okafor)]);
      expect(standIns(friday), isNotEmpty);
    });
  });

  test('a teacher who is back at noon keeps the stand-ins of the morning', () {
    final id = ask(
      Cast.okafor,
      Cast.okafor,
      dayOf(tuesday),
      dayOf(tuesday),
      approve: true,
    );
    pass(const Duration(hours: 2));
    fillEveryLesson();
    final before = s.timetable.teacherDay(Cast.okafor, tuesday).length;
    s.leave.comeBack(id, dayOf(tuesday), by: Cast.okafor);
    expect(s.leave.leaveOn(Cast.okafor, tuesday), isNull);
    expect(s.leave.request(id)!.schoolDays, 0);
    expect(
      s.timetable.teacherDay(Cast.okafor, tuesday).length,
      greaterThan(before),
    );
  });

  group('a child who is back early', () {
    late String id;

    // Maya is off from Tuesday to Friday. The register had her absent on
    // Tuesday, before anyone knew why.
    setUp(() {
      mark(AttendanceMark.absent);
      id = ask(Cast.maya, Cast.anita, dayOf(tuesday), friday, approve: true);
      expect(maya(tuesday), AttendanceMark.excused);
    });

    test('is expected in school from then on', () {
      expect(s.leave.returnDays(s.leave.request(id)!), [
        wednesday,
        thursday,
        friday,
      ], reason: 'today is marked already');
      s.leave.comeBack(id, thursday, by: Cast.anita);
      expect(s.attendance.isExcused(Cast.maya, tuesday), isTrue);
      expect(s.attendance.isExcused(Cast.maya, wednesday), isTrue);
      expect(s.attendance.isExcused(Cast.maya, thursday), isFalse);
      expect(s.attendance.isExcused(Cast.maya, friday), isFalse);
      expect(maya(tuesday), AttendanceMark.excused);
      expect(
        news(Cast.okafor, id).first,
        '${s.directory.nameOf(Cast.maya)} is back early',
      );
      expect(news(Cast.anita, id), ['Leave approved for Maya']);
    });

    test('is expected back when the class teacher says so', () {
      s.leave.comeBack(id, wednesday, by: Cast.okafor);
      expect(s.attendance.isExcused(Cast.maya, wednesday), isFalse);
      expect(news(Cast.anita, id).first, 'Maya is back on Wednesday 18 March');
    });
  });

  test('a librarian who teaches needs cover as well', () {
    final hers = s.timetable.weekly(teacherId: Cast.duarte, weekday: 3).length;
    expect(hers, greaterThan(0));
    List<Cover> open() => [
      for (final c in s.timetable.covers)
        if (c.absentTeacherId == Cast.duarte) c,
    ];
    final id = ask(
      Cast.duarte,
      Cast.duarte,
      wednesday,
      wednesday,
      approve: true,
    );
    expect(open(), hasLength(hers));
    s.leave.reopen(id);
    expect(open(), isEmpty);
  });

  test('answers name the child, for a parent who asks for two', () {
    for (final child in [Cast.maya, Cast.leo]) {
      final id = ask(child, Cast.anita, friday, friday, approve: false);
      final name = s.directory.person(child).firstName;
      expect(news(Cast.anita, id), ['Leave not approved for $name']);
    }
  });

  group('an answer given by mistake', () {
    test('leaves the register as it was once it is undone', () {
      mark(AttendanceMark.late);
      final id = ask(
        Cast.maya,
        Cast.anita,
        dayOf(tuesday),
        wednesday,
        approve: true,
      );
      expect(maya(tuesday), AttendanceMark.excused);
      s.leave.reopen(id);
      expect(maya(tuesday), AttendanceMark.late);
      expect(s.attendance.isExcused(Cast.maya, wednesday), isFalse);
      expect(s.leave.pendingFor(Cast.okafor).map((r) => r.id), contains(id));
      expect(news(Cast.anita, id), isEmpty, reason: 'nobody had read it');
    });

    test('opens no cover once it is undone', () {
      final covers = s.timetable.covers.length;
      final id = ask(
        Cast.okafor,
        Cast.okafor,
        wednesday,
        friday,
        approve: true,
      );
      expect(s.timetable.covers.length, greaterThan(covers));
      s.leave.reopen(id);
      expect(s.timetable.covers, hasLength(covers));
      expect(s.leave.staffAway(wednesday).map((t) => t.id), isEmpty);
    });

    test('is explained to whoever has read it', () {
      final id = ask(Cast.maya, Cast.anita, friday, friday, approve: false);
      s.inbox.markAllRead(Cast.anita);
      s.leave.reopen(id);
      expect(news(Cast.anita, id), ['Your request for Maya is waiting again']);
      s.leave.decide(id, approve: true);
      expect(news(Cast.anita, id), ['Leave approved for Maya']);
    });

    test('can be undone twice without harm', () {
      final id = ask(Cast.maya, Cast.anita, friday, friday, approve: true);
      s.leave
        ..reopen(id)
        ..reopen(id);
      expect(s.leave.request(id)!.status, LeaveStatus.pending);
      expect(s.leave.request(id)!.decidedAt, isNull);
    });
  });

  group('an answer that changes later', () {
    test('no becomes yes, and the family hears it once', () {
      final id = ask(Cast.maya, Cast.anita, friday, friday, approve: false);
      s.inbox.markAllRead(Cast.anita);
      s.leave.decide(id, approve: true);
      expect(news(Cast.anita, id), ['Leave approved for Maya after all']);
      expect(s.attendance.isExcused(Cast.maya, friday), isTrue);
    });

    test('yes becomes no while the days are still to come', () {
      final id = ask(
        Cast.okafor,
        Cast.okafor,
        wednesday,
        friday,
        approve: true,
      );
      expect(standIns(friday), isNotEmpty);
      s.leave.decide(id, approve: false, reply: 'Nobody is free to cover');
      expect(standIns(friday), isEmpty);
      expect(news(Cast.okafor, id), ['Leave not approved']);
      expect(s.leave.request(id)!.reply, 'Nobody is free to cover');
    });

    test('yes stays yes once the days have started', () {
      final id = ask(
        Cast.okafor,
        Cast.okafor,
        wednesday,
        friday,
        approve: true,
      );
      pass(const Duration(days: 1));
      s.leave.decide(id, approve: false);
      expect(s.leave.request(id)!.status, LeaveStatus.approved);
    });

    test('no stays no for days nobody could ask for any more', () {
      final id = ask(
        Cast.maya,
        Cast.anita,
        dayOf(tuesday),
        dayOf(tuesday),
        approve: false,
      );
      pass(const Duration(days: 14));
      expect(s.leave.canDecide(s.leave.request(id)!, approve: true), isTrue);
      pass(const Duration(days: 1));
      s.leave.decide(id, approve: true);
      expect(s.leave.request(id)!.status, LeaveStatus.declined);
    });
  });

  group('approved time off that is still to come', () {
    test('can be cancelled, and the approver hears of it', () {
      final id = ask(Cast.okafor, Cast.okafor, thursday, friday, approve: true);
      fillEveryLesson();
      s.leave.cancel(id);
      expect(s.leave.request(id), isNull);
      expect(standIns(thursday), isEmpty);
      expect(
        s.inbox.forPerson(Cast.cho).first.title,
        'Mr Okafor will be in after all',
      );
    });

    test('for a child leaves the days another request covers', () {
      ask(Cast.maya, Cast.anita, friday, friday, approve: true);
      final id = ask(Cast.maya, Cast.anita, thursday, friday, approve: true);
      s.leave.cancel(id);
      expect(s.attendance.isExcused(Cast.maya, thursday), isFalse);
      expect(s.attendance.isExcused(Cast.maya, friday), isTrue);
    });

    test('is not cancelled once it has started', () {
      final id = ask(
        Cast.okafor,
        Cast.okafor,
        wednesday,
        friday,
        approve: true,
      );
      pass(const Duration(days: 1));
      s.leave.cancel(id);
      expect(s.leave.request(id), isNotNull);
    });
  });

  test('the principal is not written to about their own return', () {
    final id = ask(Cast.cho, Cast.cho, dayOf(tuesday), friday, approve: true);
    s.leave.comeBack(id, wednesday, by: Cast.cho);
    expect(news(Cast.cho, id), isEmpty);
    expect(s.leave.staffAway(wednesday), isEmpty);
  });

  test('permission saved by an older version is still there', () {
    final saved = s.attendance.toJson();
    s.attendance.restore({
      ...saved,
      'excused': {
        Cast.maya: [dayKey(wednesday)],
      },
    });
    expect(s.attendance.isExcused(Cast.maya, wednesday), isTrue);
    s.attendance.unexcuse(Cast.maya, wednesday);
    expect(s.attendance.isExcused(Cast.maya, wednesday), isFalse);
  });
}
