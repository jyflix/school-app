import '../models/models.dart';
import 'directory_store.dart';
import 'homework_news.dart';
import 'inbox_store.dart';
import 'store.dart';
import 'timetable_store.dart';

/// Where one student stands with one piece of homework.
enum HomeworkStatus { todo, overdue, submitted, returned }

class HomeworkStore extends SchoolStore {
  HomeworkStore(
    super.clock, {
    required this.directory,
    required this.inbox,
    required this.timetable,
    required List<Homework> homework,
    required List<Submission> submissions,
  }) : _homework = [...homework],
       _submissions = {for (final s in submissions) s.id: s} {
    inbox.holds = _holds;
  }

  final DirectoryStore directory;
  final InboxStore inbox;
  final TimetableStore timetable;
  late final _news = HomeworkNews(inbox);

  List<Homework> _homework;
  Map<String, Submission> _submissions;

  /// When each class was last nudged, by homework.
  Map<String, DateTime> _nudged = const {};

  /// The page someone has gone to take a photo for.
  String? _photoFor;

  /// Who has opened which page the way it is now, as `homework/student/person`.
  Set<String> _seen = const {};

  /// The day someone still has in mind while news of another is unread, by the
  /// same key.
  Map<String, DateTime> _inMind = const {};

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

  /// False for news about homework that is no longer the student's, because they
  /// are in another class now or have left the school.
  bool _holds(AppAlert news) {
    final link = news.link?.split(':') ?? const [];
    if (link.length < 2 || link.first != 'homework') return true;
    final [homeworkId, ...whose] = link.last.split('/');
    final student = directory.find(whose.firstOrNull ?? news.personId);
    if (student is! Student) return true;
    final homework = find(homeworkId);
    return homework != null && student.active && isFor(homework, student);
  }

  /// Whether work is with the teacher, or back from them.
  bool _sent(String homeworkId, String studentId) =>
      switch (submission(homeworkId, studentId)?.state) {
        null || SubmissionState.draft => false,
        SubmissionState.submitted || SubmissionState.returned => true,
      };

  /// Whose homework it is now: whoever set it or, once they have left, whoever
  /// teaches the class the subject. Null while nobody does. It then waits for
  /// the person who gets the lessons.
  ///
  /// It reads the directory and the timetable too, so watch those as well in a
  /// `build` that calls it.
  String? teacherOf(Homework homework) {
    bool here(String id) => directory.find(id)?.active ?? false;
    if (here(homework.teacherId)) return homework.teacherId;
    return timetable
        .teachersOf(homework.classId)
        .where((t) => t.subjectId == homework.subjectId && here(t.teacherId))
        .firstOrNull
        ?.teacherId;
  }

  /// Everything a teacher has set, or has from someone who left, newest first.
  List<Homework> forTeacher(String teacherId) =>
      _homework.where((h) => teacherOf(h) == teacherId).toList()
        ..sort((a, b) => b.setOn.compareTo(a.setOn));

  /// Who gave a page its marks.
  String markerOf(Submission work) =>
      work.markedBy ?? byId(work.homeworkId).teacherId;

  Submission? submission(String homeworkId, String studentId) =>
      _submissions['$homeworkId/$studentId'];

  /// Whether a student has put anything on the page yet.
  bool isStarted(String homeworkId, String studentId) {
    final work = submission(homeworkId, studentId);
    return work != null && (work.text.trim().isNotEmpty || work.photo != null);
  }

  /// Whether anyone has handed a homework in, even someone who has left since.
  bool isBegun(String homeworkId) => _submissions.values.any(
    (s) => s.homeworkId == homeworkId && s.state != SubmissionState.draft,
  );

  /// Whether someone has opened a student's page the way it is now.
  bool hasSeen(String homeworkId, String studentId, String personId) =>
      _seen.contains('$homeworkId/$studentId/$personId');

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

