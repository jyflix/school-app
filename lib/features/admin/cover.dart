import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../app/nav.dart';
import '../../core/core.dart';
import '../../data/data.dart';
import 'cover_card.dart';
import 'cover_plan.dart';
import 'lesson_sheet.dart';

/// Lessons whose teacher is away. The principal finds someone for each; a
/// teacher sees what they are taking and who is taking theirs.
class CoverPage extends StatelessWidget {
  const CoverPage({super.key});

  @override
  Widget build(BuildContext context) =>
      context.watch<SessionStore>().role == Role.admin
      ? const _FindCover()
      : const _MyCover();
}

class _FindCover extends StatefulWidget {
  const _FindCover();

  @override
  State<_FindCover> createState() => _FindCoverState();
}

class _FindCoverState extends State<_FindCover> {
  /// Cards that were open during this visit. They stay where they are once
  /// someone is found, so nothing jumps away from under the finger.
  final _kept = <String>{};

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    // Lessons drop off the list as they end.
    context.watch<SchoolClock>();
    _kept.addAll([
      for (final c in coversOpen(context.watch<TimetableStore>())) c.id,
    ]);
  }

  void _fillAll(List<Cover> open) {
    final timetable = context.read<TimetableStore>();
    final all = [for (final c in open) c.id];
    timetable.assignCovers(
      all,
      (c) => candidatesFor(timetable, c).firstOrNull?.teacher.id,
    );
    final left = coversOpen(timetable).length;
    left == 0 ? Haptic.success(context) : Haptic.warn(context);
    Toast.show(
      context,
      left == 0
          ? 'The teachers are told'
          : 'Nobody is free for ${Fmt.count(left, 'lesson')}',
      icon: left == 0
          ? Symbols.check_circle_rounded
          : Symbols.person_off_rounded,
      action: 'Undo',
      onAction: () => timetable.assignCovers(all, (_) => null),
    );
  }

  @override
  Widget build(BuildContext context) {
    final type = context.type;
    final timetable = context.watch<TimetableStore>();
    final ahead = coversAhead(timetable);
    final open = coversOpen(timetable);
    final cards = [
      for (final c in ahead)
        if (_kept.contains(c.id)) c,
    ];
    final rest = [
      for (final c in ahead)
        if (!_kept.contains(c.id)) c,
    ];
    final next = open.firstOrNull;

    return PageFrame(
      title: 'Cover lessons',
      children: [
        MergeSemantics(
          child: Row(
            children: [
              Odometer('${open.length}', style: type.figure),
              const SizedBox(width: 14),
              Expanded(
                child: Swap(
                  value: open.length,
                  child: SizedBox(
                    width: double.infinity,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(switch (open.length) {
                          0 => 'Every lesson has a teacher',
                          1 => 'lesson has no teacher',
                          _ => 'lessons have no teacher',
                        }, style: type.heading),
                        Text(
                          next == null
                              ? 'Lessons show up here when someone is away.'
                              : 'The next is '
                                    '${coverTime(context, next, inline: true)}.',
                          style: type.small,
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
        Unfold(
          open: open.length > 1,
          child: Padding(
            padding: const EdgeInsets.only(top: 16),
            child: AppButton(
              'Fill all ${open.length} with the first choice',
              kind: ButtonKind.soft,
              icon: Symbols.bolt_rounded,
              wide: true,
              onPressed: open.length > 1 ? () => _fillAll(open) : null,
            ),
          ),
        ),
        for (final c in cards)
          Padding(
            key: ValueKey(c.id),
            padding: const EdgeInsets.only(top: 18),
            child: CoverCard(c),
          ),
        if (rest.isNotEmpty)
          Section(
            title: 'Already covered',
            child: Rows(
              indent: 58,
              children: [
                for (final c in rest)
                  CoverCard(c, key: ValueKey(c.id), quiet: true),
              ],
            ),
          ),
      ],
    );
  }
}

/// A teacher's own cover: what they are taking, and who is taking theirs.
class _MyCover extends StatelessWidget {
  const _MyCover();

  @override
  Widget build(BuildContext context) {
    final me = context.watch<SessionStore>().me;
    final timetable = context.watch<TimetableStore>();
    final directory = context.watch<DirectoryStore>();
    final clock = context.watch<SchoolClock>();
    final ahead = coversAhead(timetable);
    final taking = ahead.where((c) => c.coverTeacherId == me.id).toList();
    final given = ahead.where((c) => c.absentTeacherId == me.id).toList();
    final week = schoolWeek(clock.today);
    final done = [
      for (final c in timetable.covers)
        if (c.coverTeacherId == me.id &&
            !c.date.isBefore(week.first) &&
            !ahead.contains(c) &&
            lessonOf(timetable, c) != null)
          c,
    ]..sort(bySlot);

    Widget row(Cover c, String detail) => RowTile(
      leading: SubjectMark(lessonOf(timetable, c)!.subjectId),
      title: coverName(timetable, c),
      subtitle:
          '${coverTime(context, c)}, ${lessonOf(timetable, c)!.room}\n$detail',
      onTap: () => showLessonSheet(
        context,
        DayLesson(
          period: TimetableStore.periodForSlot(c.slot),
          lesson: lessonOf(timetable, c)!,
          cover: c,
        ),
        c.date,
      ),
    );

    return PageFrame(
      title: 'Cover lessons',
      children: [
        if (taking.isEmpty && given.isEmpty && done.isEmpty)
          EmptyState(
            title: 'Nothing to cover',
            message:
                'When someone is away and you are asked to take their lesson, '
                'it shows up here.',
            action: 'See my timetable',
            onAction: () => context.open(Feature.timetable),
          )
        else ...[
          if (taking.isNotEmpty) ...[
            _Next(taking.first),
            if (taking.length > 1)
              Section(
                title: 'After that',
                child: Rows(
                  indent: 58,
                  children: [
                    for (final c in taking.skip(1))
                      row(c, 'For ${directory.nameOf(c.absentTeacherId)}'),
                  ],
                ),
              ),
          ] else
            Text(
              'You have no lessons to cover.',
              style: context.type.body.copyWith(color: context.colors.inkSoft),
            ),
          if (given.isNotEmpty)
            Section(
              title: 'Taken for you',
              child: Rows(
                indent: 58,
                children: [
                  for (final c in given)
                    row(
                      c,
                      c.isAssigned
                          ? '${directory.nameOf(c.coverTeacherId)} has it'
                          : 'No teacher yet',
                    ),
                ],
              ),
            ),
          if (done.isNotEmpty)
            Section(
              title: 'Covered this week',
              child: Rows(
                indent: 58,
                children: [
                  for (final c in done)
                    row(c, 'For ${directory.nameOf(c.absentTeacherId)}'),
                ],
              ),
            ),
        ],
      ],
    );
  }
}

/// The next lesson to cover, large enough to read on the way there.
class _Next extends StatelessWidget {
  const _Next(this.cover);

  final Cover cover;

  @override
  Widget build(BuildContext context) {
    final p = context.colors;
    final type = context.type;
    final fmt = context.fmt;
    final timetable = context.watch<TimetableStore>();
    final directory = context.watch<DirectoryStore>();
    final clock = context.watch<SchoolClock>();
    final lesson = lessonOf(timetable, cover)!;
    final period = TimetableStore.periodForSlot(cover.slot);
    final live =
        sameDay(cover.date, clock.today) && period.contains(clock.minuteOfDay);
    final white = type.small.copyWith(color: Colors.white);
    return Panel(
      color: p.hill,
      onTap: () => showLessonSheet(
        context,
        DayLesson(period: period, lesson: lesson, cover: cover),
        cover.date,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  live
                      ? 'You are covering now'
                      : 'You are covering ${fmt.dayInline(cover.date)}',
                  style: white,
                ),
              ),
              if (live) const Tag('Now', tone: Tone.live),
            ],
          ),
          const SizedBox(height: 10),
          Text(
            coverName(timetable, cover),
            style: type.display.copyWith(color: Colors.white),
          ),
          const SizedBox(height: 6),
          Text(
            '${fmt.bell(period.start)} to ${fmt.minute(period.end)}, '
            '${lesson.room}',
            style: type.row.copyWith(color: Colors.white),
          ),
          const SizedBox(height: 2),
          Text('For ${directory.nameOf(cover.absentTeacherId)}', style: white),
        ],
      ),
    );
  }
}
