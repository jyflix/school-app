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
}
