import '../models/models.dart';
import 'attendance_store.dart';
import 'directory_store.dart';
import 'inbox_store.dart';
import 'store.dart';

class ExamStore extends SchoolStore {
  ExamStore(
    super.clock, {
    required this.directory,
    required this.inbox,
    required this.attendance,
    required List<Exam> exams,
    required List<ExamPaper> papers,
    required Map<String, Map<String, double>> marks,
  }) : _exams = [...exams],
       _papers = [...papers],
       _marks = {...marks};

  final DirectoryStore directory;
  final InboxStore inbox;
  final AttendanceStore attendance;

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

  /// Whether nobody has sat an exam yet, so that it can still be moved or
  /// called off.
  bool isAhead(String examId) {
    final first = papers(examId: examId).firstOrNull;
    return first != null && first.startsAt.isAfter(now);
  }

  /// Papers a class has not sat yet, soonest first.
  List<ExamPaper> upcoming(String classId) =>
      papers(classId: classId).where((p) => p.startsAt.isAfter(now)).toList();

  double? mark(String paperId, String studentId) => _marks[paperId]?[studentId];
  Map<String, double> marksFor(String paperId) =>
      Map.unmodifiable(_marks[paperId] ?? const {});

  /// The average mark on a paper, or null while nobody has one.
  double? average(String paperId) => _mean([...marksFor(paperId).values]);

  /// Who a paper is for: everyone with a mark on it, and everyone in the class
  /// who should have one. That leaves out students who sat the subject with
  /// another class, or joined the school after it.
  List<Student> sitting(ExamPaper paper) {
    final marked = marksFor(paper.id).keys.toSet();
    final elsewhere = {
      for (final p in papers(examId: paper.examId, subjectId: paper.subjectId))
        if (p.id != paper.id) ...marksFor(p.id).keys,
    };
    bool expected(Student s) =>
        !elsewhere.contains(s.id) &&
        !(s.joinedOn?.isAfter(paper.startsAt) ?? false);
    return [
      for (final s in directory.studentsIn(paper.classId))
        if (marked.contains(s.id) || expected(s)) s,
      for (final s in directory.students)
        if (s.classId != paper.classId && marked.contains(s.id)) s,
    ];
  }

  /// Whether a paper is waiting for marks. Once the results are out, students
  /// who were away that day no longer count: they may never sit it.
  bool needsMarks(ExamPaper paper) {
    final released = exam(paper.examId).published;
    return sitting(paper).any(
      (s) =>
          mark(paper.id, s.id) == null &&
          switch (attendance.markFor(s.id, paper.startsAt)) {
            AttendanceMark.absent || AttendanceMark.excused => !released,
            _ => true,
          },
    );
  }

  /// The papers of one exam that a student has a mark for. The marks are
  /// theirs, so this does not ask which class they are in now.
  List<ExamPaper> _sat(String studentId, String examId) => [
    for (final p in papers(examId: examId))
      if (mark(p.id, studentId) != null) p,
  ];

  /// The class a student sat an exam with, or the one they are in now while
  /// they have no marks.
  String classFor(String studentId, String examId) =>
      _sat(studentId, examId).firstOrNull?.classId ??
      directory.student(studentId).classId;

  /// Papers of one exam that a student still has no mark for.
  List<ExamPaper> unmarked(String studentId, String examId) {
    final done = {for (final p in _sat(studentId, examId)) p.subjectId};
    return [
      for (final p in papers(
        examId: examId,
        classId: classFor(studentId, examId),
      ))
        if (!done.contains(p.subjectId)) p,
    ];
  }

  /// A student's report card for one exam. Subjects without a mark are left
  /// out; [unmarked] has those.
  List<ReportLine> report(String studentId, String examId) => [
    for (final p in _sat(studentId, examId))
      if (mark(p.id, studentId) case final double score)
        ReportLine(
          paper: p,
          score: score,
          classAverage: average(p.id)!,
          rank: 1 + _marks[p.id]!.values.where((v) => v > score).length,
          outOf: _marks[p.id]!.length,
        ),
  ];

