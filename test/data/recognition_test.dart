import 'package:flutter_test/flutter_test.dart';
import 'package:school_app/data/data.dart';

import '../support/school.dart';

void main() {
  List<AppAlert> merits(School s, String person) => [
    for (final a in s.inbox.forPerson(person))
      if (a.kind == AlertKind.merit) a,
  ];

  test('undoing a merit takes the news back from everyone', () {
    final s = demoSchool();
    final before = [
      for (final id in [Cast.maya, Cast.anita]) merits(s, id).length,
    ];
    for (final (points, reason) in [
      (5, 'Kindness'),
      (-2, 'Needs a reminder'),
    ]) {
      s.recognition.award(
        studentId: Cast.maya,
        givenBy: Cast.okafor,
        points: points,
        reason: reason,
      );
      expect(merits(s, Cast.maya).length, before[0] + 1);
      expect(merits(s, Cast.anita).length, before[1] + 1);
      s.recognition.undoAward(s.recognition.givenBy(Cast.okafor).first.id);
      expect(merits(s, Cast.maya).length, before[0]);
      expect(merits(s, Cast.anita).length, before[1]);
    }
  });

  test('a student is spoken to, and a parent reads the name', () {
    final s = demoSchool();
    for (final (points, reason) in [
      (5, 'Kindness'),
      (-2, 'Needs a reminder'),
    ]) {
      s.recognition.award(
        studentId: Cast.maya,
        givenBy: Cast.okafor,
        points: points,
        reason: reason,
      );
      final own = merits(s, Cast.maya).first;
      expect('${own.title} ${own.body}', isNot(contains('Maya')));
      expect(own.title, contains('you'));
      expect(merits(s, Cast.anita).first.title, contains('Maya'));
    }
  });

  test('doing one quiz again does not count as another quiz', () {
    final s = demoSchool();
    final student = s.directory
        .studentsIn('8B')
        .firstWhere((st) => s.learning.attemptsBy(st.id).isEmpty);
    for (var i = 0; i < 3; i++) {
      s.learning.finishQuiz('qz-cells', student.id, const [1, 2, 0, 1, 0, 1]);
    }
    final badge = s.recognition
        .badgesFor(student.id)
        .firstWhere((b) => b.id == 'quiz');
    expect(badge.current, 1);
  });
}
