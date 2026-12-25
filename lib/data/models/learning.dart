import 'json.dart';

final class QuizQuestion {
  const QuizQuestion({
    required this.prompt,
    required this.options,
    required this.answer,
    this.why = '',
  });

  final String prompt;
  final List<String> options;

  /// Index into [options].
  final int answer;

  /// One line shown after answering.
  final String why;

  Json toJson() => {
    'prompt': prompt,
    'options': options,
    'answer': answer,
    'why': why,
  };

  factory QuizQuestion.fromJson(Json j) => QuizQuestion(
    prompt: j.str('prompt'),
    options: j.strings('options'),
    answer: j.integer('answer'),
    why: j.str('why'),
  );
}

final class Quiz {
  const Quiz({
    required this.id,
    required this.title,
    required this.subjectId,
    required this.classId,
    required this.teacherId,
    required this.questions,
    required this.openedOn,
    this.secondsPerQuestion = 30,
  });

  final String id;
  final String title;
  final String subjectId;
  final String classId;
  final String teacherId;
  final List<QuizQuestion> questions;
  final DateTime openedOn;
  final int secondsPerQuestion;

  Json toJson() => {
    'id': id,
    'title': title,
    'subjectId': subjectId,
    'classId': classId,
    'teacherId': teacherId,
    'questions': [for (final q in questions) q.toJson()],
    'openedOn': openedOn.toIso8601String(),
    'secondsPerQuestion': secondsPerQuestion,
  };

  factory Quiz.fromJson(Json j) => Quiz(
    id: j.str('id'),
    title: j.str('title'),
    subjectId: j.str('subjectId'),
    classId: j.str('classId'),
    teacherId: j.str('teacherId'),
    questions: j.list('questions', QuizQuestion.fromJson),
    openedOn: j.date('openedOn'),
    secondsPerQuestion: j.integer('secondsPerQuestion'),
  );
}

final class QuizAttempt {
  const QuizAttempt({
    required this.quizId,
    required this.studentId,
    required this.answers,
    required this.correct,
    required this.finishedAt,
  });

  final String quizId;
  final String studentId;

  /// Chosen option per question; -1 when time ran out.
  final List<int> answers;
  final int correct;
  final DateTime finishedAt;

  Json toJson() => {
    'quizId': quizId,
    'studentId': studentId,
    'answers': answers,
    'correct': correct,
    'finishedAt': finishedAt.toIso8601String(),
  };

  factory QuizAttempt.fromJson(Json j) => QuizAttempt(
    quizId: j.str('quizId'),
    studentId: j.str('studentId'),
    answers: [
      for (final a in (j['answers'] as List<Object?>?) ?? const [])
        (a! as num).toInt(),
    ],
    correct: j.integer('correct'),
    finishedAt: j.date('finishedAt'),
  );
}

final class FlashCard {
  const FlashCard(this.front, this.back);
  final String front;
  final String back;

  Json toJson() => {'front': front, 'back': back};
  factory FlashCard.fromJson(Json j) =>
      FlashCard(j.str('front'), j.str('back'));
}

final class FlashDeck {
  const FlashDeck({
    required this.id,
    required this.title,
    required this.subjectId,
    required this.grade,
    required this.cards,
  });

  final String id;
  final String title;
  final String subjectId;
  final int grade;
  final List<FlashCard> cards;

  Json toJson() => {
    'id': id,
    'title': title,
    'subjectId': subjectId,
    'grade': grade,
    'cards': [for (final c in cards) c.toJson()],
  };

  factory FlashDeck.fromJson(Json j) => FlashDeck(
    id: j.str('id'),
    title: j.str('title'),
    subjectId: j.str('subjectId'),
    grade: j.integer('grade'),
    cards: j.list('cards', FlashCard.fromJson),
  );
}

/// A short reading note attached to a subject.
final class StudyNote {
  const StudyNote({
    required this.id,
    required this.title,
    required this.subjectId,
    required this.grade,
    required this.minutes,
    required this.paragraphs,
    required this.keyPoints,
  });

  final String id;
  final String title;
  final String subjectId;
  final int grade;
  final int minutes;
  final List<String> paragraphs;
  final List<String> keyPoints;

  Json toJson() => {
    'id': id,
    'title': title,
    'subjectId': subjectId,
    'grade': grade,
    'minutes': minutes,
    'paragraphs': paragraphs,
    'keyPoints': keyPoints,
  };

  factory StudyNote.fromJson(Json j) => StudyNote(
    id: j.str('id'),
    title: j.str('title'),
    subjectId: j.str('subjectId'),
    grade: j.integer('grade'),
    minutes: j.integer('minutes'),
    paragraphs: j.strings('paragraphs'),
    keyPoints: j.strings('keyPoints'),
  );
}

enum UnitStatus { upcoming, teaching, done }

/// One unit of a class's syllabus, tracked by its teacher.
final class SyllabusUnit {
  const SyllabusUnit({
    required this.id,
    required this.classId,
    required this.subjectId,
    required this.order,
    required this.title,
    required this.topics,
    required this.doneTopics,
  });

  final String id;
  final String classId;
  final String subjectId;
  final int order;
  final String title;
  final List<String> topics;

