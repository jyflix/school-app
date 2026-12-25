import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../app/due_tag.dart';
import '../../app/lessons.dart';
import '../../app/mood.dart';
import '../../app/nav.dart';
import '../../app/today_frame.dart';
import '../../core/core.dart';
import '../../data/data.dart';
import '../desks/leaving_early.dart';
import '../family/later_today.dart';

/// A student's day: what is on, what is due, and how they are getting home.
class StudentToday extends StatefulWidget {
  const StudentToday({super.key});

  @override
  State<StudentToday> createState() => _StudentTodayState();
}

class _StudentTodayState extends State<StudentToday> {
  final _sun = ValueNotifier<int?>(null);

  @override
  void dispose() {
    _sun.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final me = context.watch<SessionStore>().focusStudent;
    final today = context.select((SchoolClock c) => c.today);
    final timetable = context.watch<TimetableStore>();
    final lessons = timetable.classDay(me.classId, today);
    final homework = context.watch<HomeworkStore>();
    final due = homework.openFor(me.id);
    final after = nextFirstLesson(context, me.classId);

    return TodayFrame(
      scrubbing: _sun,
      onTapMoment: (_) => context.open(Feature.timetable),
      momentAt: (minute) =>
          lessonMoment(context, lessons, minute, after: after),
      children: [
        LeavingEarly(me.id),
        Section(
          title: 'Due soon',
          top: 22,
          action: 'All homework',
          onAction: () => context.open(Feature.homework),
          child: due.isEmpty
              ? const EmptyState(
                  title: 'Nothing due',
                  message: 'New homework will show up here.',
                  compact: true,
                )
              : Rows(
                  indent: 58,
                  children: [
                    for (final h in due.take(3))
                      RowTile(
                        leading: SubjectMark(h.subjectId),
                        title: h.title,
                        subtitle: 'About ${Fmt.minutes(h.minutes)}',
                        trailing: DueTag(h.dueOn),
                        onTap: () => context.open(Feature.homework, arg: h.id),
                      ),
                  ],
                ),
        ),
        if (lessons.isNotEmpty)
          Section(
            title: 'Lessons',
            action: 'Week',
            onAction: () => context.open(Feature.timetable),
            child: DayTimeline(lessons, scrubbing: _sun),
          ),
        _Weather(me),
        LaterToday(me),
        _Board(me),
      ],
    );
  }
}

/// The daily check-in.
class _Weather extends StatelessWidget {
  const _Weather(this.me);

  final Student me;

  @override
  Widget build(BuildContext context) {
    final learning = context.watch<LearningStore>();
    final today = context.select((SchoolClock c) => c.today);
    final level = learning.moodOn(me.id, today)?.level;
    return Section(
      title: 'What is your weather today?',
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          MoodPicker(level: level, onPick: (l) => learning.logMood(me.id, l)),
          Unfold(
            open: level != null,
            child: Padding(
              padding: const EdgeInsets.only(top: 14),
              child: Resize(child: _reply(context, level)),
            ),
          ),
        ],
      ),
    );
  }

  /// A kind word, and on a bad day somebody to talk to.
  Widget _reply(BuildContext context, int? level) {
    final teacher = context.read<DirectoryStore>().homeroomTeacherOf(me.id);
    final words = Swap(
      value: level,
      child: Text(
        level == null ? '' : moodWeather[level - 1].reply,
        style: context.type.small,
      ),
    );
    final talk = level == null || level > 2
        ? null
        : AppButton(
            'Talk to ${teacher.displayName}',
            small: true,
            kind: ButtonKind.soft,
            onPressed: () => context.open(
              Feature.chat,
              arg: context.read<ChatStore>().openWith(me.id, teacher.id).id,
            ),
          );
    return context.largeText
        ? SizedBox(
            width: double.infinity,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              spacing: 10,
              children: [words, ?talk],
            ),
          )
        : Row(
            children: [
              Expanded(child: words),
              ?talk,
            ],
          );
  }
}

/// The top notice, pinned and swinging slightly.
class _Board extends StatelessWidget {
  const _Board(this.me);

  final Student me;

  @override
  Widget build(BuildContext context) {
    final community = context.watch<CommunityStore>();
    final notices = community.noticesFor(me.id);
    if (notices.isEmpty) return const SizedBox.shrink();
    final top = notices.first;
    final p = context.colors;
    return Section(
      title: 'Noticeboard',
      action: 'All notices',
      onAction: () => context.open(Feature.notices),
      child: Padding(
        padding: const EdgeInsets.only(top: 8),
        child: Swing(
          angle: .02,
          child: Stack(
            clipBehavior: Clip.none,
            alignment: Alignment.topCenter,
            children: [
              Panel(
                onTap: () => context.open(Feature.notices, arg: top.id),
                padding: const EdgeInsets.fromLTRB(18, 24, 18, 18),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(top.title, style: context.type.heading),
                    const SizedBox(height: 4),
                    Text(
                      top.body,
                      style: context.type.small,
                      maxLines: 3,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ],
                ),
              ),
              Positioned(
                top: -7,
                child: Container(
                  width: 18,
                  height: 18,
                  decoration: BoxDecoration(
                    color: p.accent,
                    shape: BoxShape.circle,
                    border: Border.all(color: p.canvas, width: 2.5),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
