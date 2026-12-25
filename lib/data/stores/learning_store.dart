import '../models/models.dart';
import 'directory_store.dart';
import 'inbox_store.dart';
import 'store.dart';
import 'timetable_store.dart';

/// Quizzes, notes, flashcards, syllabus progress, questions to teachers, and a
/// student's own planner, focus sessions and mood.
class LearningStore extends SchoolStore {
  LearningStore(
    super.clock, {
    required this.directory,
    required this.inbox,
    required this.timetable,
    required List<Quiz> quizzes,
    required List<QuizAttempt> attempts,
    required this.decks,
    required this.notes,
    required List<SyllabusUnit> units,
    required List<Doubt> doubts,
    required List<PlannerTask> tasks,
    required List<FocusSession> focus,
    required List<MoodEntry> moods,
  }) : _quizzes = [...quizzes],
       _attempts = [...attempts],
       _units = [...units],
       _doubts = [...doubts],
       _tasks = [...tasks],
       _focus = [...focus],
       _moods = [...moods] {
    timetable.followers.add(_handOver);
  }

  final DirectoryStore directory;
  final InboxStore inbox;
  final TimetableStore timetable;

  final List<FlashDeck> decks;
  final List<StudyNote> notes;

  List<Quiz> _quizzes;
  List<QuizAttempt> _attempts;
  List<SyllabusUnit> _units;
  List<Doubt> _doubts;
  List<PlannerTask> _tasks;
  List<FocusSession> _focus;
  List<MoodEntry> _moods;

  /// `deckId/studentId` to the indexes of cards the student knows.
  Map<String, Set<int>> _known = {};

  /// `noteId/studentId` for notes a student has finished.
  Set<String> _read = {};

  // Quizzes ------------------------------------------------------------------

  Quiz quiz(String id) => _quizzes.firstWhere((q) => q.id == id);

  /// Newest first.
  List<Quiz> quizzesFor({
    String? classId,
    String? teacherId,
    String? subjectId,
  }) =>
      _quizzes
          .where(
            (q) =>
                (classId == null || q.classId == classId) &&
                (teacherId == null || q.teacherId == teacherId) &&
                (subjectId == null || q.subjectId == subjectId),
          )
          .toList()
        ..sort((a, b) => b.openedOn.compareTo(a.openedOn));

  List<QuizAttempt> attemptsFor(String quizId) =>
      _attempts.where((a) => a.quizId == quizId).toList()
        ..sort((a, b) => b.correct.compareTo(a.correct));

  /// A student's best attempt at a quiz.
  QuizAttempt? bestAttempt(String quizId, String studentId) =>
      attemptsFor(quizId).where((a) => a.studentId == studentId).firstOrNull;

  List<QuizAttempt> attemptsBy(String studentId) =>
      _attempts.where((a) => a.studentId == studentId).toList();

  void finishQuiz(String quizId, String studentId, List<int> answers) {
    final q = quiz(quizId);
    final again = bestAttempt(quizId, studentId) != null;
    var correct = 0;
    for (var i = 0; i < q.questions.length && i < answers.length; i++) {
      if (answers[i] == q.questions[i].answer) correct++;
    }
    commit(
      () => _attempts = [
        ..._attempts,
        QuizAttempt(
          quizId: quizId,
          studentId: studentId,
          answers: answers,
          correct: correct,
          finishedAt: now,
        ),
      ],
    );
    // The report shows the best try. Practising is not news each time.
    if (again) return;
    inbox.notify(
      [q.teacherId],
      kind: AlertKind.grade,
      title: '${directory.nameOf(studentId)} finished a quiz',
      body: '${q.title}: $correct out of ${q.questions.length}.',
      link: 'quizzes:$quizId',
    );
  }

  Quiz createQuiz({
    required String title,
    required String subjectId,
    required String classId,
    required String teacherId,
    required List<QuizQuestion> questions,
    int secondsPerQuestion = 30,
  }) {
    final q = Quiz(
      id: newId('quiz'),
      title: title,
      subjectId: subjectId,
      classId: classId,
      teacherId: teacherId,
      questions: questions,
      openedOn: now,
      secondsPerQuestion: secondsPerQuestion,
    );
    commit(() => _quizzes = [..._quizzes, q]);
    inbox.notify(
      [for (final s in directory.studentsIn(classId)) s.id],
      kind: AlertKind.homework,
      title: 'New quiz: $title',
      body:
          '${questions.length} questions in '
          '${DirectoryStore.subject(subjectId).name}.',
      link: 'quizzes:${q.id}',
    );
    return q;
  }

  // Notes and flashcards -----------------------------------------------------

