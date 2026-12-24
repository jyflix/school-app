import '../models/models.dart';
import 'directory_store.dart';
import 'inbox_store.dart';
import 'store.dart';

/// Where one student stands with one piece of homework.
enum HomeworkStatus { todo, overdue, submitted, returned }

class HomeworkStore extends SchoolStore {
  HomeworkStore(
    super.clock, {
    required this.directory,
    required this.inbox,
    required List<Homework> homework,
    required List<Submission> submissions,
  }) : _homework = [...homework],
       _submissions = {for (final s in submissions) s.id: s};

  final DirectoryStore directory;
  final InboxStore inbox;

  List<Homework> _homework;
  Map<String, Submission> _submissions;

  Homework? find(String id) => _homework.where((h) => h.id == id).firstOrNull;
  Homework byId(String id) =>
      find(id) ?? (throw StateError('No homework with id $id'));

  /// Homework set for a class, soonest due first.
  List<Homework> forClass(String classId) =>
      _homework.where((h) => h.classId == classId).toList()
        ..sort((a, b) => a.dueOn.compareTo(b.dueOn));

  List<Homework> forStudent(String studentId) =>
      forClass(directory.student(studentId).classId);

  /// Homework a teacher has set, newest first.
  List<Homework> forTeacher(String teacherId) =>
      _homework.where((h) => h.teacherId == teacherId).toList()
        ..sort((a, b) => b.setOn.compareTo(a.setOn));

  Submission? submission(String homeworkId, String studentId) =>
      _submissions['$homeworkId/$studentId'];

  /// Whether a student has put anything on the page yet.
  bool isStarted(String homeworkId, String studentId) {
    final work = submission(homeworkId, studentId);
    return work != null && (work.text.trim().isNotEmpty || work.photo != null);
  }

  /// Work handed in for one homework, oldest first. Drafts are left out.
  List<Submission> submissionsFor(String homeworkId) =>
      _submissions.values
          .where(
            (s) =>
                s.homeworkId == homeworkId && s.state != SubmissionState.draft,
          )
          .toList()
        ..sort((a, b) => a.submittedAt!.compareTo(b.submittedAt!));

  HomeworkStatus statusFor(Homework homework, String studentId) {
    final state = submission(homework.id, studentId)?.state;
    return switch (state) {
      SubmissionState.returned => HomeworkStatus.returned,
      SubmissionState.submitted => HomeworkStatus.submitted,
      _ when homework.dueOn.isBefore(now) => HomeworkStatus.overdue,
      _ => HomeworkStatus.todo,
    };
  }

  /// What a student still has to do: overdue work first, then by due date.
  List<Homework> openFor(String studentId) => forStudent(studentId)
      .where(
        (h) => switch (statusFor(h, studentId)) {
          HomeworkStatus.todo || HomeworkStatus.overdue => true,
          _ => false,
        },
      )
      .toList();

  /// Handed-in work waiting for a teacher, oldest first.
  List<Submission> toMark(String teacherId) {
    final mine = {for (final h in forTeacher(teacherId)) h.id};
    return _submissions.values
        .where(
          (s) =>
              s.state == SubmissionState.submitted &&
              mine.contains(s.homeworkId),
        )
        .toList()
      ..sort((a, b) => a.submittedAt!.compareTo(b.submittedAt!));
  }

  /// When a class was last nudged about a homework. Null when it never was.
  DateTime? nudgedAt(String homeworkId) {
    DateTime? last;
    for (final s in directory.studentsIn(byId(homeworkId).classId)) {
      for (final a in inbox.forPerson(s.id)) {
        // The words [nudge] sends, which tell it from news of the homework.
        if (a.title != 'Still to hand in') continue;
        if (a.link != 'homework:$homeworkId') continue;
        if (last == null || a.at.isAfter(last)) last = a.at;
      }
    }
    return last;
  }

  // Actions ------------------------------------------------------------------

