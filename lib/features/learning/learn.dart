import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../app/nav.dart';
import '../../core/core.dart';
import '../../data/data.dart';
import 'deck.dart';
import 'desk_tiles.dart';
import 'focus_week.dart';
import 'note_reader.dart';
import 'on_hill.dart';
import 'road_shape.dart';
import 'road_strip.dart';
import 'study_mark.dart';
import 'subject_page.dart';
import 'suggestion.dart';

/// The student's study desk: the one thing most worth doing now, then every
/// subject and how far the class has got in it.
class LearnPage extends StatelessWidget {
  const LearnPage({super.key});

  @override
  Widget build(BuildContext context) {
    final me = context.watch<SessionStore>().focusStudent;
    final learning = context.watch<LearningStore>();
    final suggestion = suggestFor(
      me,
      learning: learning,
      exams: context.watch<ExamStore>(),
      directory: context.watch<DirectoryStore>(),
      now: context.select((SchoolClock c) => c.today),
    );
    final subjects = [
      for (final s in DirectoryStore.subjects)
        if (learning.unitsFor(me.classId, s.id).isNotEmpty) s,
    ];
    return PageFrame(
      title: Feature.learn.title,
      children: [
        DoNow(suggestion),
        _Shelf(me),
        if (subjects.isNotEmpty)
          Section(
            title: 'Subjects',
            child: Rows(
              indent: 58,
              children: [for (final s in subjects) _SubjectRow(s, me.classId)],
            ),
          ),
        const SizedBox(height: 30),
        DeskTiles(me),
        Section(title: 'This week', child: FocusWeek(me.id)),
      ],
    );
  }
}

/// The suggestion, with what it is about lying on the desk.
class DoNow extends StatelessWidget {
  const DoNow(this.suggestion, {super.key});

  /// Null when there is nothing left to suggest.
  final Suggestion? suggestion;