  List<StudyNote> notesFor(int grade, {String? subjectId}) => notes
      .where(
        (n) =>
            n.grade == grade && (subjectId == null || n.subjectId == subjectId),
      )
      .toList();

  bool hasRead(String noteId, String studentId) =>
      _read.contains('$noteId/$studentId');

  void markNoteRead(String noteId, String studentId) =>
      commit(() => _read = {..._read, '$noteId/$studentId'});

  List<FlashDeck> decksFor(int grade, {String? subjectId}) => decks
      .where(
        (d) =>
            d.grade == grade && (subjectId == null || d.subjectId == subjectId),
      )
      .toList();

  Set<int> knownCards(String deckId, String studentId) =>
      _known['$deckId/$studentId'] ?? const {};

  void setKnown(
    String deckId,
    String studentId,
    int card, {
    required bool known,
  }) {
    final key = '$deckId/$studentId';
    final next = {...?_known[key]};
    known ? next.add(card) : next.remove(card);
    commit(() => _known = {..._known, key: next});
  }

  // Syllabus -----------------------------------------------------------------

  List<SyllabusUnit> unitsFor(String classId, String subjectId) =>
      _units
          .where((u) => u.classId == classId && u.subjectId == subjectId)
          .toList()
        ..sort((a, b) => a.order.compareTo(b.order));

  /// Share of a subject's topics taught so far.
  double syllabusProgress(String classId, String subjectId) {
    final units = unitsFor(classId, subjectId);
    final all = units.fold(0, (n, u) => n + u.topics.length);
    if (all == 0) return 0;
    return units.fold(0, (n, u) => n + u.doneTopics) / all;
  }

  void setTopicsDone(String unitId, int doneTopics) => commit(
    () => _units = replaceWhere(
      _units,
      (u) => u.id == unitId,
      (u) => u.copyWith(doneTopics: doneTopics),
    ),
  );

  // Questions to teachers ----------------------------------------------------

  /// Whether there is someone to read an answer. The open questions of a student
  /// who has left wait until they are back.
  bool _askerHere(Doubt d) => directory.student(d.studentId).active;

  /// Newest first; unanswered before answered. A teacher's are without the open
  /// ones of students who have left.
  List<Doubt> doubts({String? studentId, String? teacherId}) =>
      _doubts
          .where(
            (d) =>
                (studentId == null || d.studentId == studentId) &&
                (teacherId == null ||
                    d.teacherId == teacherId &&
                        (d.isAnswered || _askerHere(d))),
          )
          .toList()
        ..sort((a, b) {
          if (a.isAnswered != b.isAnswered) return a.isAnswered ? 1 : -1;
          return b.askedAt.compareTo(a.askedAt);
        });

  /// Answers that were begun and not sent, by question. Kept until the app
  /// closes.
  final answerDrafts = <String, String>{};

  Doubt? doubt(String id) => _doubts.where((d) => d.id == id).firstOrNull;

  void ask({
    required String studentId,
    required String teacherId,
    required String subjectId,
    required String question,
  }) {
    final d = Doubt(
      id: newId('ask'),
      studentId: studentId,
      teacherId: teacherId,
      subjectId: subjectId,
      question: question,
      askedAt: now,
    );
    commit(() => _doubts = [d, ..._doubts]);
    _tellTeacher(d);
  }

  void _tellTeacher(Doubt d) => inbox.notify(
    [d.teacherId],
    kind: AlertKind.help,
    title: '${directory.nameOf(d.studentId)} has a question',
    body: d.question,
    link: 'questions:${d.id}',
  );

  /// Who answers a question: the teacher it went to or, once they have left,
  /// whoever has the lessons now.
  String _answersNow(Doubt d) {
    if (directory.person(d.teacherId).active) return d.teacherId;
    return timetable
            .teachersOf(directory.student(d.studentId).classId)
            .where((t) => t.subjectId == d.subjectId)
            .firstOrNull
            ?.teacherId ??
        d.teacherId;
  }

  /// Passes open questions on after a teacher has left.
  void _handOver() {
    final moved = [
      for (final d in _doubts)
        if (!d.isAnswered && _askerHere(d))
          if (_answersNow(d) case final id when id != d.teacherId)
            d.copyWith(teacherId: id),
    ];
    if (moved.isEmpty) return;
    commit(() {
      for (final d in moved) {
        _doubts = replaceWhere(_doubts, (x) => x.id == d.id, (_) => d);
        answerDrafts.remove(d.id);
      }
    });
    moved.forEach(_tellTeacher);
  }

  void answer(String doubtId, String text) {
    final d = _doubts.firstWhere((d) => d.id == doubtId);
    answerDrafts.remove(doubtId);
    commit(
      () => _doubts = replaceWhere(
        _doubts,
        (d) => d.id == doubtId,
        (d) => d.copyWith(answer: text, answeredAt: now),
      ),
    );
    inbox.notify(
      [d.studentId],
      kind: AlertKind.help,
      title: '${directory.nameOf(d.teacherId)} answered you',
      body: text,
      link: 'questions:$doubtId',
    );
  }

