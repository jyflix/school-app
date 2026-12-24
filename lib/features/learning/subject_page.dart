import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../app/nav.dart';
import '../../core/core.dart';
import '../../data/data.dart';
import 'ask.dart';
import 'deck.dart';
import 'notes.dart';
import 'road_shape.dart';
import 'road_strip.dart';
import 'study_mark.dart';
import 'suggestion.dart';
import 'syllabus.dart';

/// Everything a student has for one subject: where the class is, and the notes,
/// cards and quizzes that go with it.
class SubjectPage extends StatelessWidget {
  const SubjectPage(this.subjectId, {super.key});

  final String subjectId;

  @override
  Widget build(BuildContext context) {
    final me = context.watch<SessionStore>().focusStudent;
    final directory = context.watch<DirectoryStore>();
    final learning = context.watch<LearningStore>();
    final grade = directory.classById(me.classId).grade;
    final subject = DirectoryStore.subject(subjectId);
    final units = learning.unitsFor(me.classId, subjectId);
    final notes = learning.notesFor(grade, subjectId: subjectId);
    final decks = learning.decksFor(grade, subjectId: subjectId);
    final quizzes = learning.quizzesFor(
      classId: me.classId,
      subjectId: subjectId,
    );
    final paper = nextPaper(context.watch<ExamStore>(), me.classId, subjectId);
    final teacher = context
        .watch<TimetableStore>()
        .teachersOf(me.classId)
        .where((t) => t.subjectId == subjectId)
        .firstOrNull;
    final name = teacher == null ? null : directory.nameOf(teacher.teacherId);

    return PageFrame(
      title: subject.name,
      subtitle: name == null ? null : 'With $name',
      bottom: name == null
          ? null
          : AppButton(
              'Ask $name a question',
              wide: true,
              kind: ButtonKind.soft,
              onPressed: () => context.push(AskPage(subjectId: subjectId)),
            ),
      children: [
        if (units.isNotEmpty) _Course(subjectId, units, paper),
        if (quizzes.isEmpty && decks.isEmpty && notes.isEmpty)
          const EmptyState(
            title: 'Nothing to practise yet',
            message:
                'Quizzes, cards and notes show up here when your teacher '
                'adds them.',
            compact: true,
          )
        else
          Section(
            title: 'Practise',
            child: Rows(
              indent: 60,
              children: [
                for (final q in quizzes) _QuizLine(q, me),
                for (final d in decks) _DeckLine(d, me),
              ],
            ),
          ),
        if (notes.isNotEmpty)
          Section(
            title: 'Notes',
            child: Rows(
              indent: 60,
              children: [for (final n in notes) NoteLine(n, me, marked: true)],
            ),
          ),
      ],
    );
  }
}

/// Where the class is in the course. Opens the whole road.
class _Course extends StatelessWidget {
  const _Course(this.subjectId, this.units, this.paper);

  final String subjectId;
  final List<SyllabusUnit> units;
  final ExamPaper? paper;

  @override
  Widget build(BuildContext context) {
    final type = context.type;
    final p = context.colors;
    final place = placeIn(units);
    final over = place.unit >= units.length;
    final paper = this.paper;
    return Panel(
      onTap: () => context.push(SyllabusPage(subjectId: subjectId)),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  over ? 'All taught' : 'Your class is on',
                  style: type.small,
                ),
              ),
              Icon(Symbols.chevron_right_rounded, color: p.inkFaint, size: 22),
            ],
          ),
          Text(
            over ? 'The whole course' : units[place.unit].title,
            style: type.display.copyWith(fontSize: 28),
          ),
          const SizedBox(height: 12),
          RoadStrip(units, height: 22),
          const SizedBox(height: 10),
          Text(
            paper == null
                ? 'Unit ${(place.unit + 1).clamp(1, units.length)} of '
                      '${units.length}'
                : '${examCountdown(paper, context.fmt.now)}, on '
                      '${context.fmt.weekday(paper.startsAt)}',
            style: type.small.copyWith(color: p.ink),
          ),
        ],
      ),
    );
  }
}

class _QuizLine extends StatelessWidget {
  const _QuizLine(this.quiz, this.me);

  final Quiz quiz;
  final Student me;

  @override
  Widget build(BuildContext context) {
    final best = context.watch<LearningStore>().bestAttempt(quiz.id, me.id);
    final count = quiz.questions.length;
    return RowTile(
      leading: StudyMark(StudyKind.quiz, quiz.subjectId),
      title: quiz.title,
      subtitle: best == null
          ? 'Quiz, ${Fmt.count(count, 'question')}'
          : 'Quiz, best ${best.correct} of $count',
      trailing: best == null ? const Tag('New', tone: Tone.accent) : null,
      onTap: () => context.open(Feature.quizzes, arg: quiz.id),
    );
  }
}

class _DeckLine extends StatelessWidget {
  const _DeckLine(this.deck, this.me);

  final FlashDeck deck;
  final Student me;

  @override
  Widget build(BuildContext context) {
    final known = context
        .watch<LearningStore>()
        .knownCards(deck.id, me.id)
        .length;
    return RowTile(
      leading: StudyMark(StudyKind.cards, deck.subjectId),
      title: deck.title,
      subtitle: known == 0
          ? 'Flashcards, ${deck.cards.length} to learn'
          : 'Flashcards, you know $known of ${deck.cards.length}',
      onTap: () => context.push(DeckPage(deck.id)),
    );
  }
}