  /// Sets homework for a class, and tells the students.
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
    _news.assigned(homework, [
      for (final s in directory.studentsIn(classId)) s.id,
    ]);
    return homework;
  }

  /// Changes homework that is set. Once someone has handed it in, only the
  /// words can change and the day can only move further off, so that nobody has
  /// less time or fewer points than they worked for. A new day is news to those
  /// who know the old one. A corrected word is not.
  void change(
    String homeworkId, {
    required String title,
    required String brief,
    required DateTime dueOn,
    required int points,
    required int minutes,
  }) {
    final old = find(homeworkId);
    if (old == null) return;
    final begun = isBegun(homeworkId);
    final next = old.copyWith(
      title: title,
      brief: brief,
      dueOn: begun && dueOn.isBefore(old.dueOn) ? old.dueOn : dueOn,
      points: begun ? null : points,
      minutes: begun ? null : minutes,
    );
    commit(
      () => _homework = replaceWhere(
        _homework,
        (h) => h.id == homeworkId,
        (_) => next,
      ),
    );
    if (next.title != old.title) _news.renamed(next, old.title);
    if (!sameDay(next.dueOn, old.dueOn)) _tellDay(next, was: old.dueOn);
  }

  /// Tells those who know a homework about its new day, unless it is the one
  /// they have in mind. That is the day it [was] or, for someone who has not
  /// read about the last move yet, the day they knew until then.
  void _tellDay(Homework homework, {required DateTime was}) {
    final unaware = _news.withdrawDay(homework.id);
    final knowing = _knowing(homework, except: _yetToRead(homework));
    final inMind = {..._inMind};
    final told = <(Student, String)>[];
    for (final (student, person) in knowing) {
      final key = '${homework.id}/${student.id}/$person';
      final day = unaware.contains(person) ? inMind[key] ?? was : was;
      if (sameDay(day, homework.dueOn)) continue;
      inMind[key] = day;
      told.add((student, person));
    }
    commit(() => _inMind = inMind);
    _news.moved(homework, told);
  }

  /// Takes homework back, for as long as nobody has handed it in. Whoever knew
  /// of it hears that it is off.
  void takeBack(String homeworkId) {
    final homework = find(homeworkId);
    if (homework == null || isBegun(homeworkId)) return;
    final unread = _yetToRead(homework);
    final read = _news.withdraw(homeworkId);
    _news.takenBack(
      homework,
      _knowing(homework, except: unread.difference(read)),
    );
    bool belongs(String key) => key.startsWith('$homeworkId/');
    commit(() {
      _homework = _homework.where((h) => h.id != homeworkId).toList();
      _submissions = {..._submissions}..removeWhere((id, _) => belongs(id));
      _seen = {..._seen}..removeWhere(belongs);
      _inMind = {..._inMind}..removeWhere((key, _) => belongs(key));
      _nudged = {..._nudged}..remove(homeworkId);
      if (belongs(_photoFor ?? '')) _photoFor = null;
    });
  }

  /// Students who have not read yet that a homework was set. To them it is all
  /// still new.
  Set<String> _yetToRead(Homework homework) => {
    for (final s in studentsFor(homework))
      if (_news.isUnread(homework, s.id)) s.id,
  };

  /// Everyone who knows a homework that still has to be handed in: students,
  /// and parents who have opened it. Each comes with the student it is about.
  List<(Student, String)> _knowing(
    Homework homework, {
    required Set<String> except,
  }) => [
    for (final s in studentsFor(homework))
      if (!_sent(homework.id, s.id)) ...[
        if (!except.contains(s.id)) (s, s.id),
        for (final id in s.guardianIds)
          if (hasSeen(homework.id, s.id, id)) (s, id),
      ],
  ];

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
    _news.handedIn(
      homework,
      directory.student(studentId),
      teacher: teacherOf(homework),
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
      markedBy: teacherOf(homework),
    );
    commit(() {
      _submissions = {..._submissions, next.id: next};
      _seen = _seen.where((key) => !key.startsWith('${next.id}/')).toSet();
    });
    _news.marked(homework, next, directory.student(studentId), again: again);
  }

  /// Remembers that someone has opened a student's page the way it is now.
  void markSeen(String homeworkId, String studentId, String personId) {
    if (hasSeen(homeworkId, studentId, personId)) return;
    commit(() => _seen = {..._seen, '$homeworkId/$studentId/$personId'});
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
    _news.remind(homework, waiting);
    return waiting.length;
  }

  @override
  String get key => 'homework';

  @override
  Json toJson() => {
    'homework': [for (final h in _homework) h.toJson()],
    'submissions': [for (final s in _submissions.values) s.toJson()],
    'nudged': _dates(_nudged),
    'photoFor': _photoFor,
    'seen': [..._seen],
    'inMind': _dates(_inMind),
  };

  static Json _dates(Map<String, DateTime> dates) =>
      dates.map((key, at) => MapEntry(key, at.toIso8601String()));

  @override
  void restore(Json json) => commit(() {
    Map<String, DateTime> dates(String name) => {
      for (final MapEntry(:key, :value) in json.object(name).entries)
        key: DateTime.parse('$value'),
    };
    _homework = json.list('homework', Homework.fromJson);
    _submissions = {
      for (final s in json.list('submissions', Submission.fromJson)) s.id: s,
    };
    _nudged = dates('nudged');
    _photoFor = json.strOr('photoFor');
    _seen = {...json.strings('seen')};
    _inMind = dates('inMind');
  });
}
