import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../core/core.dart';
import '../data/data.dart';
import 'today_frame.dart';

/// What a lesson looks like on the hill of a Today page.
///
/// [forTeacher] names the class; otherwise it names the teacher.
DayMoment lessonMoment(
  BuildContext context,
  List<DayLesson> day,
  int minute, {
  bool forTeacher = false,
  String? free,
  String? after,
}) {
  final fmt = context.fmt;
  final directory = context.read<DirectoryStore>();
  final now = context.read<SchoolClock>().minuteOfDay;
  final lesson = day.where((l) => l.period.contains(minute)).firstOrNull;
  if (lesson == null) {
    final period = TimetableStore.periodAt(minute);
    if (free != null && period?.kind == PeriodKind.lesson) {
      return DayMoment(
        title: free,
        detail: 'Until ${fmt.minute(period!.end)}',
        badge: '${period.end - minute} min left',
      );
    }
    return bellMoment(context, minute, after: after);
  }
  final subject = DirectoryStore.subject(lesson.lesson.subjectId).name;
  final who = forTeacher
      ? directory.classById(lesson.lesson.classId).label
      : lesson.needsCover
      ? 'cover to be arranged'
      : 'with ${directory.nameOf(lesson.teacherId)}';
  final live = minute == now;
  return DayMoment(
    eyebrow: live
        ? 'Now'
        : '${fmt.bell(lesson.period.start)} to '
              '${fmt.minute(lesson.period.end)}',
    title: forTeacher ? who : subject,
    detail: forTeacher
        ? '$subject, ${lesson.lesson.room}'
        : '${lesson.lesson.room} $who',
    badge: live ? '${lesson.period.end - minute} min left' : null,
    live: live,
  );
}

/// A day of lessons, top to bottom. The current one is marked, and the one under
/// the sun lights up while someone drags it.
class DayTimeline extends StatelessWidget {
  const DayTimeline(
    this.lessons, {
    super.key,
    this.scrubbing,
    this.forTeacher = false,
    this.isToday = true,
    this.onTap,
  });

  final List<DayLesson> lessons;
  final ValueNotifier<int?>? scrubbing;

  /// Names classes in place of teachers.
  final bool forTeacher;

  /// Off for other days, where nothing is "now".
  final bool isToday;
  final void Function(DayLesson lesson)? onTap;

  @override
  Widget build(BuildContext context) {
    final now = isToday ? context.watch<SchoolClock>().minuteOfDay : -1;
    final marker = scrubbing;
    if (marker == null) return _rows(context, now, null);
    return ValueListenableBuilder(
      valueListenable: marker,
      builder: (context, sun, _) => _rows(context, now, sun),
    );
  }

  Widget _rows(BuildContext context, int now, int? sun) => Column(
    children: [
      for (final l in lessons)
        _LessonRow(
          l,
          forTeacher: forTeacher,
          isNow: l.period.contains(now),
          isPast: isToday && l.period.end <= now,
          isLit: sun == null ? l.period.contains(now) : l.period.contains(sun),
          onTap: onTap == null ? null : () => onTap!(l),
        ),
    ],
  );
}

class _LessonRow extends StatelessWidget {
  const _LessonRow(
    this.lesson, {
    required this.forTeacher,
    required this.isNow,
    required this.isPast,
    required this.isLit,
    this.onTap,
  });

  final DayLesson lesson;
  final bool forTeacher;
  final bool isNow;
  final bool isPast;
  final bool isLit;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final p = context.colors;
    final type = context.type;
    final directory = context.read<DirectoryStore>();
    final subject = DirectoryStore.subject(lesson.lesson.subjectId);
    final who = forTeacher
        ? directory.classById(lesson.lesson.classId).label
        : lesson.needsCover
        ? null
        : directory.nameOf(lesson.teacherId);
    final quiet = isPast && !isLit;
    final tag = isNow
        ? const Tag('Now', tone: Tone.live)
        : lesson.cover != null && !isPast
        ? const Tag('Cover', tone: Tone.warn, icon: Symbols.swap_horiz_rounded)
        : null;
    final below = context.largeText;
    final time = Text(
      context.fmt.bell(lesson.period.start),
      style: type.number.copyWith(
        fontSize: 14.5,
        fontWeight: FontWeight.w600,
        color: quiet ? p.inkFaint : p.inkSoft,
      ),
    );
    final row = AnimatedContainer(
      duration: context.motion(Motion.base),
      curve: Motion.enter,
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
      margin: const EdgeInsets.symmetric(vertical: 1),
      decoration: BoxDecoration(
        color: isLit ? p.wash : p.wash.withValues(alpha: 0),
        borderRadius: BorderRadius.circular(Corners.tile),
      ),
      child: Row(
        children: [
          if (!context.cramped)
            SizedBox(
              width: MediaQuery.textScalerOf(context).scale(50),
              child: time,
            ),
          AnimatedOpacity(
            duration: context.motion(Motion.base),
            opacity: quiet ? .45 : 1,
            child: SubjectMark(subject.id, size: 36),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                if (context.cramped) time,
                Text(
                  subject.name,
                  style: type.row.copyWith(color: quiet ? p.inkSoft : p.ink),
                ),
                Text(
                  who == null
                      ? lesson.lesson.room
                      : '${lesson.lesson.room}, $who',
                  style: type.small.copyWith(
                    fontSize: 14,
                    color: quiet ? p.inkFaint : p.inkSoft,
                  ),
                  maxLines: below ? 2 : 1,
                  overflow: TextOverflow.ellipsis,
                ),
                if (below && tag != null)
                  Padding(padding: const EdgeInsets.only(top: 5), child: tag),
              ],
            ),
          ),
          if (!below) ?tag,
        ],
      ),
    );
    return onTap == null
        ? MergeSemantics(child: row)
        : Pressable(onTap: onTap, dip: .985, child: row);
  }
}