  @override
  Widget build(BuildContext context) {
    final p = context.colors;
    final type = context.type;
    final s = suggestion;
    final title = s?.title ?? 'All caught up';
    final why =
        s?.why ??
        'Nothing new to study right now. Use the time for homework or '
            'revision.';
    final large = MediaQuery.textScalerOf(context).scale(10) > 13;
    const white = Colors.white;
    void open() => switch (s?.kind) {
      StudyKind.quiz => context.open(Feature.quizzes, arg: s!.id),
      StudyKind.cards => context.push(DeckPage(s!.id)),
      StudyKind.note => context.push(NotePage(s!.id)),
      null => context.open(Feature.focus),
    };
    final heading = [
      if (s != null)
        Text(
          DirectoryStore.subject(s.subjectId).name,
          style: type.label.copyWith(color: white, fontSize: 15),
        ),
      const SizedBox(height: 3),
      Text(title, style: type.display.copyWith(color: white, fontSize: 28)),
      const SizedBox(height: 7),
    ];
    final rest = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(why, style: type.small.copyWith(color: white, fontSize: 15)),
        const SizedBox(height: 18),
        HillButton(s?.action ?? 'Start the focus timer', onTap: open),
      ],
    );
    return ClipRRect(
      borderRadius: BorderRadius.circular(Corners.panel),
      child: ColoredBox(
        color: p.hill,
        child: CustomPaint(
          painter: _DeskPainter(p),
          child: SwapBlock(
            value: s?.id,
            child: Stack(
              children: [
                if (s != null && !large)
                  Positioned(
                    right: -20,
                    bottom: -26,
                    child: _Laid(
                      child: StudyMark(
                        s.kind,
                        s.subjectId,
                        size: 158,
                        onHill: true,
                      ),
                    ),
                  ),
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.fromLTRB(20, 18, 20, 20),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      ...heading,
                      // Only this part has the drawing beside it.
                      Padding(
                        padding: EdgeInsets.only(
                          right: s != null && !large ? 112 : 0,
                        ),
                        child: rest,
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// Slides its child onto the desk and lets it settle at an angle.
class _Laid extends StatelessWidget {
  const _Laid({required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) => TweenAnimationBuilder<double>(
    tween: Tween(begin: 0, end: 1),
    duration: context.motion(const Duration(milliseconds: 900)),
    curve: const Interval(.25, 1, curve: Motion.pop),
    child: child,
    builder: (context, t, child) => Transform.translate(
      offset: Offset(70 * (1 - t), 90 * (1 - t)),
      child: Transform.rotate(angle: -.16 + .5 * (1 - t), child: child),
    ),
  );
}

/// The light falling across the desk.
class _DeskPainter extends CustomPainter {
  const _DeskPainter(this.colors);

  final Palette colors;

  @override
  void paint(Canvas canvas, Size size) => canvas.drawPath(
    Path()
      ..moveTo(size.width * .52, size.height)
      ..quadraticBezierTo(
        size.width * .74,
        size.height * .34,
        size.width,
        size.height * .3,
      )
      ..lineTo(size.width, size.height)
      ..close(),
    Paint()..color = colors.hillShade,
  );

  @override
  bool shouldRepaint(_DeskPainter old) => old.colors != colors;
}

/// `3 to read`, or that all of it is done, or that there is none.
String _toDo(List<Object> all, int left, String what) => all.isEmpty
    ? 'None yet'
    : left == 0
    ? 'All done'
    : '$left to $what';

/// What there is to practise with, and how much of it is left.
class _Shelf extends StatelessWidget {
  const _Shelf(this.me);

  final Student me;

  @override
  Widget build(BuildContext context) {
    final learning = context.watch<LearningStore>();
    final grade = context.read<DirectoryStore>().classById(me.classId).grade;
    final quizzes = learning.quizzesFor(classId: me.classId);
    final decks = learning.decksFor(grade);
    final notes = learning.notesFor(grade);
    int left(FlashDeck d) =>
        d.cards.length - learning.knownCards(d.id, me.id).length;

    final untried = quizzes.where(
      (q) => learning.bestAttempt(q.id, me.id) == null,
    );
    final unlearnt = decks.where((d) => left(d) > 0);
    final cards = unlearnt.fold(0, (n, d) => n + left(d));
    final unread = notes.where((n) => !learning.hasRead(n.id, me.id));

    // Each is drawn in the colour of the next one waiting.
    final piles = [
      (
        feature: Feature.quizzes,
        kind: StudyKind.quiz,
        subject: (untried.firstOrNull ?? quizzes.firstOrNull)?.subjectId,
        done: untried.isEmpty,
        line: _toDo(quizzes, untried.length, 'try'),
      ),
      (
        feature: Feature.flashcards,
        kind: StudyKind.cards,
        subject: (unlearnt.firstOrNull ?? decks.firstOrNull)?.subjectId,
        done: unlearnt.isEmpty,
        line: _toDo(decks, cards, 'learn'),
      ),
      (
        feature: Feature.notes,
        kind: StudyKind.note,
        subject: (unread.firstOrNull ?? notes.firstOrNull)?.subjectId,
        done: unread.isEmpty,
        line: _toDo(notes, unread.length, 'read'),
      ),
    ];

    if (MediaQuery.textScalerOf(context).scale(10) > 12.5) {
      return Padding(
        padding: const EdgeInsets.only(top: 10),
        child: Rows(
          indent: 60,
          children: [
            for (final pile in piles)
              RowTile(
                leading: StudyMark(
                  pile.kind,
                  pile.subject ?? 'math',
                  quiet: pile.done,
                ),
                title: pile.feature.title,
                subtitle: pile.line,
                onTap: () => context.open(pile.feature),
              ),
          ],
        ),
      );
    }
    return Padding(
      padding: const EdgeInsets.only(top: 18),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          for (final (i, pile) in piles.indexed)
            Expanded(
              child: Reveal(
                order: i + 2,
                child: Pressable(
                  onTap: () => context.open(pile.feature),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(vertical: 6),
                    child: Column(
                      children: [
                        StudyMark(
                          pile.kind,
                          pile.subject ?? 'math',
                          size: 56,
                          quiet: pile.done,
                        ),
                        const SizedBox(height: 9),
                        Text(
                          pile.feature.title,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: context.type.label.copyWith(fontSize: 15.5),
                        ),
                        const SizedBox(height: 1),
                        Text(
                          pile.line,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: context.type.small,
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

class _SubjectRow extends StatelessWidget {
  const _SubjectRow(this.subject, this.classId);

  final Subject subject;
  final String classId;

  @override
  Widget build(BuildContext context) {
    final learning = context.watch<LearningStore>();
    final type = context.type;
    final units = learning.unitsFor(classId, subject.id);
    final place = placeIn(units);
    final share = learning.syllabusProgress(classId, subject.id);
    final now = place.unit < units.length
        ? units[place.unit].title
        : 'The whole course is taught';
    return Pressable(
      onTap: () => context.push(SubjectPage(subject.id)),
      label: '${subject.name}, $now, ${Fmt.percent(share)} taught',
      excludeChildSemantics: true,
      dip: .985,
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 12),
        child: Row(
          children: [
            SubjectMark(subject.id),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.baseline,
                    textBaseline: TextBaseline.alphabetic,
                    children: [
                      Text(subject.name, style: type.row),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Text(
                          now,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          textAlign: TextAlign.end,
                          style: type.small,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 6),
                  RoadStrip(units),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
