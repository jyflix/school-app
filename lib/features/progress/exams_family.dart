import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../app/child_switch.dart';
import '../../app/nav.dart';
import '../../core/core.dart';
import '../../data/data.dart';
import 'exam_facts.dart';
import 'exam_path.dart';
import 'fit.dart';

/// Exams for a student, or for the child a parent has picked. News about some
/// classes opens on a child in one of them.
class FamilyExams extends StatelessWidget {
  const FamilyExams({super.key, this.classIds});

  final List<String>? classIds;

  @override
  Widget build(BuildContext context) => StudentScope(
    where: classIds == null ? null : (c) => classIds!.contains(c.classId),
    title: Feature.exams.title,
    otherwise: (context) =>
        _page(context, context.watch<SessionStore>().focusStudent),
    builder: _page,
  );

  Widget _page(BuildContext context, Student student) {
    final store = context.watch<ExamStore>();
    // Follows the minute, so a paper that has begun stops being "next".
    context.select((SchoolClock c) => c.minuteOfDay);
    final now = context.fmt.now;
    final today = dayOf(now);
    final papers = store.papers(classId: student.classId);
    final running = papers
        .where((p) => !p.startsAt.isAfter(now) && _end(p).isAfter(now))
        .firstOrNull;
    final coming = store.upcoming(student.classId);
    final sat = {
      for (final p in papers)
        if (p.startsAt.isBefore(now)) p.examId,
    };
    final waiting = [
      for (final e in store.exams.reversed)
        if (!e.published && e.isOver(today) && sat.contains(e.id)) e,
    ];
    final results = [
      for (final e in store.published.reversed)
        if (sat.contains(e.id) || store.overall(student.id, e.id) != null) e,
    ];
    return PageFrame(
      title: Feature.exams.title,
      children: slideToChild(student, [
        const ChildSwitch(),
        if (running != null)
          _Countdown(
            key: ValueKey(student.id),
            next: running,
            papers: [running, ...coming],
            now: now,
          )
        else if (coming.isNotEmpty)
          _Countdown(
            key: ValueKey(student.id),
            next: coming.first,
            papers: coming,
            now: now,
          )
        else
          const EmptyState(
            title: 'No exams coming up',
            message: 'Dates show up here as soon as the school sets them.',
          ),
        for (final exam in store.exams)
          if (coming.where((p) => p.examId == exam.id).toList() case final list
              when list.isNotEmpty)
            Section(title: exam.name, child: _Timetable(list)),
        for (final exam in waiting)
          Section(
            title: exam.name,
            child: Row(
              children: [
                const IconMark(Symbols.hourglass_top_rounded, quiet: true),
                const SizedBox(width: 14),
                Expanded(
                  child: Text(
                    'All sat. The results are not out yet, and you will be '
                    'told when they are.',
                    style: context.type.small,
                  ),
                ),
              ],
            ),
          ),
        if (results.isNotEmpty)
          Section(
            title: 'Results',
            child: Rows(
              children: [
                for (final exam in results)
                  _Result(exam: exam, student: student),
              ],
            ),
          ),
      ]),
    );
  }
}

DateTime _end(ExamPaper p) => p.startsAt.add(Duration(minutes: p.minutes));

/// How long until the next paper, above the days still to go.
class _Countdown extends StatelessWidget {
  const _Countdown({
    super.key,
    required this.next,
    required this.papers,
    required this.now,
  });

  final ExamPaper next;
  final List<ExamPaper> papers;
  final DateTime now;

  @override
  Widget build(BuildContext context) {
    final type = context.type;
    final fmt = context.fmt;
    final subject = DirectoryStore.subject(next.subjectId).name;
    final days = daysBetween(now, next.startsAt);
    final live = !next.startsAt.isAfter(now);
    final when = live
        ? 'is on now'
        : switch (days) {
            0 => 'is today',
            1 => 'is tomorrow',
            _ => 'in $days days',
          };
    return Panel(
      padding: EdgeInsets.zero,
      color: context.colors.wash,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 20, 20, 0),
            child: MergeSemantics(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  if (live) ...[
                    const Tag('Now', tone: Tone.live),
                    const SizedBox(height: 8),
                  ],
                  Text(
                    '$subject $when',
                    style: type.display.copyWith(fontSize: 36),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    live
                        ? 'Ends at ${fmt.time(_end(next))}, ${next.room}'
                        : '${fmt.weekday(next.startsAt)}, '
                              '${glue(fmt.time(next.startsAt))}, '
                              '${glue(next.room)}',
                    style: type.small.copyWith(color: context.colors.ink),
                  ),
                  const SizedBox(height: 10),
                ],
              ),
            ),
          ),
          ExamPath(
            from: dayOf(now),
            flags: [
              for (final p in papers)
                if (daysBetween(next.startsAt, p.startsAt) < 45)
                  (date: dayOf(p.startsAt), subjectId: p.subjectId),
            ],
          ),
        ],
      ),
    );
  }
}

