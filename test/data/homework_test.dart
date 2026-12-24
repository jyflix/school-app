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
