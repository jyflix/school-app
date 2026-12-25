import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../app/nav.dart';
import '../../app/on_time.dart';
import '../../core/core.dart';
import '../../data/data.dart';
import 'bits.dart';
import 'paper_pile.dart';
import 'set_form.dart';

/// Everything a teacher has set, newest first, and how much of it is in.
class SetList extends StatefulWidget {
  const SetList({super.key});

  @override
  State<SetList> createState() => _SetListState();
}

class _SetListState extends State<SetList> {
  /// Set a moment ago, so it is picked out in the list.
  String? _fresh;

  Future<void> _setNew() async {
    final made = await context.push<Homework>(const SetForm());
    if (mounted && made != null) setState(() => _fresh = made.id);
  }

  @override
  Widget build(BuildContext context) {
    final store = context.watch<HomeworkStore>();
    final directory = context.watch<DirectoryStore>();
    context.watch<TimetableStore>();
    final me = context.watch<SessionStore>().me;
    watchMinute(context);
    final set = store.forTeacher(me.id);
    final waiting = store.toMark(me.id);
    // Homework comes along with the lessons of someone who has left.
    final setters = {
      if (set.any((h) => h.teacherId == me.id)) me.id,
      for (final h in set) h.teacherId,
    };
    return PageFrame(
      title: Feature.homework.title,
      subtitle: set.isEmpty
          ? null
          : '${Fmt.count(set.length, 'piece')} set for your classes',
      floating: FloatingAction(
        'Set homework',
        icon: Symbols.add_rounded,
        onTap: _setNew,
      ),
      children: [
        if (waiting.isEmpty)
          const SizedBox.shrink()
        else
          _Waiting(waiting.length),
        if (set.isEmpty)
          const EmptyState(
            title: 'Nothing set yet',
            message:
                'Homework you set shows up here, with who has handed it in.',
            moment: 1.25,
          )
        else
          for (final (i, by) in setters.indexed)
            Section(
              title: 'Set by ${by == me.id ? 'you' : directory.nameOf(by)}',
              top: i == 0 && waiting.isEmpty ? 8 : 26,
              child: Rows(
                indent: 58,
                children: [
                  for (final h in set)
                    if (h.teacherId == by)
                      _SetRow(h, key: ValueKey(h.id), fresh: h.id == _fresh),
                ],
              ),
            ),
      ],
    );
  }
}

/// The pile to mark, as a way over to it.
class _Waiting extends StatelessWidget {
  const _Waiting(this.count);

  final int count;

  @override
  Widget build(BuildContext context) {
    final type = context.type;
    return Panel(
      onTap: () => context.open(Feature.marking),
      padding: const EdgeInsets.fromLTRB(16, 14, 14, 14),
      child: Row(
        children: [
          ExcludeSemantics(child: PaperPile(count, size: 68)),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('$count', style: type.figure),
                Text('to mark', style: type.small),
              ],
            ),
          ),
          Icon(Symbols.chevron_right_rounded, color: context.colors.inkFaint),
        ],
      ),
    );
  }
}

class _SetRow extends StatelessWidget {
  const _SetRow(this.homework, {super.key, required this.fresh});

  final Homework homework;
  final bool fresh;

  @override
  Widget build(BuildContext context) {
    final p = context.colors;
    final type = context.type;
    final store = context.read<HomeworkStore>();
    final size = store.studentsFor(homework).length;
    final work = store.submissionsFor(homework.id);
    final waiting = work
        .where((s) => s.state == SubmissionState.submitted)
        .length;
    final due = homework.dueOn;
    final past = due.isBefore(context.fmt.now);
    final row = Padding(
      padding: const EdgeInsets.symmetric(vertical: 14),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          ClassPlate(homework.classId),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  homework.title,
                  style: type.row,
                  maxLines: 3,
                  overflow: TextOverflow.ellipsis,
                ),
                const SizedBox(height: 1),
                Text(
                  '${DirectoryStore.subject(homework.subjectId).name}, '
                  '${past ? 'was due' : 'due'} '
                  '${context.fmt.dayInline(due)}, '
                  '${unbroken(context.fmt.time(due))}',
                  style: type.small,
                ),
                const SizedBox(height: 10),
                ProgressLine(size == 0 ? 0 : work.length / size),
                const SizedBox(height: 7),
                Text(
                  [
                    '${work.length} of $size handed in',
                    if (waiting > 0)
                      unbroken('$waiting to mark')
                    else if (work.isNotEmpty)
                      'all marked',
                  ].join(', '),
                  style: type.caption,
                ),
              ],
            ),
          ),
          const SizedBox(width: 8),
          Padding(
            padding: const EdgeInsets.only(top: 11),
            child: Icon(
              Symbols.chevron_right_rounded,
              color: p.inkFaint,
              size: 22,
            ),
          ),
        ],
      ),
    );
    return Pressable(
      onTap: () => context.open(Feature.homework, arg: homework.id),
      dip: .985,
      // A wash of colour that fades once it has been noticed.
      child: fresh
          ? TweenAnimationBuilder<double>(
              tween: Tween(begin: 1, end: 0),
              duration: context.motion(const Duration(milliseconds: 2200)),
              curve: const Interval(.4, 1, curve: Curves.easeInOut),
              builder: (context, t, child) => CustomPaint(
                painter: _WashPainter(p.wash.withValues(alpha: t)),
                child: child,
              ),
              child: row,
            )
          : row,
    );
  }
}

/// Colour behind a row, reaching a little past both ends of it.
class _WashPainter extends CustomPainter {
  const _WashPainter(this.color);

  final Color color;

  @override
  void paint(Canvas canvas, Size size) => canvas.drawRRect(
    RRect.fromLTRBR(
      -10,
      4,
      size.width + 10,
      size.height - 4,
      const Radius.circular(Corners.tile),
    ),
    Paint()..color = color,
  );

  @override
  bool shouldRepaint(_WashPainter old) => old.color != color;
}
