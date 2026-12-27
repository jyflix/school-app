import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../app/nav.dart';
import '../../core/core.dart';
import '../../data/data.dart';
import 'note_reader.dart';
import 'study_mark.dart';
import 'suggestion.dart';

/// Short reading notes, by subject. The one most worth reading now lies open at
/// the top; notes already read step back.
class NotesPage extends StatelessWidget {
  const NotesPage({super.key});

  @override
  Widget build(BuildContext context) {
    final me = context.watch<SessionStore>().focusStudent;
    final directory = context.read<DirectoryStore>();
    final learning = context.watch<LearningStore>();
    final notes = learning.notesFor(directory.classById(me.classId).grade);
    final next = noteToRead(
      me,
      learning: learning,
      exams: context.watch<ExamStore>(),
      directory: directory,
    );
    final unread = notes.where((n) => !learning.hasRead(n.id, me.id)).length;
    return PageFrame(
      title: Feature.notes.title,
      subtitle: notes.isEmpty
          ? null
          : unread == 0
          ? 'All ${notes.length} read'
          : '$unread of ${notes.length} still to read',
      children: [
        if (notes.isEmpty)
          const EmptyState(
            title: 'No notes yet',
            message:
                'Notes for your year show up here once your teachers add '
                'them.',
            moment: 1.25,
          ),
        if (next != null) _OpenPage(next),
        const SizedBox(height: 26),
        for (final subject in DirectoryStore.subjects)
          if (notes.where((n) => n.subjectId == subject.id).toList()
              case final own when own.isNotEmpty)
            _Group(subject, own, me),
      ],
    );
  }
}

/// The start of a note, on the page it is written on.
class _OpenPage extends StatelessWidget {
  const _OpenPage(this.note);

  final StudyNote note;

  @override
  Widget build(BuildContext context) {
    final p = context.colors;
    final type = context.type;
    final look = SubjectLook.of(note.subjectId);
    void open() => context.push(NotePage(note.id));
    return Pressable(
      onTap: open,
      label: 'Read ${note.title}, ${Fmt.minutes(note.minutes)}',
      excludeChildSemantics: true,
      child: CustomPaint(
        painter: _PagePainter(
          paper: p.surface,
          fold: Color.lerp(p.surface, look.color, .5)!,
        ),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 18, 20, 20),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Icon(look.icon, size: 20, fill: 1, color: look.color),
                  const SizedBox(width: 7),
                  Flexible(
                    child: Text(
                      '${DirectoryStore.subject(note.subjectId).name}, '
                      '${Fmt.minutes(note.minutes)}',
                      style: type.small,
                    ),
                  ),
                  const SizedBox(width: _PagePainter.corner),
                ],
              ),
              const SizedBox(height: 10),
              WholeWords(
                note.title,
                style: type.display.copyWith(fontSize: 27),
              ),
              const SizedBox(height: 8),
              Text(
                note.paragraphs.first,
                maxLines: 3,
                overflow: TextOverflow.ellipsis,
                style: type.body.copyWith(color: p.inkSoft),
              ),
              const SizedBox(height: 16),
              AppButton(
                'Read it',
                icon: Symbols.auto_stories_rounded,
                small: true,
                onPressed: open,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// A sheet with its top corner turned over.
class _PagePainter extends CustomPainter {
  const _PagePainter({required this.paper, required this.fold});

  final Color paper;
  final Color fold;

  static const corner = 40.0;

  @override
  void paint(Canvas canvas, Size size) {
    const r = Radius.circular(Corners.panel);
    final sheet = Path()
      ..addRRect(RRect.fromRectAndRadius(Offset.zero & size, r));
    final cut = Path()
      ..moveTo(size.width - corner, 0)
      ..lineTo(size.width, 0)
      ..lineTo(size.width, corner)
      ..close();
    canvas
      ..drawPath(
        Path.combine(PathOperation.difference, sheet, cut),
        Paint()..color = paper,
      )
      ..drawPath(
        Path()
          ..moveTo(size.width - corner, 0)
          ..lineTo(size.width - corner, corner - 11)
          ..arcToPoint(
            Offset(size.width - corner + 11, corner),
            radius: const Radius.circular(11),
            clockwise: false,
          )
          ..lineTo(size.width, corner)
          ..close(),
        Paint()..color = fold,
      );
  }

  @override
  bool shouldRepaint(_PagePainter old) =>
      old.paper != paper || old.fold != fold;
}

/// One subject's notes, hanging off its mark.
class _Group extends StatelessWidget {
  const _Group(this.subject, this.notes, this.me);

  final Subject subject;
  final List<StudyNote> notes;
  final Student me;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(bottom: 14),
    child: Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        ExcludeSemantics(child: SubjectMark(subject.id)),
        const SizedBox(width: 14),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Semantics(
                headingLevel: 2,
                child: Text(subject.name, style: context.type.small),
              ),
              Rows(children: [for (final n in notes) NoteLine(n, me)]),
            ],
          ),
        ),
      ],
    ),
  );
}

/// A note in a list: its name, how long it takes, and a tick once read.
class NoteLine extends StatelessWidget {
  const NoteLine(this.note, this.me, {super.key, this.marked = false});

  final StudyNote note;
  final Student me;

  /// Shows the page it is on, where nothing else says what this is.
  final bool marked;

  @override
  Widget build(BuildContext context) {
    final p = context.colors;
    final type = context.type;
    final read = context.select((LearningStore l) => l.hasRead(note.id, me.id));
    final title = Text(
      note.title,
      style: read
          ? type.row.copyWith(color: p.inkFaint, fontWeight: FontWeight.w400)
          : type.row,
    );
    final end = Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        if (read) ...[
          Icon(Symbols.check_rounded, size: 20, color: p.goodText),
          const SizedBox(width: 4),
          Text('Read', style: type.caption),
        ] else ...[
          Text(Fmt.minutes(note.minutes), style: type.small),
          const SizedBox(width: 4),
          Icon(Symbols.chevron_right_rounded, size: 22, color: p.inkFaint),
        ],
      ],
    );
    return Pressable(
      onTap: () => context.push(NotePage(note.id)),
      dip: .985,
      child: ConstrainedBox(
        constraints: const BoxConstraints(minHeight: 44),
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 10),
          child: Row(
            children: [
              if (marked) ...[
                StudyMark(StudyKind.note, note.subjectId, quiet: read),
                const SizedBox(width: 14),
              ],
              // Long words need the whole width in large text.
              if (context.cramped)
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [title, const SizedBox(height: 4), end],
                  ),
                )
              else ...[
                Expanded(child: title),
                const SizedBox(width: 12),
                end,
              ],
            ],
          ),
        ),
      ),
    );
  }
}
