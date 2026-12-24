import 'package:flutter/rendering.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../app/nav.dart';
import '../../core/core.dart';
import '../../data/data.dart';
import 'deck.dart';
import 'study_mark.dart';

/// One note to read. The line at the top fills as the end gets closer, and
/// getting there marks the note as read.
class NotePage extends StatefulWidget {
  const NotePage(this.noteId, {super.key});

  final String noteId;

  @override
  State<NotePage> createState() => _NotePageState();
}

class _NotePageState extends State<NotePage> {
  final _scroll = ScrollController();
  final _progress = ValueNotifier<double>(0);

  /// Marks where the note stops and what to do next begins.
  final _end = GlobalKey();

  /// Set when the whole note is on screen without scrolling. Then there is no
  /// end to reach, so the reader says when they are done.
  bool _fits = false;

  @override
  void initState() {
    super.initState();
    _scroll.addListener(_measure);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _measure();
    });
  }

  @override
  void dispose() {
    _scroll.dispose();
    _progress.dispose();
    super.dispose();
  }

  void _measure() {
    final end = _end.currentContext?.findRenderObject();
    if (end == null || !_scroll.hasClients) return;
    final reached = RenderAbstractViewport.of(end)
        .getOffsetToReveal(end, 1)
        .offset;
    final fits = reached <= 0;
    if (fits != _fits) setState(() => _fits = fits);
    if (fits) return;
    _progress.value = (_scroll.offset / reached).clamp(0, 1);
    if (_progress.value == 1) _markRead();
  }

  void _markRead() {
    final learning = context.read<LearningStore>();
    final me = context.read<SessionStore>().focusStudent;
    if (learning.hasRead(widget.noteId, me.id)) return;
    learning.markNoteRead(widget.noteId, me.id);
    _progress.value = 1;
    Haptic.success(context);
  }

  @override
  Widget build(BuildContext context) {
    final learning = context.watch<LearningStore>();
    final me = context.watch<SessionStore>().focusStudent;
    final note = learning.notes.where((n) => n.id == widget.noteId).firstOrNull;
    if (note == null) {
      return PageFrame(
        title: Feature.notes.title,
        children: const [
          EmptyState(
            title: 'This note is not here any more',
            message: 'Go back to see the notes you have.',
          ),
        ],
      );
    }
    final type = context.type;
    final read = learning.hasRead(note.id, me.id);
    // A little larger than the rest of the app, with room between the lines.
    final prose = type.body.copyWith(fontSize: 18, height: 1.62);
    return NotificationListener<ScrollMetricsNotification>(
      // Turning the phone or changing the text size moves the end.
      onNotification: (_) {
        _measure();
        return false;
      },
      child: PageFrame(
        title: note.title,
        subtitle:
            '${DirectoryStore.subject(note.subjectId).name}, '
            '${Fmt.minutes(note.minutes)} to read',
        controller: _scroll,
        pinnedHeight: 14,
        pinned: ValueListenableBuilder(
          valueListenable: _progress,
          builder: (context, value, _) => ReadingLine(value),
        ),
        children: [
          const SizedBox(height: 8),
          for (final (i, text) in note.paragraphs.indexed)
            Padding(
              padding: const EdgeInsets.only(bottom: 18),
              child: Text(
                text,
                style: i == 0 ? prose.copyWith(fontSize: 19.5) : prose,
              ),
            ),
          const SizedBox(height: 6),
          _KeyPoints(note.keyPoints),
          _Read(
            key: _end,
            read: read,
            onRead: _fits && !read ? _markRead : null,
          ),
          _TryNext(note, me),
        ],
      ),
    );
  }
}

/// A thin line that fills from the left.
class ReadingLine extends StatelessWidget {
  const ReadingLine(this.value, {super.key});

  final double value;

  @override
  Widget build(BuildContext context) {
    final p = context.colors;
    return Semantics(
      label: 'Read so far',
      value: Fmt.percent(value),
      child: CustomPaint(
        size: const Size(double.infinity, 4),
        painter: _ReadingPainter(value, p.accent, p.line),
      ),
    );
  }
}

class _ReadingPainter extends CustomPainter {
  const _ReadingPainter(this.value, this.color, this.track);

  final double value;
  final Color color;
  final Color track;

  @override
  void paint(Canvas canvas, Size size) {
    final r = Radius.circular(size.height / 2);
    RRect bar(double width) =>
        RRect.fromRectAndRadius(Rect.fromLTWH(0, 0, width, size.height), r);
    canvas.drawRRect(bar(size.width), Paint()..color = track);
    if (value > 0) {
      canvas.drawRRect(
        bar(size.height + (size.width - size.height) * value),
        Paint()..color = color,
      );
    }
  }

