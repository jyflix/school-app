import 'package:flutter_test/flutter_test.dart';
import 'package:school_app/data/data.dart';

import '../support/school.dart';

void main() {
  late School s;
  setUp(() => s = demoSchool());

  test('moving class keeps every exam result', () {
    final before = {
      for (final e in s.exams.published) e.id: s.exams.overall(Cast.maya, e.id),
    };
    expect(before.values.nonNulls, isNotEmpty);
    s.directory.moveToClass(Cast.maya, '8A');
    for (final MapEntry(:key, :value) in before.entries) {
      expect(s.exams.overall(Cast.maya, key), value);
      // They are still placed among the students they sat it with.
      for (final l in s.exams.report(Cast.maya, key)) {
        expect(l.paper.classId, '8B');
      }
      expect(s.exams.classFor(Cast.maya, key), '8B');
    }
  });

  test('a paper is for those who sat it, wherever they are now', () {
    final paper = s.exams
        .papers(classId: '8B')
        .firstWhere((p) => s.exams.mark(p.id, Cast.maya) != null);
    final other = s.exams
        .papers(examId: paper.examId, classId: '8A', subjectId: paper.subjectId)
        .first;
    s.directory.moveToClass(Cast.maya, '8A');
    bool has(ExamPaper p) => s.exams.sitting(p).any((x) => x.id == Cast.maya);
    expect(has(paper), isTrue);
    expect(has(other), isFalse);
  });

  test('the class average counts the papers the student has marks for', () {
    final exam = s.exams.published.last.id;
    final lines = s.exams.report(Cast.maya, exam);
    final mean =
        lines.fold(
          0.0,
          (sum, l) => sum + l.classAverage / l.paper.maxMarks * 100,
        ) /
        lines.length;
    expect(s.exams.averageBeside(Cast.maya, exam), closeTo(mean, .001));
  });

  test('releasing results tells those who have some, wherever they are', () {
    final exam = s.exams.exams.lastWhere(
      (e) => !e.published && s.exams.overall(Cast.maya, e.id) != null,
    );
    s.directory.moveToClass(Cast.maya, '8A');
    final joined = s.directory.enrol(
      name: 'Wren Holloway',
      classId: '8B',
      guardianName: 'Ada Holloway',
      guardianPhone: '+1 555 0100',
    );
    s.exams.publish(exam.id);
    List<String> links(String id) => [
      for (final a in s.inbox.forPerson(id)) a.link ?? '',
    ];
    expect(links(Cast.maya), contains('reportCard:${exam.id}'));
    // Nothing to open yet, so nothing to announce.
    expect(links(joined.id), isNot(contains('reportCard:${exam.id}')));
    final told = s.inbox.forPerson(Cast.maya).length;
    s.exams.publish(exam.id);
    expect(s.inbox.forPerson(Cast.maya), hasLength(told));
  });

  test('a paper nobody has marked has no average', () {
    expect(s.exams.average('ex-unit2-7A-science'), isNull);
    expect(s.exams.classOverall('7A', 'ex-final'), isNull);
    expect(s.exams.average('ex-unit2-8B-science'), isNotNull);
  });

  test('a student who was away does not hold a released paper open', () {
    final paper = s.exams.paper('ex-unit2-8B-science');
    bool away(Student x) =>
        s.attendance.markFor(x.id, paper.startsAt) == AttendanceMark.absent ||
        s.attendance.markFor(x.id, paper.startsAt) == AttendanceMark.excused;
    for (final x in s.exams.sitting(paper)) {
      if (s.exams.mark(paper.id, x.id) == null && !away(x)) {
        s.exams.setMark(paper.id, x.id, 70);
      }
    }
    expect(s.exams.sitting(paper).where(away), isNotEmpty);
    expect(s.exams.needsMarks(paper), isTrue);
    s.exams.publish(paper.examId);
    expect(s.exams.needsMarks(paper), isFalse);
    // The others would.
    s.exams.setMark(paper.id, Cast.maya, null);
    expect(s.exams.needsMarks(paper), isTrue);
  });

  group('an exam nobody has sat yet', () {
    late School s;
    late String id;
    setUp(() {
      s = demoSchool();
      s.exams.schedule(
        name: 'Spring check',
        startsOn: DateTime(2026, 4, 8),
        startMinute: 9 * 60,
        minutes: 60,
        classIds: ['8B'],
        subjectIds: ['math', 'english', 'science'],
      );
      id = s.exams.exams.last.id;
    });
    List<String> news(String person) => [
      for (final a in s.inbox.forPerson(person)) a.title,
    ];
    void read(String person) => s.inbox.markAllRead(person);

    test('can be moved, and those who know of it hear the new dates', () {
      read(Cast.maya);
      final before = s.exams.papers(examId: id);
      bool move(DateTime day) =>
          s.exams.move(id, startsOn: day, startMinute: 10 * 60, minutes: 45);
      // A Thursday, so the last paper is after the weekend.
      expect(move(DateTime(2026, 4, 16)), isTrue);
      expect(s.exams.exam(id).startsOn, DateTime(2026, 4, 16));
      expect(s.exams.exam(id).endsOn, DateTime(2026, 4, 20));
      final after = s.exams.papers(examId: id);
      expect([for (final p in after) p.id], [for (final p in before) p.id]);
      expect(after.last.startsAt, DateTime(2026, 4, 20, 10));
      expect(after.last.minutes, 45);
      expect(news(Cast.maya).first, 'New dates for Spring check');
      // The first news says to check the timetable, which still holds.
      expect(news(Cast.anita).first, 'Spring check dates are out');
      expect(news(Cast.anita), isNot(contains('New dates for Spring check')));
      move(DateTime(2026, 4, 17));
      expect(
        news(Cast.maya).where((t) => t == 'New dates for Spring check'),
        hasLength(1),
      );
    });

    test('goes without a word for those who have not read of it', () {
      final before = news(Cast.anita).skip(1).toList();
      read(Cast.maya);
      s.exams.cancel(id);
      expect(news(Cast.anita), before);
      expect(news(Cast.maya).first, 'Spring check cancelled');
      expect(news(Cast.maya), isNot(contains('Spring check dates are out')));
      expect(s.exams.exams.where((e) => e.id == id), isEmpty);
      expect(s.exams.papers(examId: id), isEmpty);
      // A second tap finds nothing to do.
      final told = news(Cast.maya).length;
      s.exams.cancel(id);
      expect(news(Cast.maya), hasLength(told));
    });

    test('is called off for those who only know its new dates', () {
      read(Cast.maya);
      s.exams
        ..move(
          id,
          startsOn: DateTime(2026, 4, 16),
          startMinute: 540,
          minutes: 60,
        )
        ..cancel(id);
      expect(news(Cast.maya).first, 'Spring check cancelled');
      expect(news(Cast.maya), isNot(contains('New dates for Spring check')));
    });

    test('is known to everyone when it was set long ago', () {
      s.exams.cancel('ex-final');
      for (final who in [Cast.maya, Cast.anita, Cast.leo]) {
        expect(news(who).first, 'Final exams cancelled');
      }
      expect(s.exams.upcoming('8B').map((p) => p.examId).toSet(), {id});
    });

    test('stays as it is once the first paper has begun', () {
      final (s, wait) = tickingSchool();
      wait(DateTime(2026, 3, 30, 9, 1).difference(tuesday));
      expect(s.exams.isAhead('ex-final'), isFalse);
      s.exams.cancel('ex-final');
      expect(
        s.exams.move(
          'ex-final',
          startsOn: DateTime(2026, 4, 16),
          startMinute: 540,
          minutes: 60,
        ),
        isFalse,
      );
      expect(s.exams.exam('ex-final').startsOn, DateTime(2026, 3, 30));
    });
  });

  group('a mark given after the results are out', () {
    late School s;
    setUp(() => s = demoSchool());
    List<String> news(String id) => [
      for (final a in s.inbox.forPerson(id)) '${a.title}. ${a.body}',
    ];
    ExamPaper paper() => s.exams
        .papers(classId: '8B', subjectId: 'science')
        .firstWhere(
          (p) =>
              s.exams.exam(p.examId).published &&
              s.exams.mark(p.id, Cast.maya) != null,
        );

    test('is news once, however often it changes', () {
      final p = paper();
      final before = news(Cast.anita).length;
      s.exams
        ..setMark(p.id, Cast.maya, 61)
        ..setMark(p.id, Cast.maya, 62.5);
      expect(news(Cast.anita), hasLength(before + 1));
      expect(
        news(Cast.anita).first,
        allOf(startsWith("Maya's Science mark has changed."), contains('62.5')),
      );
      expect(
        news(Cast.maya).first,
        startsWith('Your Science mark has changed'),
      );
    });

    test('that is the same mark is not news', () {
      final p = paper();
      final before = news(Cast.maya).length;
      s.exams.setMark(p.id, Cast.maya, s.exams.mark(p.id, Cast.maya));
      expect(news(Cast.maya), hasLength(before));
    });

    test('and taken away again is news too', () {
      final p = paper();
      final before = news(Cast.anita).length;
      s.exams
        ..setMark(p.id, Cast.maya, 61)
        ..setMark(p.id, Cast.maya, null);
      expect(news(Cast.anita), hasLength(before + 1));
      expect(
        news(Cast.anita).first,
        "Maya's Science mark was taken back. Baseline test: no mark for now.",
      );
      expect(
        news(Cast.maya).first,
        startsWith('Your Science mark was taken back.'),
      );
    });

    test('that is put right before anyone reads of it is not news', () {
      final p = paper();
      final was = s.exams.mark(p.id, Cast.maya);
      final before = news(Cast.anita);
      for (final wrong in [8.0, null]) {
        s.exams
          ..setMark(p.id, Cast.maya, wrong)
          ..setMark(p.id, Cast.maya, was);
        expect(news(Cast.anita), before);
      }
      s.exams.setMark(p.id, Cast.maya, 8);
      s.inbox.markAllRead(Cast.anita);
      s.exams.setMark(p.id, Cast.maya, was);
      expect(
        news(Cast.anita).first,
        startsWith("Maya's Science mark has changed."),
      );
    });

    test('that fills a gap is in, not changed', () {
      final p = paper();
      s.exams.setMark(p.id, Cast.maya, null);
      s.inbox.markAllRead(Cast.maya);
      final before = news(Cast.maya);
      s.exams.setMark(p.id, Cast.maya, 70);
      expect(news(Cast.maya).first, startsWith('Your Science mark is in'));
      s.exams.setMark(p.id, Cast.maya, 72);
      expect(news(Cast.maya).first, startsWith('Your Science mark is in'));
      // Whoever has not read of it hears nothing when it goes.
      s.exams.setMark(p.id, Cast.maya, null);
      expect(news(Cast.maya), before.skip(1));
      // Her mother has yet to read that the first one went.
      s.exams.setMark(p.id, Cast.maya, 74);
      expect(
        news(Cast.anita).first,
        startsWith("Maya's Science mark has changed."),
      );
    });
  });
}
