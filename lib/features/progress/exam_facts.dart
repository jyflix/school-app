import '../../core/core.dart';
import '../../data/data.dart';

/// How far a paper's marking has got.
typedef Marking = ({ExamPaper paper, int done, int of});

extension ExamFacts on Exam {
  /// True once the last paper's day has passed.
  bool isOver(DateTime today) => endsOn.isBefore(today);

  /// Why it can no longer be moved or called off.
  String get tooLate => 'Too late. The first paper of $name has begun.';

  /// The days it runs, such as `9 Mar to 13 Mar`.
  String span(Fmt fmt) => sameDay(startsOn, endsOn)
      ? fmt.shortDate(startsOn)
      : '${fmt.shortDate(startsOn)} to ${fmt.shortDate(endsOn)}';
}

extension MarkingFacts on ExamStore {
  /// Marks in for a paper, out of the students who should have one.
  Marking marking(ExamPaper paper) {
    final marks = marksFor(paper.id);
    final students = sitting(paper);
    return (
      paper: paper,
      done: students.where((s) => marks.containsKey(s.id)).length,
      of: students.length,
    );
  }
}

extension MarkingState on Marking {
  bool get complete => done >= of;
  int get left => of - done;
  double get share => of == 0 ? 1 : done / of;
}

/// How many families these students come from. Brothers and sisters share their
/// guardians, so they count once.
int familiesOf(Iterable<Student> students) => {
  for (final s in students)
    s.guardianIds.isEmpty ? s.id : ([...s.guardianIds]..sort()).join('|'),
}.length;
