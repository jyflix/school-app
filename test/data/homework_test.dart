import 'package:flutter_test/flutter_test.dart';
import 'package:school_app/data/data.dart';

import '../support/harness.dart';

void main() {
  late School s;
  late void Function(Duration) wait;
  late HomeworkStore homework;
  setUp(() {
    (s, wait) = tickingSchool(DateTime(2026, 3, 17, 10, 24));
    homework = s.homework;
  });

  Homework set({int days = 2, String classId = '8B'}) => homework.assign(
    classId: classId,
    subjectId: 'science',
    teacherId: Cast.okafor,
    title: 'Label the leaf',
    brief: 'Name every part.',
    dueOn: s.clock.now.add(Duration(days: days)),
  );
  void handIn(Homework h, [String student = Cast.maya]) =>
      homework.submit(h.id, student, text: 'Stem, vein, blade.');
  List<String> news(String person) => [
    for (final a in s.inbox.forPerson(person)) a.title,
  ];
  // Someone in Maya's class with a family of their own.
  Student classmate() =>
      s.directory.studentsIn('8B').firstWhere((p) => p.id != Cast.maya);

  test('marked work cannot be handed in again', () {
    final h = set();
    handIn(h);
    homework.returnWork(h.id, Cast.maya, score: 18, comment: 'Neat.');
    homework.submit(h.id, Cast.maya, text: 'Something else');
    final work = homework.submission(h.id, Cast.maya)!;
    expect(work.state, SubmissionState.returned);
    expect(work.score, 18);
    expect(work.text, 'Stem, vein, blade.');
  });

  test('work already handed in is not handed in twice', () {
    final h = set();
    handIn(h);
    final before = news(Cast.okafor).length;
    wait(const Duration(minutes: 5));
    homework.submit(h.id, Cast.maya, text: 'Again');
    expect(homework.submission(h.id, Cast.maya)!.text, 'Stem, vein, blade.');
    expect(news(Cast.okafor), hasLength(before));
  });

  test('a page nobody has handed in cannot be marked', () {
    final h = set();
    homework
      ..saveDraft(h.id, Cast.maya, text: 'Not yet')
      ..returnWork(h.id, Cast.maya, score: 3);
    expect(homework.submission(h.id, Cast.maya)!.state, SubmissionState.draft);
  });

  group('changing class', () {
    test('keeps the work that was handed in', () {
      final done = set();
      final left = set();
      handIn(done);
      s.directory.moveToClass(Cast.maya, '8A');
      final hers = [for (final h in homework.forStudent(Cast.maya)) h.id];
      expect(hers, contains(done.id));
      expect(hers, isNot(contains(left.id)));
      // The teacher still sees whose page it is.
      final names = [for (final p in homework.studentsFor(done)) p.id];
      expect(names, contains(Cast.maya));
      expect(names.toSet(), hasLength(names.length));
    });

    test('brings no debts from the new class', () {
      final old = set(days: 0, classId: '8A');
      final open = set(classId: '8A');
      wait(const Duration(days: 1));
      s.directory.moveToClass(Cast.maya, '8A');
      final hers = [for (final h in homework.forStudent(Cast.maya)) h.id];
      expect(hers, isNot(contains(old.id)));
      expect(hers, contains(open.id));
      expect(
        homework.openFor(Cast.maya).where((h) => h.dueOn.isBefore(s.clock.now)),
        isEmpty,
      );
    });

    // Everything someone can be told about homework, and what they had read.
    List<(String, String, bool)> list(String person) => [
      for (final a in s.inbox.forPerson(person))
        if (a.link?.startsWith('homework:') ?? false) (a.id, a.title, a.read),
    ];
    void tellAll(Homework open, Homework done) {
      handIn(done);
      homework
        ..returnWork(done.id, Cast.maya, score: 18)
        ..markSeen(open.id, Cast.maya, Cast.anita);
      s.inbox.markAbout(Cast.maya, 'homework:${open.id}');
      homework
        ..change(
          open.id,
          title: open.title,
          brief: open.brief,
          dueOn: addDays(open.dueOn, 4),
          points: open.points,
          minutes: open.minutes,
        )
        ..nudge(open.id);
    }

    test('leaves only the news of work that is still theirs', () {
      final open = set();
      tellAll(open, set());
      expect(
        news(Cast.maya),
        containsAll([
          'Due today',
          'New Science homework',
          'New day for Science homework',
          'Still to hand in',
        ]),
      );
      expect(news(Cast.anita), contains("New day for Maya's Science homework"));

      s.directory.moveToClass(Cast.maya, '8A');
      for (final school in [s, reopened(s)]) {
        for (final person in [Cast.maya, Cast.anita]) {
          final left = school.inbox.forPerson(person);
          for (final a in left) {
            final link = a.link ?? '';
            if (!link.startsWith('homework:')) continue;
            final its = school.homework.find(link.split(RegExp('[:/]'))[1])!;
            expect(
              school.homework.isFor(its, school.directory.student(Cast.maya)),
              isTrue,
              reason: '$person: ${a.title}',
            );
          }
          expect(
            school.inbox.unread(person),
            left.where((a) => !a.read).length,
            reason: 'nothing is counted that cannot be found',
          );
        }
        final titles = [
          for (final a in school.inbox.forPerson(Cast.maya)) a.title,
        ];
        expect(titles, contains('Label the leaf is marked'));
        expect(titles, contains('You are in 8A now'));
      }
    });

    test('and back again brings the news back as it was', () {
      tellAll(set(), set());
      final before = s.directory.student(Cast.maya);
      final hers = list(Cast.maya), theirs = list(Cast.anita);
      final unread = s.inbox.unread(Cast.maya);
      s.directory.moveToClass(Cast.maya, '8A');
      expect(list(Cast.maya), isNot(hers));
      // What she does with the rest of her list leaves it alone.
      final last = s.inbox.forPerson(Cast.maya).last;
      s.inbox
        ..dismiss(last.id)
        ..undoDismiss(last);
      s.directory.undoMove(before);
      expect(list(Cast.maya), hers);
      expect(list(Cast.anita), theirs);
      expect(s.inbox.unread(Cast.maya), unread);
    });

    test('takes nothing from a brother in the old class', () {
      s.directory.moveToClass(Cast.leo, '8B');
      final h = set();
      for (final child in [Cast.maya, Cast.leo]) {
        homework.markSeen(h.id, child, Cast.anita);
      }
      homework.change(
        h.id,
        title: h.title,
        brief: h.brief,
        dueOn: addDays(h.dueOn, 4),
        points: h.points,
        minutes: h.minutes,
      );
      s.directory.moveToClass(Cast.maya, '8A');
      expect(news(Cast.anita), contains("New day for Leo's Science homework"));
      expect(
        news(Cast.anita),
        isNot(contains("New day for Maya's Science homework")),
      );
      expect(news(Cast.leo), contains('New Science homework'));
    });
  });

  test('a family with one child left hears of the homework of that one', () {
    final h = set();
    homework
      ..markSeen(h.id, Cast.maya, Cast.anita)
      ..change(
        h.id,
        title: h.title,
        brief: h.brief,
        dueOn: addDays(h.dueOn, 4),
        points: h.points,
        minutes: h.minutes,
      );
    expect(news(Cast.anita), contains("Maya's homework came back"));
    s.directory.setActive(Cast.maya, active: false);
    expect(news(Cast.anita), isNot(contains("Maya's homework came back")));
    expect(
      news(Cast.anita),
      isNot(contains("New day for Maya's Science homework")),
    );
  });

  test('a new student owes nothing that was due before they came', () {
    final past = set(days: 0);
    wait(const Duration(days: 1));
    final open = set();
    final newcomer = s.directory.enrol(
      name: 'Ada Lindqvist',
      classId: '8B',
      guardianName: 'Nils Lindqvist',
      guardianPhone: '555 0199',
    );
    final theirs = [for (final h in homework.forStudent(newcomer.id)) h.id];
    expect(theirs, contains(open.id));
    expect(theirs, isNot(contains(past.id)));
    expect([
      for (final p in homework.studentsFor(past)) p.id,
    ], isNot(contains(newcomer.id)));
    homework.nudge(past.id);
    expect(news(newcomer.id), isNot(contains('Still to hand in')));
  });

  test('work from someone who has left is not waiting to be marked', () {
    final h = set();
    handIn(h);
    expect(
      homework.toMark(Cast.okafor).map((w) => w.homeworkId),
      contains(h.id),
    );
    s.directory.setActive(Cast.maya, active: false);
    expect(
      homework.toMark(Cast.okafor).map((w) => w.homeworkId),
      isNot(contains(h.id)),
    );
    expect(homework.submissionsFor(h.id), isEmpty);
  });

  group('changing homework', () {
    void change(Homework h, {String? title, DateTime? due, int points = 20}) =>
        homework.change(
          h.id,
          title: title ?? h.title,
          brief: h.brief,
          dueOn: due ?? h.dueOn,
          points: points,
          minutes: h.minutes,
        );
    int told(String person, String title) =>
        news(person).where((t) => t == title).length;
    const forHer = 'New day for Science homework';
    const forAnita = "New day for Maya's Science homework";

    test('a new day is news once, for those who know the old one', () {
      final h = set();
      final mate = classmate();
      // Maya and her mother have opened it. A classmate has not even read that
      // it was set, and another has handed it in.
      s.inbox.markAbout(Cast.maya, 'homework:${h.id}');
      homework.markSeen(h.id, Cast.maya, Cast.anita);
      final done = s.directory
          .studentsIn('8B')
          .firstWhere((p) => p.id != Cast.maya && p.id != mate.id);
      s.inbox.markAbout(done.id, 'homework:${h.id}');
      handIn(h, done.id);

      change(h, due: DateTime(2026, 3, 23, 9, 5));
      expect(homework.byId(h.id).dueOn, DateTime(2026, 3, 23, 9, 5));
      final first = s.inbox.forPerson(Cast.maya).first;
      expect(first.title, forHer);
      expect(first.body, 'Label the leaf is now due Monday 23 March.');
      expect(first.link, 'homework:${h.id}');
      final hers = s.inbox.forPerson(Cast.anita).first;
      expect(hers.title, forAnita);
      expect(hers.link, 'homework:${h.id}/${Cast.maya}');
      expect(told(mate.id, forHer), 0, reason: 'has not read about it yet');
      expect(told(done.id, forHer), 0, reason: 'has handed it in');
      for (final id in mate.guardianIds) {
        expect(told(id, "New day for ${mate.firstName}'s Science homework"), 0);
      }

      // Another day takes the place of the one before, read or not.
      s.inbox.markRead(first.id);
      change(homework.byId(h.id), due: DateTime(2026, 3, 25, 9, 5));
      expect(told(Cast.maya, forHer), 1);
      expect(told(Cast.anita, forAnita), 1);
      expect(
        s.inbox.forPerson(Cast.maya).first.body,
        'Label the leaf is now due Wednesday 25 March.',
      );
    });

    test('a new day is only news to someone who has another in mind', () {
      // Every way in which four moves and looks at the page can follow each
      // other.
      const looks = 0;
      const steps = [looks, 19, 24, 25];
      final orders = [
        for (final a in steps)
          for (final b in steps)
            for (final c in steps)
              for (final d in steps) [a, b, c, d],
      ];
      for (final order in orders) {
        final h = set();
        final pages = {
          Cast.maya: 'homework:${h.id}',
          Cast.anita: 'homework:${h.id}/${Cast.maya}',
        };
        homework.markSeen(h.id, Cast.maya, Cast.anita);
        pages.forEach(s.inbox.markAbout);
        var due = 19;
        var inMind = due;
        for (final step in order) {
          if (step == looks) {
            pages.forEach(s.inbox.markAbout);
            inMind = due;
          } else {
            due = step;
            change(h, due: DateTime(2026, 3, due, 9, 5));
          }
          for (final person in pages.keys) {
            expect(
              [
                for (final a in s.inbox.forPerson(person))
                  if (a.about == '${h.id}/due' && !a.read) a.body,
              ],
              [if (due != inMind) endsWith(' $due March.')],
              reason: '$person, $order',
            );
          }
        }
      }
    });

    test('the day someone has in mind is remembered overnight', () {
      final h = set();
      s.inbox.markAbout(Cast.maya, 'homework:${h.id}');
      change(h, due: DateTime(2026, 3, 24, 9, 5));
      expect(told(Cast.maya, forHer), 1);
      wait(const Duration(days: 1));
      final next = reopened(s);
      next.homework.change(
        h.id,
        title: h.title,
        brief: h.brief,
        dueOn: h.dueOn,
        points: h.points,
        minutes: h.minutes,
      );
      expect([
        for (final a in next.inbox.forPerson(Cast.maya)) a.title,
      ], isNot(contains(forHer)));
    });

    test('a corrected title is right wherever it was mentioned', () {
      final h = set();
      final mate = classmate();
      s.inbox.markAbout(Cast.maya, 'homework:${h.id}');
      change(h, due: DateTime(2026, 3, 24, 9, 5));
      homework.nudge(h.id);
      handIn(h, mate.id);
      homework.returnWork(h.id, mate.id, score: 18);
      List<Json> all() => (s.inbox.toJson()['alerts']! as List).cast<Json>();
      List<Object> places() => [
        for (final a in all()) (a['id'], a['at'], a['read']),
      ];
      final before = places();
      expect('${all()}', contains('Label the leaf is now due'));
      expect('${all()}', contains('Label the leaf is marked'));
      wait(const Duration(minutes: 5));
      change(homework.byId(h.id), title: 'Label the leaves');
      expect('${all()}', isNot(contains('Label the leaf')));
      expect('${all()}', contains('Label the leaves is now due'));
      expect('${all()}', contains('Label the leaves is marked'));
      expect(places(), before, reason: 'it is no news');

      final maths = homework.byId('hw-8b-math');
      change(maths, title: 'Ratio puzzles', points: maths.points);
      final today = s.inbox
          .forPerson(Cast.maya)
          .singleWhere((a) => a.title == 'Due today');
      expect(today.body, 'Ratio puzzles, by 5:00 pm.');
    });

    test('a corrected word is no news', () {
      final h = set();
      final mate = classmate();
      s.inbox.markAbout(Cast.maya, 'homework:${h.id}');
      homework.markSeen(h.id, Cast.maya, Cast.anita);
      final before = {
        for (final id in [Cast.maya, Cast.anita, mate.id]) id: news(id).length,
      };
      wait(const Duration(minutes: 5));
      change(h, title: 'Label the leaves', points: 10);
      expect(homework.byId(h.id).title, 'Label the leaves');
      expect(homework.byId(h.id).points, 10);
      before.forEach((id, count) => expect(news(id), hasLength(count)));
      // What nobody has read yet says it right from the start.
      expect(s.inbox.forPerson(mate.id).first.body, 'Label the leaves');
    });

    test('leaves nobody who handed in worse off', () {
      final h = set(days: 6);
      handIn(h);
      change(h, title: 'Leaves', due: DateTime(2026, 3, 19, 9), points: 5);
      final after = homework.byId(h.id);
      expect(after.title, 'Leaves');
      expect(after.dueOn, h.dueOn);
      expect(after.points, 20);
      change(h, due: DateTime(2026, 3, 27, 9));
      expect(homework.byId(h.id).dueOn, DateTime(2026, 3, 27, 9));
    });
  });

  group('taking homework back', () {
    test('straight away is as if it had never been set', () {
      List<int> news() => [
        for (final p in s.directory.people) s.inbox.forPerson(p.id).length,
      ];
      final before = news();
      final h = set();
      expect(news(), isNot(before));
      homework.takeBack(h.id);
      expect(homework.find(h.id), isNull);
      expect(news(), before);
    });

    test('tells those who knew of it, once', () {
      final h = set();
      final mate = classmate();
      homework.nudge(h.id);
      s.inbox.markAbout(Cast.maya, 'homework:${h.id}');
      homework
        ..markSeen(h.id, Cast.maya, Cast.anita)
        ..saveDraft(h.id, Cast.maya, text: 'Stem')
        ..awaitPhoto(h.id, Cast.maya);
      final mates = news(mate.id).length;
      homework.takeBack(h.id);
      final hers = s.inbox.forPerson(Cast.maya).first;
      expect(hers.title, 'Science homework was taken back');
      expect(hers.body, 'Label the leaf no longer has to be done.');
      expect(hers.link, 'homework');
      expect(news(Cast.maya), isNot(contains('Still to hand in')));
      expect(news(Cast.anita).first, "Maya's Science homework was taken back");
      expect(news(mate.id), hasLength(mates - 2), reason: 'never read of it');
      // Nothing of it stays behind.
      expect(homework.submission(h.id, Cast.maya), isNull);
      expect(homework.awaitsPhoto(h.id, Cast.maya), isFalse);
      expect(homework.nudgedAt(h.id), isNull);
      expect(homework.hasSeen(h.id, Cast.maya, Cast.anita), isFalse);
      expect('${homework.toJson()}', isNot(contains(h.id)));
    });

    test('leaves nothing to change', () {
      final h = set();
      homework
        ..takeBack(h.id)
        ..change(
          h.id,
          title: 'Label the leaves',
          brief: h.brief,
          dueOn: addDays(h.dueOn, 4),
          points: h.points,
          minutes: h.minutes,
        );
      expect(homework.find(h.id), isNull);
      expect('${s.inbox.toJson()}', isNot(contains(h.id)));
    });

    test('is too late once someone has handed it in', () {
      final h = set();
      handIn(h);
      homework.takeBack(h.id);
      expect(homework.find(h.id), isNotNull);
      expect(homework.submission(h.id, Cast.maya), isNotNull);
    });
  });

  test('who has seen a page is remembered until its marks change', () {
    final h = set();
    handIn(h);
    homework
      ..returnWork(h.id, Cast.maya, score: 8)
      ..markSeen(h.id, Cast.maya, Cast.maya);
    final again = demoSchool().homework..restore(homework.toJson());
    expect(again.hasSeen(h.id, Cast.maya, Cast.maya), isTrue);
    expect(again.hasSeen(h.id, Cast.maya, Cast.anita), isFalse);
    again.returnWork(h.id, Cast.maya, score: 9);
    expect(again.hasSeen(h.id, Cast.maya, Cast.maya), isFalse);
  });

  group('when the teacher has left', () {
    /// Gives the lessons they had in one class to someone else.
    void pass(String classId, String to) {
      for (final l in s.timetable.lessonsLeftBehind) {
        if (l.classId == classId) {
          s.timetable.setLesson(l.copyWith(teacherId: to));
        }
      }
    }

    bool marks(String teacher, Homework h) =>
        homework.toMark(teacher).any((w) => w.homeworkId == h.id);

    test('their homework goes to whoever has the lessons now', () {
      final h = set();
      handIn(h);
      final other = set(classId: '7A');
      s.directory.setActive(Cast.okafor, active: false);
      pass('8B', Cast.reyes);
      expect(marks(Cast.reyes, h), isTrue);
      final hers = [for (final h in homework.forTeacher(Cast.reyes)) h.id];
      expect(hers, contains(h.id));
      expect(hers, isNot(contains(other.id)), reason: 'not her class');

      // From now on she hears about it too.
      final before = news(Cast.okafor).length;
      handIn(h, classmate().id);
      expect(news(Cast.reyes).first, '${classmate().name} handed in work');
      expect(news(Cast.okafor), hasLength(before));
    });

    test('it waits for whoever gets the lessons', () {
      final h = set();
      s.directory.setActive(Cast.okafor, active: false);
      final before = {
        for (final p in s.directory.people) p.id: news(p.id).length,
      };
      handIn(h);
      expect(homework.statusFor(h, Cast.maya), HomeworkStatus.submitted);
      for (final p in s.directory.people) {
        expect(news(p.id), hasLength(before[p.id]!), reason: p.name);
      }
      pass('8B', Cast.reyes);
      expect(marks(Cast.reyes, h), isTrue);
    });

    test('marks keep the name of whoever gave them', () {
      final h = set();
      handIn(h);
      handIn(h, classmate().id);
      homework.returnWork(h.id, Cast.maya, score: 8);
      s.directory.setActive(Cast.okafor, active: false);
      pass('8B', Cast.reyes);
      homework.returnWork(h.id, classmate().id, score: 9);
      String marker(String student) =>
          homework.markerOf(homework.submission(h.id, student)!);
      expect(marker(Cast.maya), Cast.okafor);
      expect(marker(classmate().id), Cast.reyes);
    });

    test('it is theirs again when they come back', () {
      final h = set();
      handIn(h);
      s.directory.setActive(Cast.okafor, active: false);
      pass('8B', Cast.reyes);
      s.directory.setActive(Cast.okafor, active: true);
      expect(marks(Cast.okafor, h), isTrue);
      expect(marks(Cast.reyes, h), isFalse);
    });
  });

  group('a reminder', () {
    int reminders(String id) =>
        news(id).where((t) => t == 'Still to hand in').length;

    test('takes the place of the one before', () {
      final h = set();
      final before = reminders(Cast.maya);
      homework.nudge(h.id);
      wait(const Duration(hours: 2));
      homework.nudge(h.id);
      expect(reminders(Cast.maya), before + 1);
    });

    test('goes once the work is in, and the teacher still knows when', () {
      final h = set();
      final before = reminders(Cast.maya);
      homework.nudge(h.id);
      final at = s.clock.now;
      handIn(h);
      expect(reminders(Cast.maya), before);
      expect(homework.nudgedAt(h.id), at);
    });

    test('is remembered when the app is closed', () {
      final h = set();
      homework.nudge(h.id);
      final again = demoSchool().homework..restore(homework.toJson());
      expect(again.nudgedAt(h.id), s.clock.now);
    });
  });

  test('changed marks take the place of the first, and so does the news', () {
    final h = set();
    handIn(h);
    final student = news(Cast.maya).length;
    final parent = news(Cast.anita).length;
    homework
      ..returnWork(h.id, Cast.maya, score: 8, comment: 'Good.')
      ..returnWork(h.id, Cast.maya, score: 18, comment: 'I missed a page.');
    final work = homework.submission(h.id, Cast.maya)!;
    expect(work.score, 18);
    expect(work.comment, 'I missed a page.');
    expect(news(Cast.maya), hasLength(student + 1));
    expect(news(Cast.maya).first, 'Label the leaf was marked again');
    expect(
      s.inbox.forPerson(Cast.maya).first.body,
      startsWith('You now have 18 out of 20.'),
    );
    expect(news(Cast.anita), hasLength(parent + 1));
    expect(news(Cast.anita).first, "Maya's homework was marked again");
  });

  test('changing the marks on the demo page replaces its news', () {
    final before = news(Cast.maya).length;
    homework.returnWork('hw-8b-web', Cast.maya, score: 19);
    expect(news(Cast.maya), hasLength(before));
    expect(
      news(Cast.maya),
      isNot(contains('Food web of a rock pool is marked')),
    );
  });

  test('nobody in the demo hands in homework at night', () {
    for (final h in s.homework.forTeacher(Cast.okafor)) {
      for (final work in homework.submissionsFor(h.id)) {
        final at = work.submittedAt!;
        expect(at.hour, inInclusiveRange(7, 21), reason: '${work.id} at $at');
        expect(at.isBefore(h.setOn), isFalse, reason: work.id);
        expect(at.isAfter(s.clock.now), isFalse, reason: work.id);
      }
    }
  });
}