  /// Overall percentage for one exam, or null when nothing is marked.
  double? overall(String studentId, String examId) =>
      _mean([for (final l in report(studentId, examId)) l.percent]);

  /// What the class got, on average, in the papers [overall] counts.
  double? averageBeside(String studentId, String examId) => _mean([
    for (final l in report(studentId, examId))
      l.classAverage / l.paper.maxMarks * 100,
  ]);

  static double? _mean(List<double> values) =>
      values.isEmpty ? null : values.reduce((a, b) => a + b) / values.length;

  /// Average overall percentage for a class, from the papers that have marks,
  /// or null while none has.
  double? classOverall(String classId, String examId) => _mean([
    for (final p in papers(examId: examId, classId: classId))
      if (average(p.id) case final double marks) marks / p.maxMarks * 100,
  ]);

  /// Average overall percentage for the school, from the classes that have
  /// marks, or null while none has.
  double? schoolOverall(String examId) => _mean([
    for (final classId in {for (final p in papers(examId: examId)) p.classId})
      ?classOverall(classId, examId),
  ]);

  // Actions ------------------------------------------------------------------

  /// Gives, changes or takes away a mark. Once the results are out, the student
  /// and their family hear of it.
  void setMark(String paperId, String studentId, double? score) {
    final on = paper(paperId);
    final before = mark(paperId, studentId);
    final after = score?.clamp(0, on.maxMarks).toDouble();
    if (after == before) return;
    commit(
      () => _marks = {
        ..._marks,
        paperId: {
          for (final MapEntry(:key, :value) in marksFor(paperId).entries)
            if (key != studentId) key: value,
          studentId: ?after,
        },
      },
    );
    final of = exam(on.examId);
    if (!of.published) return;
    // Everyone hears what is different from what they last read, so news they
    // have not read yet keeps the mark they knew before it.
    final key = 'mark/$paperId/$studentId/';
    final student = directory.student(studentId);
    final subject = DirectoryStore.subject(on.subjectId).name;
    for (final id in [studentId, ...student.guardianIds]) {
      final told = [
        for (final a in inbox.forPerson(id))
          if (a.about?.startsWith(key) ?? false) a,
      ];
      final unread = told.where((a) => !a.read).firstOrNull;
      final knew = unread == null
          ? before
          : double.tryParse(unread.about!.substring(key.length));
      for (final a in told) {
        inbox.withdraw(a.about!, from: {id});
      }
      if (after == knew) continue;
      final (what, says) = after == null
          ? ('was taken back', 'no mark for now')
          : (
              knew == null ? 'is in' : 'has changed',
              '${tidyScore(after)} out of ${on.maxMarks}',
            );
      final own = id == studentId;
      inbox.notify(
        [id],
        kind: AlertKind.grade,
        title: '${own ? 'Your' : "${student.firstName}'s"} $subject mark $what',
        body: '${of.name}: $says.',
        // A parent may have more than one child with this exam.
        link: 'reportCard:${of.id}${own ? '' : '/$studentId'}',
        about: '$key$knew',
      );
    }
  }

  /// One subject each school day, all at the same time of day.
  static Map<String, DateTime> _oneADay(
    Iterable<String> subjectIds,
    DateTime startsOn,
    int startMinute,
  ) {
    var day = isSchoolDay(startsOn) ? dayOf(startsOn) : nextSchoolDay(startsOn);
    final out = <String, DateTime>{};
    for (final subject in subjectIds) {
      out[subject] = day.add(Duration(minutes: startMinute));
      day = nextSchoolDay(day);
    }
    return out;
  }

  /// The students of some classes and their parents.
  Set<String> _families(Iterable<String> classIds) => {
    for (final p in directory.reach(Audience(classIds: classIds.toSet())))
      if (!p.role.isStaff) p.id,
  };

  /// The families of an exam who know of it: all but those whose first news of
  /// it is still unread.
  Set<String> _aware(String examId) =>
      _families(_classes(examId)).difference(inbox.unreadBy(examId));