  void setHelped(String doubtId, {required bool helped}) => commit(
    () => _doubts = replaceWhere(
      _doubts,
      (d) => d.id == doubtId,
      (d) => d.copyWith(helped: helped),
    ),
  );

  // Planner ------------------------------------------------------------------

  List<PlannerTask> tasksFor(String ownerId) =>
      _tasks.where((t) => t.ownerId == ownerId).toList()..sort((a, b) {
        if (a.done != b.done) return a.done ? 1 : -1;
        return a.due.compareTo(b.due);
      });

  PlannerTask addTask(String ownerId, String title, DateTime due) {
    final task = PlannerTask(
      id: newId('task'),
      ownerId: ownerId,
      title: title,
      due: due,
    );
    commit(() => _tasks = [..._tasks, task]);
    return task;
  }

  void setTaskDone(String taskId, {required bool done}) => commit(
    () => _tasks = replaceWhere(
      _tasks,
      (t) => t.id == taskId,
      (t) => t.copyWith(done: done),
    ),
  );

  void removeTask(String taskId) =>
      commit(() => _tasks = _tasks.where((t) => t.id != taskId).toList());

  void restoreTask(PlannerTask task) {
    if (_tasks.any((t) => t.id == task.id)) return;
    commit(() => _tasks = [..._tasks, task]);
  }

  // Focus and mood -----------------------------------------------------------

  /// Newest first.
  List<FocusSession> focusFor(String studentId) =>
      _focus.where((f) => f.studentId == studentId).toList()
        ..sort((a, b) => b.finishedAt.compareTo(a.finishedAt));

  /// Minutes of focus [on] one day, or in all.
  int focusMinutes(String studentId, {DateTime? on}) =>
      focusFor(studentId)
          .where((f) => on == null || sameDay(f.finishedAt, on))
          .fold(0, (sum, f) => sum + f.minutes);

  /// Keeps a session that ended at [finishedAt], which is earlier than now when
  /// the time ran out with the app closed.
  void logFocus(
    String studentId,
    int minutes, {
    required DateTime finishedAt,
    String? subjectId,
  }) => commit(
    () => _focus = [
      ..._focus,
      FocusSession(
        studentId: studentId,
        finishedAt: finishedAt,
        minutes: minutes,
        subjectId: subjectId,
      ),
    ],
  );

  /// Newest first.
  List<MoodEntry> moodsFor(String studentId) =>
      _moods.where((m) => m.studentId == studentId).toList()
        ..sort((a, b) => b.date.compareTo(a.date));

  MoodEntry? moodOn(String studentId, DateTime date) => _moods
      .where((m) => m.studentId == studentId && sameDay(m.date, date))
      .firstOrNull;

  /// Saves today's mood, replacing an earlier one from the same day. What was
  /// written about the day stays unless there is a new [note].
  void logMood(String studentId, int level, {String? note}) {
    final earlier = moodOn(studentId, clock.today);
    commit(
      () => _moods = [
        ..._moods.where((m) => m != earlier),
        MoodEntry(
          studentId: studentId,
          date: now,
          level: level,
          note: note ?? earlier?.note ?? '',
        ),
      ],
    );
  }

  @override
  String get key => 'learning';

  @override
  Json toJson() => {
    'quizzes': [for (final q in _quizzes) q.toJson()],
    'attempts': [for (final a in _attempts) a.toJson()],
    'units': [for (final u in _units) u.toJson()],
    'doubts': [for (final d in _doubts) d.toJson()],
    'tasks': [for (final t in _tasks) t.toJson()],
    'focus': [for (final f in _focus) f.toJson()],
    'moods': [for (final m in _moods) m.toJson()],
    'known': {for (final e in _known.entries) e.key: e.value.toList()},
    'read': _read.toList(),
  };

  @override
  void restore(Json json) => commit(() {
    _quizzes = json.list('quizzes', Quiz.fromJson);
    _attempts = json.list('attempts', QuizAttempt.fromJson);
    _units = json.list('units', SyllabusUnit.fromJson);
    _doubts = json.list('doubts', Doubt.fromJson);
    _tasks = json.list('tasks', PlannerTask.fromJson);
    _focus = json.list('focus', FocusSession.fromJson);
    _moods = json.list('moods', MoodEntry.fromJson);
    _known = {
      for (final e in json.object('known').entries)
        e.key: {for (final i in e.value! as List) (i as num).toInt()},
    };
    _read = json.strings('read').toSet();
  });
}
