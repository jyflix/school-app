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

  /// When each class was last nudged, by homework.
  Map<String, DateTime> _nudged = const {};

  /// The page someone has gone to take a photo for.
  String? _photoFor;

  Homework? find(String id) => _homework.where((h) => h.id == id).firstOrNull;
  Homework byId(String id) =>
      find(id) ?? (throw StateError('No homework with id $id'));

  /// Homework set for a class, soonest due first.
  List<Homework> forClass(String classId) =>
      _homework.where((h) => h.classId == classId).toList()
        ..sort((a, b) => a.dueOn.compareTo(b.dueOn));

  /// What a student has been set, soonest due first. Work they handed in with
  /// another class stays theirs.
  List<Homework> forStudent(String studentId) {
    final student = directory.student(studentId);
    return [
      for (final h in _homework)
        if (isFor(h, student)) h,
    ]..sort((a, b) => a.dueOn.compareTo(b.dueOn));
  }

  /// Whether a homework is one of a student's: still to do, or handed in,
  /// perhaps with another class.
  bool isFor(Homework homework, Student student) =>
      _sent(homework.id, student.id) || _owes(student, homework);

  /// Everyone a homework was set for, in roll order, and after them anyone who
  /// handed it in and is in another class now.
  List<Student> studentsFor(Homework homework) => [
    for (final s in directory.studentsIn(homework.classId))
      if (isFor(homework, s)) s,
    for (final s in directory.students)
      if (s.classId != homework.classId && _sent(homework.id, s.id)) s,
  ];

  /// Nobody owes work that was due by the day they joined the class.
  static bool _owes(Student student, Homework homework) {
    final since = student.inClassSince;
    return student.classId == homework.classId &&
        (since == null || dayOf(homework.dueOn).isAfter(dayOf(since)));
  }

  /// Whether work is with the teacher, or back from them.
  bool _sent(String homeworkId, String studentId) =>
      switch (submission(homeworkId, studentId)?.state) {
        null || SubmissionState.draft => false,
        SubmissionState.submitted || SubmissionState.returned => true,
      };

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

  /// Work handed in for one homework, oldest first. Drafts are left out, and
  /// so is work from anyone who has left the school.
  List<Submission> submissionsFor(String homeworkId) => _handedIn(
    (s) => s.homeworkId == homeworkId && s.state != SubmissionState.draft,
  );

  List<Submission> _handedIn(bool Function(Submission) test) =>
      _submissions.values
          .where((s) => test(s) && directory.person(s.studentId).active)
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
    return _handedIn(
      (s) =>
          s.state == SubmissionState.submitted && mine.contains(s.homeworkId),
    );
  }

  /// When a class was last nudged about a homework. Null when it never was.
  DateTime? nudgedAt(String homeworkId) => _nudged[homeworkId];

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
    WorkPhoto? photo,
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

  /// Remembers which page a photo is for, because the app may be closed while
  /// the camera is open.
  void awaitPhoto(String homeworkId, String studentId) =>
      commit(() => _photoFor = '$homeworkId/$studentId');

  bool awaitsPhoto(String homeworkId, String studentId) =>
      _photoFor == '$homeworkId/$studentId';

  /// Puts the photo on the page it was for. Null when they changed their mind.
  void photoCame(WorkPhoto? photo) {
    final page = _photoFor?.split('/');
    if (page == null) return;
    commit(() => _photoFor = null);
    if (photo != null) saveDraft(page.first, page.last, photo: photo);
  }

  /// Hands work in, once. What the teacher has, or has marked, stays as it is.
  void submit(
    String homeworkId,
    String studentId, {
    required String text,
    WorkPhoto? photo,
  }) {
    if (_sent(homeworkId, studentId)) return;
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
    inbox
      ..withdraw(_nudge(homeworkId), from: {studentId})
      ..notify(
        [homework.teacherId],
        kind: AlertKind.homework,
        title: '${directory.nameOf(studentId)} handed in work',
        body: '${homework.title}, ${homework.classId}',
        link: 'marking:${next.id}',
      );
  }

  /// Gives marked work back, with the teacher's score, comment and pen strokes.
  /// Work that is back already gets its marks changed.
  void returnWork(
    String homeworkId,
    String studentId, {
    required double score,
    String comment = '',
    List<PenStroke> strokes = const [],
  }) {
    if (!_sent(homeworkId, studentId)) return;
    final homework = byId(homeworkId);
    final current = submission(homeworkId, studentId)!;
    final again = current.state == SubmissionState.returned;
    final next = current.copyWith(
      state: SubmissionState.returned,
      returnedAt: now,
      score: score.clamp(0, homework.points).toDouble(),
      comment: comment,
      strokes: strokes,
    );
    commit(() => _submissions = {..._submissions, next.id: next});
    final student = directory.student(studentId);
    final marks = '${tidyScore(next.score!)} out of ${homework.points}';
    inbox
      ..withdraw(next.id)
      ..notify(
        [studentId],
        kind: AlertKind.grade,
        title: '${homework.title} ${again ? 'was marked again' : 'is marked'}',
        body:
            '${again ? 'You now have' : 'You got'} $marks. '
            'Tap to see the red pen.',
        link: 'homework:$homeworkId',
        about: next.id,
      )
      ..notify(
        student.guardianIds,
        kind: AlertKind.grade,
        title:
            "${student.firstName}'s homework "
            '${again ? 'was marked again' : 'came back'}',
        body: '${homework.title}: ${again ? 'now ' : ''}$marks.',
        link: 'homework:${next.id}',
        about: next.id,
      );
  }

  /// Nudges everyone who has not handed in yet, in place of any earlier nudge.
  /// Returns how many.
  int nudge(String homeworkId) {
    final homework = byId(homeworkId);
    final waiting = {
      for (final s in studentsFor(homework))
        if (!_sent(homeworkId, s.id)) s.id,
    };
    if (waiting.isEmpty) return 0;
    commit(() => _nudged = {..._nudged, homeworkId: now});
    inbox
      ..withdraw(_nudge(homeworkId), from: waiting)
      ..notify(
        waiting,
        kind: AlertKind.homework,
        title: 'Still to hand in',
        body: homework.title,
        link: 'homework:$homeworkId',
        about: _nudge(homeworkId),
      );
    return waiting.length;
  }

  static String _nudge(String homeworkId) => '$homeworkId/nudge';

  @override
  String get key => 'homework';

  @override
  Json toJson() => {
    'homework': [for (final h in _homework) h.toJson()],
    'submissions': [for (final s in _submissions.values) s.toJson()],
    'nudged': _nudged.map((id, at) => MapEntry(id, at.toIso8601String())),
    'photoFor': _photoFor,
  };

  @override
  void restore(Json json) => commit(() {
    _homework = json.list('homework', Homework.fromJson);
    _submissions = {
      for (final s in json.list('submissions', Submission.fromJson)) s.id: s,
    };
    _nudged = {
      for (final MapEntry(:key, :value) in json.object('nudged').entries)
        key: DateTime.parse('$value'),
    };
    _photoFor = json.strOr('photoFor');
  });
}