  Set<String> _classes(String examId) => {
    for (final p in papers(examId: examId)) p.classId,
  };

  /// The exams of some classes. For a parent that means a child in one of them.
  static String _link(Iterable<String> classIds) =>
      'exams:${classIds.join(',')}';

  static String _newDates(String examId) => '$examId/dates';

  void schedule({
    required String name,
    required DateTime startsOn,
    required int startMinute,
    required int minutes,
    required List<String> classIds,
    List<String> subjectIds = DirectoryStore.examSubjects,
  }) {
    final id = newId('exam');
    final times = _oneADay(subjectIds, startsOn, startMinute);
    commit(() {
      _exams = [
        ..._exams,
        Exam(
          id: id,
          name: name,
          startsOn: dayOf(times.values.first),
          endsOn: dayOf(times.values.last),
        ),
      ];
      _papers = [
        ..._papers,
        for (final MapEntry(key: subject, value: startsAt) in times.entries)
          for (final classId in classIds)
            ExamPaper(
              id: '$id-$classId-$subject',
              examId: id,
              classId: classId,
              subjectId: subject,
              startsAt: startsAt,
              minutes: minutes,
              room: directory.classById(classId).room,
              topics: const [],
            ),
      ];
    });
    inbox.notify(
      _families(classIds),
      kind: AlertKind.event,
      title: '$name dates are out',
      body: '${subjectIds.length} papers. Check the exam timetable.',
      link: _link(classIds),
      about: id,
    );
  }

  /// Gives an exam nobody has sat yet other days, one subject each in the order
  /// they were in, and tells the families who know of it. False when it has
  /// already begun.
  bool move(
    String examId, {
    required DateTime startsOn,
    required int startMinute,
    required int minutes,
  }) {
    if (!isAhead(examId)) return false;
    final times = _oneADay(
      {for (final p in papers(examId: examId)) p.subjectId},
      startsOn,
      startMinute,
    );
    commit(() {
      _exams = replaceWhere(
        _exams,
        (e) => e.id == examId,
        (e) => e.copyWith(
          startsOn: dayOf(times.values.first),
          endsOn: dayOf(times.values.last),
        ),
      );
      _papers = replaceWhere(
        _papers,
        (p) => p.examId == examId,
        (p) => p.at(times[p.subjectId]!, minutes: minutes),
      );
    });
    inbox
      ..withdraw(_newDates(examId))
      ..notify(
        _aware(examId),
        kind: AlertKind.event,
        title: 'New dates for ${exam(examId).name}',
        body: 'Check the exam timetable.',
        link: _link(_classes(examId)),
        about: _newDates(examId),
      );
    return true;
  }

  /// Calls off an exam nobody has sat yet, and tells everyone who knows of it.
  void cancel(String examId) {
    if (!isAhead(examId)) return;
    final name = exam(examId).name;
    final aware = _aware(examId);
    final link = _link(_classes(examId));
    commit(() {
      _exams = _exams.where((e) => e.id != examId).toList();
      _papers = _papers.where((p) => p.examId != examId).toList();
    });
    inbox.withdraw(_newDates(examId));
    inbox.notify(
      {...aware, ...inbox.withdraw(examId)},
      kind: AlertKind.event,
      title: '$name cancelled',
      body: 'Its papers are off the exam timetable.',
      link: link,
    );
  }

  /// Students with a report card for an exam: anyone with a mark in it.
  List<Student> reported(String examId) => [
    for (final s in directory.students)
      if (_sat(s.id, examId).isNotEmpty) s,
  ];

  /// Releases results, and tells the students and parents who have some.
  void publish(String examId) {
    final target = exam(examId);
    if (target.published) return;
    commit(
      () => _exams = replaceWhere(
        _exams,
        (e) => e.id == examId,
        (e) => e.copyWith(published: true),
      ),
    );
    inbox.notify(
      [
        for (final s in reported(examId)) ...[s.id, ...s.guardianIds],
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
