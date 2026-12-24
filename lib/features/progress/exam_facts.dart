import '../../core/core.dart';
import '../../data/data.dart';

/// How far a paper's marking has got.
typedef Marking = ({ExamPaper paper, int done, int of});

extension ExamFacts on Exam {
  /// True once the last paper's day has passed.
  bool isOver(DateTime today) => endsOn.isBefore(today);

  /// The days it runs, such as `9 Mar to 13 Mar`.
  String span(Fmt fmt) => sameDay(startsOn, endsOn)
      ? fmt.shortDate(startsOn)
      : '${fmt.shortDate(startsOn)} to ${fmt.shortDate(endsOn)}';
}

extension MarkingFacts on ExamStore {
  /// Marks in for a paper, out of the students who should have one.
  Marking marking(ExamPaper paper) {
    final marks = marksFor(paper.id);
    final class_ = directory.studentsIn(paper.classId);
    return (
      paper: paper,
      done: class_.where((s) => marks.containsKey(s.id)).length,
      of: class_.length,
    );
  }
}

extension MarkingState on Marking {
  bool get complete => done >= of;
  int get left => of - done;
  double get share => of == 0 ? 1 : done / of;
}

/// How many families have a child in these classes. Brothers and sisters share
/// their guardians, so they count once.
int familiesIn(DirectoryStore directory, Set<String> classIds) => {
  for (final s in directory.students)
    if (classIds.contains(s.classId))
      s.guardianIds.isEmpty ? s.id : ([...s.guardianIds]..sort()).join('|'),
}.length;