  Homework assign({
    required String classId,
    required String subjectId,
    required String teacherId,
    required String title,
    required String brief,
    required DateTime dueOn,
    int points = 20,
    int minutes = 30,
  }) {
    final homework = Homework(
      id: newId('hw'),
      classId: classId,
      subjectId: subjectId,
      teacherId: teacherId,
      title: title,
      brief: brief,
      setOn: now,
      dueOn: dueOn,
      points: points,
      minutes: minutes,
    );
    commit(() => _homework = [..._homework, homework]);
    final subject = DirectoryStore.subject(subjectId).name;
    for (final s in directory.studentsIn(classId)) {
      inbox.notify(
        [s.id],
        kind: AlertKind.homework,
        title: 'New $subject homework',
        body: title,
        link: 'homework:${homework.id}',
      );
    }
    return homework;
  }

  void saveDraft(
    String homeworkId,
    String studentId, {
    String? text,
    String? photo,
    bool clearPhoto = false,
  }) {
    final current = submission(homeworkId, studentId);
    if (current != null && current.state != SubmissionState.draft) return;
    final base =
        current ??
        Submission(
          homeworkId: homeworkId,
          studentId: studentId,
          text: '',
          state: SubmissionState.draft,
        );
    final next = base.copyWith(
      text: text,
      photo: photo,
      clearPhoto: clearPhoto,
    );
    commit(() => _submissions = {..._submissions, next.id: next});
  }

  void submit(
    String homeworkId,
    String studentId, {
    required String text,
    String? photo,
  }) {
    final homework = byId(homeworkId);
    final next = Submission(
      homeworkId: homeworkId,
      studentId: studentId,
      text: text,
      photo: photo,
      state: SubmissionState.submitted,
      submittedAt: now,
    );
    commit(() => _submissions = {..._submissions, next.id: next});
    inbox.notify(
      [homework.teacherId],
      kind: AlertKind.homework,
      title: '${directory.nameOf(studentId)} handed in work',
      body: '${homework.title}, ${homework.classId}',
      link: 'marking:${next.id}',
    );
  }

  /// Gives marked work back, with the teacher's score, comment and pen strokes.
  void returnWork(
    String homeworkId,
    String studentId, {
    required double score,
    String comment = '',
    List<PenStroke> strokes = const [],
  }) {
    final homework = byId(homeworkId);
    final current = submission(homeworkId, studentId);
    if (current == null) return;
    final next = current.copyWith(
      state: SubmissionState.returned,
      returnedAt: now,
      score: score.clamp(0, homework.points).toDouble(),
      comment: comment,
      strokes: strokes,
    );
    commit(() => _submissions = {..._submissions, next.id: next});
    final student = directory.student(studentId);
    final marks = '${_tidy(next.score!)} out of ${homework.points}';
    inbox
      ..notify(
        [studentId],
        kind: AlertKind.grade,
        title: '${homework.title} is marked',
        body: 'You got $marks. Tap to see the red pen.',
        link: 'homework:$homeworkId',
      )
      ..notify(
        student.guardianIds,
        kind: AlertKind.grade,
        title: "${student.firstName}'s homework came back",
        body: '${homework.title}: $marks.',
        link: 'homework:$homeworkId',
      );
  }

  /// Nudges everyone who has not handed in yet. Returns how many.
  int nudge(String homeworkId) {
    final homework = byId(homeworkId);
    final waiting = [
      for (final s in directory.studentsIn(homework.classId))
        if (statusFor(homework, s.id)
            case HomeworkStatus.todo || HomeworkStatus.overdue)
          s.id,
    ];
    inbox.notify(
      waiting,
      kind: AlertKind.homework,
      title: 'Still to hand in',
      body: homework.title,
      link: 'homework:$homeworkId',
    );
    return waiting.length;
  }

  static String _tidy(double v) =>
      v == v.roundToDouble() ? v.toStringAsFixed(0) : v.toStringAsFixed(1);

  @override
  String get key => 'homework';

  @override
  Json toJson() => {
    'homework': [for (final h in _homework) h.toJson()],
    'submissions': [for (final s in _submissions.values) s.toJson()],
  };

  @override
  void restore(Json json) => commit(() {
    _homework = json.list('homework', Homework.fromJson);
    _submissions = {
      for (final s in json.list('submissions', Submission.fromJson)) s.id: s,
    };
  });
}
