import 'package:flutter_test/flutter_test.dart';
import 'package:school_app/data/data.dart';

import '../support/school.dart';

/// Tomorrow in the demo, a Wednesday.
final wednesday = DateTime(2026, 3, 18);

void main() {
  late School s;
  setUp(() => s = demoSchool());

  void takeOff(String staffId, DateTime day) {
    s.leave.apply(
      personId: staffId,
      requestedBy: staffId,
      kind: LeaveKind.sick,
      from: day,
      to: day,
      reason: 'Flu.',
    );
    final request = s.leave.madeBy(staffId).first;
    s.leave.decide(request.id, approve: true);
  }

  Cover cover(String id) => s.timetable.covers.firstWhere((c) => c.id == id);
  List<String> titles(String id) => [
    for (final a in s.inbox.forPerson(id)) a.title,
  ];

  /// Mr Costa is away on Wednesday, and someone free has his first lesson.
  (Cover, Staff) coveredLesson() {
    takeOff(Cast.costa, wednesday);
    final first = s.timetable.covers.firstWhere(
      (c) => c.absentTeacherId == Cast.costa,
    );
    final standIn = s.timetable.freeTeachers(first.date, first.slot).first;
    s.timetable.assignCover(first.id, standIn.id);
    return (first, standIn);
  }

  test('a stand-in who goes on leave no longer has the lesson', () {
    final (first, standIn) = coveredLesson();
    s.inbox.markAllRead(standIn.id);
    takeOff(standIn.id, wednesday);
    expect(cover(first.id).isAssigned, isFalse);
    expect(
      titles(standIn.id),
      contains('You are no longer covering ${first.classId}'),
    );
    expect(
      titles(standIn.id),
      isNot(contains('You are covering ${first.classId}')),
    );
  });

  group('a lesson that a stand-in could not take after all', () {
    late Cover first;
    late Staff standIn;

    /// What the stand-in is told about cover, newest first.
    List<AppAlert> news() => [
      for (final a in s.inbox.forPerson(standIn.id))
        if (a.title.contains('covering')) a,
    ];
    String theirLeave() => s.leave.madeBy(standIn.id).first.id;

    setUp(() {
      (first, standIn) = coveredLesson();
      s.inbox.markAllRead(standIn.id);
      takeOff(standIn.id, wednesday);
    });

    test('is theirs again when their day off is undone', () {
      s.leave.reopen(theirLeave());
      expect(cover(first.id).coverTeacherId, standIn.id);
      // They never read that it was gone, so nothing is new to them.
      expect(news().single.title, 'You are covering ${first.classId}');
      expect(s.inbox.unread(standIn.id), 0);

      // Off after all: this time they have to hear of it.
      s.leave.decide(theirLeave(), approve: true);
      expect(cover(first.id).isAssigned, isFalse);
      expect(
        news().single.title,
        'You are no longer covering ${first.classId}',
      );
      expect(news().single.read, isFalse);
    });

    test('is news again for a stand-in who had read that it was gone', () {
      s.inbox.markAllRead(standIn.id);
      s.leave.decide(theirLeave(), approve: false);
      expect(cover(first.id).coverTeacherId, standIn.id);
      expect(news().single.title, 'You are covering ${first.classId}');
      expect(news().single.read, isFalse);
    });

    test('stays with whoever else has it by then', () {
      final other = s.timetable.freeTeachers(first.date, first.slot).first;
      s.timetable.assignCover(first.id, other.id);
      s.leave.reopen(theirLeave());
      expect(cover(first.id).coverTeacherId, other.id);
      expect(
        news().single.title,
        'You are no longer covering ${first.classId}',
      );
    });

    test('is theirs again although it was given away and back between', () {
      s.timetable.assignCover(
        first.id,
        s.timetable.freeTeachers(first.date, first.slot).first.id,
      );
      s.timetable.assignCover(first.id, null);
      s.leave.reopen(theirLeave());
      expect(cover(first.id).coverTeacherId, standIn.id);
    });

    group('and who has another one at that time by now', () {
      late Cover second;

      setUp(() {
        s.timetable.assignCover(
          first.id,
          s.timetable.freeTeachers(first.date, first.slot).first.id,
        );
        s.leave.reopen(theirLeave());
        // Someone else who teaches then is away as well.
        final lesson = s.timetable
            .weekly(weekday: first.date.weekday)
            .firstWhere(
              (l) =>
                  l.slot == first.slot &&
                  l.classId != first.classId &&
                  !s.timetable.isAway(l.teacherId, first.date),
            );
        takeOff(lesson.teacherId, first.date);
        second = s.timetable.coverFor(first.date, lesson.classId, first.slot)!;
        s.timetable.assignCover(second.id, standIn.id);
        s.timetable.assignCover(first.id, null);
      });

      test('is not theirs again', () {
        s.timetable.realignCovers();
        expect(cover(second.id).coverTeacherId, standIn.id);
        expect(cover(first.id).isAssigned, isFalse);
      });

      test('is not theirs again with the other one either', () {
        takeOff(standIn.id, first.date);
        expect(cover(second.id).isAssigned, isFalse);
        s.leave.reopen(theirLeave());
        expect([
          for (final c in [first, second]) cover(c.id).coverTeacherId,
        ], unorderedEquals([standIn.id, null]));
      });
    });

    test('waits for them while the app is closed', () {
      s = reopened(s);
      s.leave.reopen(theirLeave());
      expect(cover(first.id).coverTeacherId, standIn.id);
    });

    test('is nobody\'s once the principal takes it from them', () {
      s.leave.reopen(theirLeave());
      s.timetable.assignCover(first.id, null);
      s.timetable.realignCovers();
      expect(cover(first.id).isAssigned, isFalse);
    });
  });

  test('nobody on leave is offered as a stand-in, lessons that day or not', () {
    takeOff(Cast.costa, wednesday);
    // Someone with nothing to teach that day has no lessons to cover.
    final idle = s.directory.hire(
      name: 'Nadia Karim',
      role: Role.teacher,
      title: 'Supply teacher',
      phone: '555 0100',
    );
    Iterable<String> free() =>
        s.timetable.freeTeachers(wednesday, 1).map((t) => t.id);
    expect(free(), contains(idle.id));
    takeOff(idle.id, wednesday);
    expect(free(), isNot(contains(idle.id)));
  });

  test('moving a lesson onto a cover gives the cover back', () {
    final taken = s.timetable.covers.firstWhere(
      (c) => c.isAssigned && c.slot > 4,
    );
    final standIn = taken.coverTeacherId!;
    // One of the stand-in's own lessons goes to that time.
    for (var day = 1; day <= 5; day++) {
      for (final own in s.timetable.weekly(teacherId: standIn, weekday: day)) {
        if (own.classId == taken.classId) continue;
        final there = s.timetable.lesson(own.classId, 2, taken.slot)!;
        if (cover(taken.id).coverTeacherId != standIn) break;
        s.timetable.swap(own, there);
      }
    }
    expect(
      s.timetable.weekly(teacherId: standIn, weekday: 2).map((l) => l.slot),
      contains(taken.slot),
    );
    expect(cover(taken.id).isAssigned, isFalse);
    for (final t in s.directory.teachers) {
      final slots = [
        for (final l in s.timetable.teacherDay(t.id, s.clock.today))
          l.lesson.slot,
      ];
      expect(slots.toSet(), hasLength(slots.length), reason: t.name);
    }
    expect(
      titles(standIn),
      contains('You are no longer covering ${taken.classId}'),
    );
  });

  test('giving a lesson to someone on leave asks for cover', () {
    final idle = s.directory.hire(
      name: 'Nadia Karim',
      role: Role.teacher,
      title: 'Supply teacher',
      phone: '555 0100',
    );
    takeOff(idle.id, wednesday);
    final lesson = s.timetable.lesson('8B', 3, 2)!;
    s.timetable.setLesson(lesson.copyWith(teacherId: idle.id));
    expect(s.timetable.coverFor(wednesday, '8B', 2)?.isAssigned, isFalse);
  });

  test('a stand-in who is swapped for someone else is told', () {
    final (first, standIn) = coveredLesson();
    s.inbox.markAllRead(standIn.id);
    final other = s.timetable.freeTeachers(first.date, first.slot).first;
    s.timetable.assignCover(first.id, other.id);
    expect(
      titles(standIn.id).first,
      'You are no longer covering ${first.classId}',
    );
    expect(titles(other.id).first, 'You are covering ${first.classId}');
    // Back again: each is left with the one message that is true.
    s.timetable.assignCover(first.id, standIn.id);
    expect(titles(standIn.id).where((t) => t.contains('covering')), [
      'You are covering ${first.classId}',
    ]);
  });

  test('leave approved during the day leaves the lessons before it', () {
    final early = s.timetable.lesson('8B', 2, 1)!;
    takeOff(early.teacherId, s.clock.today);
    expect(s.timetable.coverFor(s.clock.today, '8B', 1), isNull);
    final theirs = s.timetable.covers.where(
      (c) => c.absentTeacherId == early.teacherId,
    );
    expect(theirs, isNotEmpty);
    for (final c in theirs) {
      expect(s.timetable.isAhead(c.date, c.slot), isTrue);
    }
  });

  test('teachers hear about their own lessons when the timetable changes', () {
    final a = s.timetable.lesson('7A', 1, 1)!;
    final b =
        [
          for (var day = 1; day <= 5; day++)
            ...s.timetable.weekly(classId: '7A', weekday: day),
        ].firstWhere(
          (l) =>
              l.teacherId != a.teacherId &&
              s.timetable.clash(a.teacherId, l.weekday, l.slot, except: '7A') ==
                  null &&
              s.timetable.clash(l.teacherId, a.weekday, a.slot, except: '7A') ==
                  null,
        );
    expect(s.timetable.swap(a, b), isNull);
    for (final l in [a, b]) {
      final news = s.inbox.forPerson(l.teacherId).first;
      expect(news.title, contains('7A'));
      expect(news.link, 'timetable');
    }

    final old = s.timetable.lesson('8B', 2, 1)!;
    final next = s.directory.teachers.firstWhere(
      (t) => s.timetable.clash(t.id, 2, 1) == null,
    );
    s.timetable.setLesson(old.copyWith(teacherId: next.id));
    expect(titles(old.teacherId).first, contains('8B'));
    expect(titles(next.id).first, contains('8B'));
  });

  test('news about a timetable names the class and leads to it', () {
    final old = s.timetable.lesson('8B', 2, 1)!;
    s.timetable.setLesson(old.copyWith(room: 'Library'));
    final news = s.inbox.forPerson(Cast.anita).first;
    expect(news.title, 'Timetable changed for 8B');
    expect(news.link, 'timetable:8B');
    expect(news.body, contains('Tuesday'));
  });

  test(
    'the lessons of a teacher who left need someone until they are given away',
    () {
      final theirs = [
        for (var day = 1; day <= 5; day++)
          ...s.timetable.weekly(teacherId: Cast.costa, weekday: day),
      ];
      s.directory.setActive(Cast.costa, active: false);
      s.timetable.realignCovers();
      final open = [
        for (final c in s.timetable.covers)
          if (c.absentTeacherId == Cast.costa) c,
      ];
      expect(open, isNotEmpty);
      expect(open.where((c) => c.isAssigned), isEmpty);

      // A stand-in can take one, and gives it back when the lesson finds a new
      // teacher for good.
      final one = open.last;
      final standIn = s.timetable.freeTeachers(one.date, one.slot).first;
      s.timetable.assignCover(one.id, standIn.id);
      expect(
        s.timetable.coverFor(one.date, one.classId, one.slot)?.coverTeacherId,
        standIn.id,
      );
      for (final l in theirs) {
        final next = s.directory.teachers.firstWhere(
          (t) => s.timetable.clash(t.id, l.weekday, l.slot) == null,
        );
        s.timetable.setLesson(l.copyWith(teacherId: next.id));
      }
      expect(
        s.timetable.covers.where((c) => c.absentTeacherId == Cast.costa),
        isEmpty,
      );
    },
  );

  test('a teacher who comes back has their lessons back', () {
    final before = s.timetable.teacherDay(Cast.costa, wednesday).length;
    s.directory.setActive(Cast.costa, active: false);
    s.timetable.realignCovers();
    expect(s.timetable.teacherDay(Cast.costa, wednesday), isEmpty);
    final one = s.timetable.covers.firstWhere(
      (c) => c.absentTeacherId == Cast.costa && sameDay(c.date, wednesday),
    );
    s.timetable.assignCover(
      one.id,
      s.timetable.freeTeachers(one.date, one.slot).first.id,
    );
    s.directory.setActive(Cast.costa, active: true);
    s.timetable.realignCovers();
    expect(s.timetable.teacherDay(Cast.costa, wednesday), hasLength(before));
  });

  test('two classes cannot be sent to one room', () {
    for (final c in s.directory.classes) {
      final week = [
        for (var day = 1; day <= 5; day++)
          ...s.timetable.weekly(classId: c.id, weekday: day),
      ];
      for (final a in week.take(6)) {
        for (final b in week) {
          if (a.key == b.key) continue;
          final now = s.timetable.lesson(c.id, a.weekday, a.slot)!;
          final there = s.timetable.lesson(c.id, b.weekday, b.slot)!;
          s.timetable.swap(now, there);
        }
      }
    }
    for (var day = 1; day <= 5; day++) {
      for (var slot = 1; slot <= TimetableStore.slots; slot++) {
        final rooms = [
          for (final l in s.timetable.weekly(weekday: day))
            if (l.slot == slot) l.room,
        ];
        expect(rooms.toSet(), hasLength(rooms.length), reason: '$day, $slot');
      }
    }
  });

  test('a swap that is undone leaves no trace', () {
    final taken = s.timetable.covers.firstWhere(
      (c) => c.isAssigned && c.slot > 4,
    );
    final standIn = taken.coverTeacherId!;
    final news = {
      for (final p in s.directory.people)
        p.id: [for (final a in s.inbox.forPerson(p.id)) a.id],
    };
    // A swap that takes the stand-in away from the lesson they cover.
    final own =
        [
          for (var day = 1; day <= 5; day++)
            if (day != 2)
              ...s.timetable.weekly(teacherId: standIn, weekday: day),
        ].firstWhere(
          (l) =>
              l.classId != taken.classId &&
              s.timetable.swapClash(
                    l,
                    s.timetable.lesson(l.classId, 2, taken.slot)!,
                  ) ==
                  null,
        );
    s.timetable.swap(own, s.timetable.lesson(own.classId, 2, taken.slot)!);
    expect(cover(taken.id).isAssigned, isFalse);
    expect(s.timetable.canUndoSwap, isTrue);

    s.timetable.undoSwap();
    expect(cover(taken.id).coverTeacherId, standIn);
    expect(s.timetable.lesson(own.classId, own.weekday, own.slot), same(own));
    expect(s.timetable.canUndoSwap, isFalse);
    for (final MapEntry(key: id, value: before) in news.entries) {
      final now = [for (final a in s.inbox.forPerson(id)) a.title];
      expect(now, hasLength(before.length + (id == standIn ? 1 : 0)));
    }
    expect(titles(standIn).first, 'You are covering ${taken.classId}');
  });

  test('a swap that gives a stand-in time again can be undone too', () {
    final taken = s.timetable.covers.firstWhere(
      (c) => c.isAssigned && c.slot > 4,
    );
    final standIn = taken.coverTeacherId!;
    // One of their own lessons moves to the time of the cover, then away again.
    final own =
        [
          for (var day = 1; day <= 5; day++)
            if (day != 2)
              ...s.timetable.weekly(teacherId: standIn, weekday: day),
        ].firstWhere(
          (l) =>
              l.classId != taken.classId &&
              s.timetable.swapClash(
                    l,
                    s.timetable.lesson(l.classId, 2, taken.slot)!,
                  ) ==
                  null,
        );
    void swap() => s.timetable.swap(
      s.timetable.lesson(own.classId, own.weekday, own.slot)!,
      s.timetable.lesson(own.classId, 2, taken.slot)!,
    );
    swap();
    expect(cover(taken.id).isAssigned, isFalse);
    swap();
    expect(cover(taken.id).coverTeacherId, standIn);
    expect(titles(standIn), contains('You are covering ${taken.classId}'));

    s.timetable.undoSwap();
    expect(cover(taken.id).isAssigned, isFalse);
    expect(titles(standIn).where((t) => t.contains('covering')), [
      'You are no longer covering ${taken.classId}',
    ]);
  });

  test('a swap cannot be undone once something else has changed', () {
    final a = s.timetable.lesson('8B', 2, 1)!;
    final b = s.timetable.lesson('8B', 2, 2)!;
    expect(s.timetable.swap(a, b), isNull);
    s.timetable.setLesson(
      s.timetable.lesson('8B', 5, 1)!.copyWith(room: 'Library'),
    );
    expect(s.timetable.canUndoSwap, isFalse);
    s.timetable.undoSwap();
    expect(s.timetable.lesson('8B', 5, 1)!.room, 'Library');
  });
}
