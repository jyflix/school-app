import '../../core/core.dart';
import '../../data/data.dart';
import 'study_mark.dart';

/// One thing worth studying now, and why.
final class Suggestion {
  const Suggestion({
    required this.kind,
    required this.id,
    required this.subjectId,
    required this.title,
    required this.why,
    required this.action,
  });

  final StudyKind kind;

  /// The quiz, deck or note.
  final String id;
  final String subjectId;
  final String title;
  final String why;
  final String action;
}

/// The next exam a class has in a subject.
ExamPaper? nextPaper(ExamStore exams, String classId, String subjectId) =>
    exams.upcoming(classId).where((p) => p.subjectId == subjectId).firstOrNull;

/// `Science exam in 15 days`.
String examCountdown(ExamPaper paper, DateTime now) {
  final subject = DirectoryStore.subject(paper.subjectId).name;
  return switch (daysBetween(now, paper.startsAt)) {
    0 => '$subject exam today',
    1 => '$subject exam tomorrow',
    final days => '$subject exam in $days days',
  };
}

/// The unread note whose subject has the next exam. Null once those are read.
StudyNote? noteToRead(
  Student me, {
  required LearningStore learning,
  required ExamStore exams,
  required DirectoryStore directory,
}) {
  final grade = directory.classById(me.classId).grade;
  final unread = [
    for (final n in learning.notesFor(grade))
      if (!learning.hasRead(n.id, me.id)) n,
  ];
  for (final paper in exams.upcoming(me.classId)) {
    final note = unread
        .where((n) => n.subjectId == paper.subjectId)
        .firstOrNull;
    if (note != null) return note;
  }
  return unread.firstOrNull;
}

/// Picks what a student would gain most from now: a quiz they have not tried,
/// then a deck with cards still to learn, then a note for the next exam. Null
/// when all of that is done.
Suggestion? suggestFor(
  Student me, {
  required LearningStore learning,
  required ExamStore exams,
  required DirectoryStore directory,
  required DateTime now,
}) {
  final grade = directory.classById(me.classId).grade;
  String? exam(String subjectId) {
    final paper = nextPaper(exams, me.classId, subjectId);
    return paper == null ? null : examCountdown(paper, now);
  }

  final quiz = learning
      .quizzesFor(classId: me.classId)
      .where((q) => learning.bestAttempt(q.id, me.id) == null)
      .firstOrNull;
  if (quiz != null) {
    final minutes = (quiz.questions.length * quiz.secondsPerQuestion / 60)
        .ceil();
    return Suggestion(
      kind: StudyKind.quiz,
      id: quiz.id,
      subjectId: quiz.subjectId,
      title: quiz.title,
      why:
          'A new quiz from ${directory.nameOf(quiz.teacherId)}. '
          '${Fmt.count(quiz.questions.length, 'question')}, about '
          '${Fmt.minutes(minutes)}.',
      action: 'Try the quiz',
    );
  }

  final decks = [
    for (final d in learning.decksFor(grade))
      if (learning.knownCards(d.id, me.id).length < d.cards.length) d,
  ];
  if (decks.isNotEmpty) {
    final papers = exams.upcoming(me.classId);
    int soon(FlashDeck d) {
      final i = papers.indexWhere((p) => p.subjectId == d.subjectId);
      return i < 0 ? papers.length : i;
    }

    decks.sort((a, b) => soon(a).compareTo(soon(b)));
    final deck = decks.first;
    final left = deck.cards.length - learning.knownCards(deck.id, me.id).length;
    final when = exam(deck.subjectId);
    return Suggestion(
      kind: StudyKind.cards,
      id: deck.id,
      subjectId: deck.subjectId,
      title: deck.title,
      why:
          '${Fmt.count(left, 'card')} still to learn.'
          '${when == null ? '' : ' $when.'}',
      action: 'Practise the cards',
    );
  }

  final note = noteToRead(
    me,
    learning: learning,
    exams: exams,
    directory: directory,
  );
  if (note == null) return null;
  final when = exam(note.subjectId);
  return Suggestion(
    kind: StudyKind.note,
    id: note.id,
    subjectId: note.subjectId,
    title: note.title,
    why:
        '${Fmt.minutes(note.minutes)} to read.'
        '${when == null ? '' : ' $when.'}',
    action: 'Read the note',
  );
}