  @override
  bool shouldRepaint(_ReadingPainter old) =>
      old.value != value || old.color != color || old.track != track;
}

class _KeyPoints extends StatelessWidget {
  const _KeyPoints(this.points);

  final List<String> points;

  @override
  Widget build(BuildContext context) {
    final p = context.colors;
    final type = context.type;
    return Panel(
      color: p.wash,
      padding: const EdgeInsets.fromLTRB(18, 18, 18, 8),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('Remember', style: type.title),
          const SizedBox(height: 12),
          for (final (i, point) in points.indexed)
            Padding(
              padding: const EdgeInsets.only(bottom: 13),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  SizedBox(
                    width: MediaQuery.textScalerOf(context).scale(26),
                    child: Text(
                      '${i + 1}',
                      style: type.number.copyWith(
                        color: p.isDark ? p.ink : p.accent,
                        fontSize: 20,
                      ),
                    ),
                  ),
                  Expanded(child: Text(point, style: type.body)),
                ],
              ),
            ),
        ],
      ),
    );
  }
}

/// The end of the note, where a tick draws itself.
class _Read extends StatelessWidget {
  const _Read({super.key, required this.read, required this.onRead});

  final bool read;
  final VoidCallback? onRead;

  @override
  Widget build(BuildContext context) {
    final p = context.colors;
    return Padding(
      padding: const EdgeInsets.only(top: 20),
      child: ConstrainedBox(
        constraints: const BoxConstraints(minHeight: 44),
        child: onRead != null
            ? AppButton(
                'I have read this',
                kind: ButtonKind.soft,
                wide: true,
                onPressed: onRead,
              )
            : Row(
                children: [
                  AnimatedContainer(
                    duration: context.motion(Motion.base),
                    width: 36,
                    height: 36,
                    alignment: Alignment.center,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: read ? p.goodText : p.canvas,
                      border: Border.all(
                        width: 2,
                        color: read ? p.goodText : p.line,
                      ),
                    ),
                    child: DrawnTick(
                      done: read,
                      size: 26,
                      width: 3.4,
                      color: p.canvas,
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Text(
                      read ? 'You have read this note' : 'Nearly there',
                      style: context.type.row,
                    ),
                  ),
                ],
              ),
      ),
    );
  }
}

/// Cards or a quiz on the same subject, to make the note stick.
class _TryNext extends StatelessWidget {
  const _TryNext(this.note, this.me);

  final StudyNote note;
  final Student me;

  @override
  Widget build(BuildContext context) {
    final learning = context.watch<LearningStore>();
    final deck = learning
        .decksFor(note.grade, subjectId: note.subjectId)
        .firstOrNull;
    final quiz = learning
        .quizzesFor(classId: me.classId, subjectId: note.subjectId)
        .firstOrNull;
    final next = learning
        .notesFor(note.grade)
        .where((n) => n.id != note.id && !learning.hasRead(n.id, me.id))
        .firstOrNull;
    if (deck == null && quiz == null && next == null) {
      return const SizedBox.shrink();
    }
    final known = deck == null ? 0 : learning.knownCards(deck.id, me.id).length;
    final best = quiz == null ? null : learning.bestAttempt(quiz.id, me.id);
    return Section(
      title: deck == null && quiz == null ? 'Read next' : 'Now try it',
      child: Rows(
        indent: 60,
        children: [
          if (deck != null)
            RowTile(
              leading: StudyMark(StudyKind.cards, deck.subjectId),
              title: deck.title,
              subtitle: known == 0
                  ? Fmt.count(deck.cards.length, 'flashcard')
                  : 'You know $known of ${deck.cards.length} cards',
              onTap: () => context.push(DeckPage(deck.id)),
            ),
          if (quiz != null)
            RowTile(
              leading: StudyMark(StudyKind.quiz, quiz.subjectId),
              title: quiz.title,
              subtitle: best == null
                  ? 'Quiz, not tried yet'
                  : 'Quiz, best ${best.correct} of ${quiz.questions.length}',
              onTap: () => context.open(Feature.quizzes, arg: quiz.id),
            ),
          if (deck == null && quiz == null && next != null)
            RowTile(
              leading: StudyMark(StudyKind.note, next.subjectId),
              title: next.title,
              subtitle: Fmt.minutes(next.minutes),
              onTap: () => Navigator.pushReplacement(
                context,
                MaterialPageRoute<void>(builder: (_) => NotePage(next.id)),
              ),
            ),
        ],
      ),
    );
  }
}