/// Papers day by day, with the date down the side.
class _Timetable extends StatelessWidget {
  const _Timetable(this.papers);

  final List<ExamPaper> papers;

  @override
  Widget build(BuildContext context) {
    final type = context.type;
    final fmt = context.fmt;
    final days = <DateTime, List<ExamPaper>>{};
    for (final p in papers) {
      days.putIfAbsent(dayOf(p.startsAt), () => []).add(p);
    }
    return Rows(
      children: [
        for (final MapEntry(key: date, value: list) in days.entries)
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              SizedBox(
                width: MediaQuery.textScalerOf(context).scale(46),
                child: Padding(
                  padding: const EdgeInsets.only(top: 14),
                  child: Semantics(
                    label: fmt.weekday(date),
                    excludeSemantics: true,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(fmt.dayName(date), style: type.caption),
                        Text(
                          '${date.day}',
                          style: type.number.copyWith(
                            fontSize: 24,
                            height: 1.1,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
              Expanded(
                child: Column(
                  children: [
                    for (final p in list) _Paper(p, key: ValueKey(p.id)),
                  ],
                ),
              ),
            ],
          ),
      ],
    );
  }
}

/// One paper. Tapping it unfolds what it covers.
class _Paper extends StatefulWidget {
  const _Paper(this.paper, {super.key});

  final ExamPaper paper;

  @override
  State<_Paper> createState() => _PaperState();
}

class _PaperState extends State<_Paper> {
  bool _open = false;

  @override
  Widget build(BuildContext context) {
    final p = context.colors;
    final type = context.type;
    final paper = widget.paper;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Pressable(
          onTap: () => setState(() => _open = !_open),
          dip: .985,
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 13),
            child: Row(
              children: [
                // The words matter more than the picture when room is short.
                if (!context.cramped) ...[
                  ExcludeSemantics(child: SubjectMark(paper.subjectId)),
                  const SizedBox(width: 14),
                ],
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        DirectoryStore.subject(paper.subjectId).name,
                        style: type.row,
                      ),
                      Text(
                        '${glue(context.fmt.time(paper.startsAt))}, '
                        '${glue(Fmt.minutes(paper.minutes))}, '
                        '${glue(paper.room)}',
                        style: type.small,
                      ),
                    ],
                  ),
                ),
                AnimatedRotation(
                  turns: _open ? .5 : 0,
                  duration: context.motion(Motion.base),
                  curve: Motion.enter,
                  child: Icon(Symbols.expand_more_rounded, color: p.inkFaint),
                ),
              ],
            ),
          ),
        ),
        Unfold(
          open: _open,
          child: Padding(
            padding: EdgeInsetsDirectional.only(
              start: context.cramped ? 0 : 58,
              bottom: 16,
            ),
            child: SizedBox(
              width: double.infinity,
              child: paper.topics.isEmpty
                  ? Text('No topics listed for this paper.', style: type.small)
                  : Wrap(
                      spacing: 6,
                      runSpacing: 6,
                      children: [for (final t in paper.topics) Tag(t)],
                    ),
            ),
          ),
        ),
      ],
    );
  }
}

class _Result extends StatelessWidget {
  const _Result({required this.exam, required this.student});

  final Exam exam;
  final Student student;

  @override
  Widget build(BuildContext context) {
    final store = context.watch<ExamStore>();
    final mine = store.overall(student.id, exam.id);
    return RowTile(
      title: exam.name,
      subtitle: mine == null
          ? 'No marks recorded'
          : 'Class average '
                '${store.averageBeside(student.id, exam.id)!.round()}%',
      trailing: mine == null
          ? null
          : Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  '${mine.round()}%',
                  style: context.type.number.copyWith(fontSize: 22),
                ),
                const SizedBox(width: 6),
                Icon(
                  Symbols.chevron_right_rounded,
                  size: 22,
                  color: context.colors.inkFaint,
                ),
              ],
            ),
      onTap: mine == null
          ? null
          : () => context.open(
              Feature.reportCard,
              arg: '${exam.id}/${student.id}',
            ),
    );
  }
}
