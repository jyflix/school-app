import 'package:flutter_test/flutter_test.dart';
import 'package:school_app/data/data.dart';

import '../support/school.dart';

void main() {
  test('changing the weather keeps what was written about the day', () {
    final s = demoSchool();
    s.learning
      ..logMood(Cast.maya, 2, note: 'Argued with a friend')
      ..logMood(Cast.maya, 4);
    final entry = s.learning.moodOn(Cast.maya, s.clock.today)!;
    expect((entry.level, entry.note), (4, 'Argued with a friend'));
    s.learning.logMood(Cast.maya, 4, note: '');
    expect(s.learning.moodOn(Cast.maya, s.clock.today)!.note, '');
  });

  test('a teacher hears once that a student has done a quiz', () {
    final s = demoSchool();
    final student = s.directory
        .studentsIn('8B')
        .firstWhere((st) => s.learning.bestAttempt('qz-cells', st.id) == null);
    List<AppAlert> heard() => [
      for (final a in s.inbox.forPerson(Cast.okafor))
        if (a.title == '${student.name} finished a quiz') a,
    ];
    s.learning.finishQuiz('qz-cells', student.id, const [1, 2, 3, 3, 3, 3]);
    expect(heard(), hasLength(1));
    s.learning.finishQuiz('qz-cells', student.id, const [1, 2, 0, 1, 0, 1]);
    expect(heard(), hasLength(1));
    expect(s.learning.bestAttempt('qz-cells', student.id)!.correct, 6);
  });

  test('exam topics come from the syllabus of that class', () {
    final s = demoSchool();
    for (final paper in s.exams.papers(examId: 'ex-final')) {
      final taught = [
        for (final u in s.learning.unitsFor(paper.classId, paper.subjectId))
          if (u.doneTopics > 0) u.title,
      ];
      expect(paper.topics, isNotEmpty);
      expect(paper.topics, taught, reason: paper.id);
    }
  });

  test('Unit test 2 has marks of its own', () {
    final s = demoSchool();
    for (final id in [Cast.maya, Cast.leo]) {
      Map<String, double> marks(String examId) => {
        for (final l in s.exams.report(id, examId)) l.paper.subjectId: l.score,
      };
      final before = marks('ex-mid');
      final after = marks('ex-unit2');
      expect(after, isNotEmpty);
      for (final MapEntry(key: subject, value: mark) in after.entries) {
        expect(mark, isNot(before[subject]), reason: '$id, $subject');
      }
    }
  });
}