  /// How many of [topics], in order, have been taught.
  final int doneTopics;

  double get progress => topics.isEmpty ? 0 : doneTopics / topics.length;
  UnitStatus get status => switch (doneTopics) {
    0 => UnitStatus.upcoming,
    final n when n >= topics.length => UnitStatus.done,
    _ => UnitStatus.teaching,
  };

  SyllabusUnit copyWith({int? doneTopics}) => SyllabusUnit(
    id: id,
    classId: classId,
    subjectId: subjectId,
    order: order,
    title: title,
    topics: topics,
    doneTopics: (doneTopics ?? this.doneTopics).clamp(0, topics.length),
  );

  Json toJson() => {
    'id': id,
    'classId': classId,
    'subjectId': subjectId,
    'order': order,
    'title': title,
    'topics': topics,
    'doneTopics': doneTopics,
  };

  factory SyllabusUnit.fromJson(Json j) => SyllabusUnit(
    id: j.str('id'),
    classId: j.str('classId'),
    subjectId: j.str('subjectId'),
    order: j.integer('order'),
    title: j.str('title'),
    topics: j.strings('topics'),
    doneTopics: j.integer('doneTopics'),
  );
}

/// A question a student asked a teacher outside class.
final class Doubt {
  const Doubt({
    required this.id,
    required this.studentId,
    required this.teacherId,
    required this.subjectId,
    required this.question,
    required this.askedAt,
    this.answer,
    this.answeredAt,
    this.helped = false,
  });

  final String id;
  final String studentId;
  final String teacherId;
  final String subjectId;
  final String question;
  final DateTime askedAt;
  final String? answer;
  final DateTime? answeredAt;

  /// Set by the student when the answer made sense.
  final bool helped;

  bool get isAnswered => answer != null;

  Doubt copyWith({
    String? teacherId,
    String? answer,
    DateTime? answeredAt,
    bool? helped,
  }) => Doubt(
    id: id,
    studentId: studentId,
    teacherId: teacherId ?? this.teacherId,
    subjectId: subjectId,
    question: question,
    askedAt: askedAt,
    answer: answer ?? this.answer,
    answeredAt: answeredAt ?? this.answeredAt,
    helped: helped ?? this.helped,
  );

  Json toJson() => {
    'id': id,
    'studentId': studentId,
    'teacherId': teacherId,
    'subjectId': subjectId,
    'question': question,
    'askedAt': askedAt.toIso8601String(),
    'answer': answer,
    'answeredAt': answeredAt?.toIso8601String(),
    'helped': helped,
  };

  factory Doubt.fromJson(Json j) => Doubt(
    id: j.str('id'),
    studentId: j.str('studentId'),
    teacherId: j.str('teacherId'),
    subjectId: j.str('subjectId'),
    question: j.str('question'),
    askedAt: j.date('askedAt'),
    answer: j.strOr('answer'),
    answeredAt: j.dateOr('answeredAt'),
    helped: j.flag('helped'),
  );
}

/// A private to-do in a student's planner.
final class PlannerTask {
  const PlannerTask({
    required this.id,
    required this.ownerId,
    required this.title,
    required this.due,
    this.done = false,
  });

  final String id;
  final String ownerId;
  final String title;
  final DateTime due;
  final bool done;

  PlannerTask copyWith({String? title, DateTime? due, bool? done}) =>
      PlannerTask(
        id: id,
        ownerId: ownerId,
        title: title ?? this.title,
        due: due ?? this.due,
        done: done ?? this.done,
      );

  Json toJson() => {
    'id': id,
    'ownerId': ownerId,
    'title': title,
    'due': due.toIso8601String(),
    'done': done,
  };

  factory PlannerTask.fromJson(Json j) => PlannerTask(
    id: j.str('id'),
    ownerId: j.str('ownerId'),
    title: j.str('title'),
    due: j.date('due'),
    done: j.flag('done'),
  );
}

/// A finished focus session.
final class FocusSession {
  const FocusSession({
    required this.studentId,
    required this.finishedAt,
    required this.minutes,
    this.subjectId,
  });

  final String studentId;
  final DateTime finishedAt;
  final int minutes;
  final String? subjectId;

  Json toJson() => {
    'studentId': studentId,
    'finishedAt': finishedAt.toIso8601String(),
    'minutes': minutes,
    'subjectId': subjectId,
  };

  factory FocusSession.fromJson(Json j) => FocusSession(
    studentId: j.str('studentId'),
    finishedAt: j.date('finishedAt'),
    minutes: j.integer('minutes'),
    subjectId: j.strOr('subjectId'),
  );
}

/// How a student said they felt, from 1 (stormy) to 5 (sunny).
final class MoodEntry {
  const MoodEntry({
    required this.studentId,
    required this.date,
    required this.level,
    this.note = '',
  });

  final String studentId;
  final DateTime date;
  final int level;
  final String note;

  Json toJson() => {
    'studentId': studentId,
    'date': date.toIso8601String(),
    'level': level,
    'note': note,
  };

  factory MoodEntry.fromJson(Json j) => MoodEntry(
    studentId: j.str('studentId'),
    date: j.date('date'),
    level: j.integer('level'),
    note: j.str('note'),
  );
}
