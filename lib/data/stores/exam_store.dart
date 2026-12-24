import '../models/models.dart';
import 'directory_store.dart';
import 'inbox_store.dart';
import 'store.dart';

class ExamStore extends SchoolStore {
  ExamStore(
    super.clock, {
    required this.directory,
    required this.inbox,
    required List<Exam> exams,
    required List<ExamPaper> papers,
    required Map<String, Map<String, double>> marks,
  }) : _exams = [...exams],
       _papers = [...papers],
       _marks = {...marks};

  final DirectoryStore directory;
  final InboxStore inbox;

  List<Exam> _exams;
  List<ExamPaper> _papers;

  /// Paper id, then student id, to score.
  Map<String, Map<String, double>> _marks;

  /// Oldest first.
  List<Exam> get exams =>
      [..._exams]..sort((a, b) => a.startsOn.compareTo(b.startsOn));
  List<Exam> get published => exams.where((e) => e.published).toList();

  Exam exam(String id) => _exams.firstWhere((e) => e.id == id);
  ExamPaper paper(String id) => _papers.firstWhere((p) => p.id == id);

  /// Papers in sitting order, optionally for one exam, class or subject.
  List<ExamPaper> papers({
    String? examId,
    String? classId,
    String? subjectId,
  }) =>
      _papers
          .where(
            (p) =>
                (examId == null || p.examId == examId) &&
                (classId == null || p.classId == classId) &&
                (subjectId == null || p.subjectId == subjectId),
          )
          .toList()
        ..sort((a, b) => a.startsAt.compareTo(b.startsAt));

  /// Papers a class has not sat yet, soonest first.
  List<ExamPaper> upcoming(String classId) =>
      papers(classId: classId).where((p) => p.startsAt.isAfter(now)).toList();

  double? mark(String paperId, String studentId) => _marks[paperId]?[studentId];
  Map<String, double> marksFor(String paperId) =>
      Map.unmodifiable(_marks[paperId] ?? const {});

  double average(String paperId) {
    final scores = _marks[paperId]?.values ?? const <double>[];
    if (scores.isEmpty) return 0;
    return scores.reduce((a, b) => a + b) / scores.length;
  }

  /// A student's report card for one exam. Subjects without a mark are left out.
  List<ReportLine> report(String studentId, String examId) {
    final classId = directory.student(studentId).classId;
    return [
      for (final p in papers(examId: examId, classId: classId))
        if (mark(p.id, studentId) case final double score)
          ReportLine(
            paper: p,
            score: score,
            classAverage: average(p.id),
            rank: 1 + _marks[p.id]!.values.where((v) => v > score).length,
            outOf: _marks[p.id]!.length,
          ),
    ];
  }

  /// Overall percentage for one exam, or null when nothing is marked.
  double? overall(String studentId, String examId) {
    final lines = report(studentId, examId);
    if (lines.isEmpty) return null;
    return lines.fold(0.0, (sum, l) => sum + l.percent) / lines.length;
  }

  /// Average overall percentage for a class.
  double classOverall(String classId, String examId) {
    final ps = papers(
      examId: examId,
      classId: classId,
    ).where((p) => (_marks[p.id] ?? const {}).isNotEmpty).toList();
    if (ps.isEmpty) return 0;
    return ps.fold(0.0, (sum, p) => sum + average(p.id) / p.maxMarks * 100) /
        ps.length;
  }

  // Actions ------------------------------------------------------------------

  void setMark(String paperId, String studentId, double? score) => commit(() {
    final marks = {...?_marks[paperId]};
    if (score == null) {
      marks.remove(studentId);
    } else {
      marks[studentId] = score.clamp(0, paper(paperId).maxMarks).toDouble();
    }
    _marks = {..._marks, paperId: marks};
  });

  void schedule({
    required String name,
    required DateTime startsOn,
    required int startMinute,
    required int minutes,
    required List<String> classIds,
    List<String> subjectIds = DirectoryStore.examSubjects,
  }) {
    final id = newId('exam');
    final papers = <ExamPaper>[];
    var date = isSchoolDay(startsOn)
        ? dayOf(startsOn)
        : nextSchoolDay(startsOn);
    var last = date;
    for (final subject in subjectIds) {
      for (final classId in classIds) {
        papers.add(
          ExamPaper(
            id: '$id-$classId-$subject',
            examId: id,
            classId: classId,
            subjectId: subject,
            startsAt: date.add(Duration(minutes: startMinute)),
            minutes: minutes,
            room: directory.classById(classId).room,
            topics: const [],
          ),
        );
      }
      last = date;
      date = nextSchoolDay(date);
    }
    commit(() {
      _exams = [
        ..._exams,
        Exam(id: id, name: name, startsOn: dayOf(startsOn), endsOn: last),
      ];
      _papers = [..._papers, ...papers];
    });
    inbox.notify(
      [
        for (final p in directory.reach(Audience(classIds: classIds.toSet())))
          if (!p.role.isStaff) p.id,
      ],
      kind: AlertKind.event,
      title: '$name dates are out',
      body: '${subjectIds.length} papers. Check the exam timetable.',
      link: 'exams',
    );
  }

  /// Releases results to students and parents.
  void publish(String examId) {
    final target = exam(examId);
    commit(
      () => _exams = replaceWhere(
        _exams,
        (e) => e.id == examId,
        (e) => e.copyWith(published: true),
      ),
    );
    final classIds = {for (final p in papers(examId: examId)) p.classId};
    inbox.notify(
      [
        for (final p in directory.reach(Audience(classIds: classIds)))
          if (!p.role.isStaff) p.id,
      ],
      kind: AlertKind.grade,
      title: '${target.name} results are out',
      body: 'The report card is ready to open.',
      link: 'reportCard:$examId',
    );
  }

  @override
  String get key => 'exams';

  @override
  Json toJson() => {
    'exams': [for (final e in _exams) e.toJson()],
    'papers': [for (final p in _papers) p.toJson()],
    'marks': _marks,
  };

  @override
  void restore(Json json) => commit(() {
    _exams = json.list('exams', Exam.fromJson);
    _papers = json.list('papers', ExamPaper.fromJson);
    _marks = {
      for (final p in json.object('marks').entries)
        p.key: {
          for (final m in (p.value! as Map).entries)
            m.key as String: (m.value as num).toDouble(),
        },
    };
  });
}
