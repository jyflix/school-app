import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../app/child_switch.dart';
import '../../app/nav.dart';
import '../../core/core.dart';
import '../../data/data.dart';
import 'road.dart';
import 'road_shape.dart';
import 'suggestion.dart';

/// How far a class has got in each subject, as a road with a stop for every
/// unit. Teachers move their classes along it.
class SyllabusPage extends StatefulWidget {
  const SyllabusPage({super.key, this.subjectId});

  /// The subject to start on.
  final String? subjectId;

  @override
  State<SyllabusPage> createState() => _SyllabusPageState();
}

class _SyllabusPageState extends State<SyllabusPage> {
  late String? _subjectId = widget.subjectId;
  String? _classId;

  /// One road per course, so that each draws itself when it is first shown.
  final _roads = <String, GlobalKey<SyllabusRoadState>>{};
  int _refusals = 0;

  @override
  Widget build(BuildContext context) {
    final session = context.watch<SessionStore>();
    final directory = context.watch<DirectoryStore>();
    final learning = context.watch<LearningStore>();
    final teaching = session.role == Role.teacher;

    // Only courses that have units written for them.
    final courses = [
      if (teaching)
        for (final l in context.watch<TimetableStore>().teachingLoad(
          session.me.id,
        ))
          if (learning.unitsFor(l.classId, l.subjectId).isNotEmpty) l,
      if (!teaching)
        for (final s in DirectoryStore.subjects)
          if (learning.unitsFor(session.focusStudent.classId, s.id).isNotEmpty)
            (classId: session.focusStudent.classId, subjectId: s.id),
    ];
    if (courses.isEmpty) {
      return PageFrame(
        title: Feature.syllabus.title,
        children: slideToChild(session.focusStudent, [
          const ChildSwitch(),
          EmptyState(
            title: 'No syllabus yet',
            message: teaching
                ? 'The classes you teach have no units to follow yet.'
                : 'It shows up here once the units are planned.',
            moment: 1.25,
          ),
        ]),
      );
    }
    final course =
        courses
            .where(
              (c) =>
                  c.subjectId == (_subjectId ?? c.subjectId) &&
                  c.classId == (_classId ?? c.classId),
            )
            .firstOrNull ??
        courses.first;
    final units = learning.unitsFor(course.classId, course.subjectId);
    final place = placeIn(units);
    final next = place.unit < units.length
        ? units[place.unit].topics[place.done]
        : null;
    final oneSubject = {for (final c in courses) c.subjectId}.length == 1;
    final road = _roads.putIfAbsent(
      '${course.classId}/${course.subjectId}',
      GlobalKey.new,
    );
    final paper = nextPaper(
      context.watch<ExamStore>(),
      course.classId,
      course.subjectId,
    );

    return PageFrame(
      title: Feature.syllabus.title,
      bottom: teaching && next != null
          ? AppButton(
              'Mark “$next” as taught',
              icon: Symbols.check_rounded,
              wide: true,
              onPressed: () {
                _tick(units, units[place.unit], place.done);
                WidgetsBinding.instance.addPostFrameCallback(
                  (_) => road.currentState?.showPlace(),
                );
              },
            )
          : null,
      children: slideToChild(session.focusStudent, [
        const ChildSwitch(),
        Choices(
          value: course,
          icons: {
            if (!teaching)
              for (final c in courses) c: SubjectLook.of(c.subjectId).icon,
          },
          options: [
            for (final c in courses)
              (
                c,
                !teaching
                    ? DirectoryStore.subject(c.subjectId).name
                    : oneSubject
                    ? directory.classById(c.classId).label
                    : '${c.classId} ${DirectoryStore.subject(c.subjectId).name}',
              ),
          ],
          onChanged: (c) => setState(() {
            _classId = teaching ? c.classId : null;
            _subjectId = c.subjectId;
          }),
        ),
        const SizedBox(height: 24),
        _WhereNow(
          key: ValueKey(course),
          units: units,
          place: place,
          share: learning.syllabusProgress(course.classId, course.subjectId),
          who: teaching
              ? directory.classById(course.classId).label
              : DirectoryStore.subject(course.subjectId).name,
        ),
        const SizedBox(height: 32),
        Shake(
          trigger: _refusals,
          child: SyllabusRoad(
            key: road,
            units: units,
            onTopic: teaching
                ? (unit, topic) => _tick(units, unit, topic)
                : null,
            finish: _Finish(paper),
          ),
        ),
      ]),
    );
  }

  /// Marks everything up to [topic] as taught, or takes it back when it already
  /// was. Units are taught in order, so one cannot start before the last ends.
  void _tick(List<SyllabusUnit> units, SyllabusUnit unit, int topic) {
    final learning = context.read<LearningStore>();
    final i = units.indexOf(unit);
    final taking = topic < unit.doneTopics;
    final earlier = units.take(i).where((u) => u.status != UnitStatus.done);
    final later = units.skip(i + 1).where((u) => u.doneTopics > 0);
    if (!taking && earlier.isNotEmpty) {
      setState(() => _refusals++);
      return Toast.problem(
        context,
        'Finish ${earlier.first.title} before starting ${unit.title}',
      );
    }
    if (taking && later.isNotEmpty) {
      setState(() => _refusals++);
      return Toast.problem(
        context,
        '${later.last.title} has already started. Untick that first',
      );
    }
    final before = unit.doneTopics;
    learning.setTopicsDone(unit.id, taking ? topic : topic + 1);
    Haptic.success(context);
    // Several at once is easy to do by accident.
    if ((before - (taking ? topic : topic + 1)).abs() > 1) {
      Toast.show(
        context,
        taking
            ? '${Fmt.count(before - topic, 'topic')} taken back'
            : '${Fmt.count(topic + 1 - before, 'topic')} marked as taught',
        action: 'Undo',
        onAction: () => learning.setTopicsDone(unit.id, before),
      );
    }
  }
}

/// The one thing people come here to find out: where the class is now.
class _WhereNow extends StatelessWidget {
  const _WhereNow({
    super.key,
    required this.units,
    required this.place,
    required this.share,
    required this.who,
  });

  final List<SyllabusUnit> units;
  final Place place;
  final double share;

  /// The class, for a teacher; the subject, for everyone else.
  final String who;

  @override
  Widget build(BuildContext context) {
    final type = context.type;
    final p = context.colors;
    final over = place.unit >= units.length;
    final unit = over ? null : units[place.unit];
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                over
                    ? '$who has finished'
                    : place.done == 0
                    ? '$who starts next on'
                    : '$who is on',
                style: type.small,
              ),
              const SizedBox(height: 1),
              Swap(
                value: unit?.id,
                child: WholeWords(
                  unit?.title ?? 'The whole course',
                  style: type.display.copyWith(fontSize: 28),
                ),
              ),
              if (unit != null) ...[
                const SizedBox(height: 4),
                Text('Next: ${unit.topics[place.done]}', style: type.small),
              ],
            ],
          ),
        ),
        const SizedBox(width: 16),
        Column(
          crossAxisAlignment: CrossAxisAlignment.end,
          children: [
            Text('Taught', style: type.small),
            const SizedBox(height: 3),
            Row(
              crossAxisAlignment: CrossAxisAlignment.baseline,
              textBaseline: TextBaseline.alphabetic,
              children: [
                Odometer(
                  '${(share * 100).round()}',
                  style: type.figure.copyWith(fontSize: 34),
                ),
                Text(
                  '%',
                  style: type.heading.copyWith(color: p.inkSoft, fontSize: 20),
                ),
              ],
            ),
          ],
        ),
      ],
    );
  }
}

/// What the road leads to.
class _Finish extends StatelessWidget {
  const _Finish(this.paper);

  final ExamPaper? paper;

  @override
  Widget build(BuildContext context) {
    final type = context.type;
    final paper = this.paper;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          paper == null ? 'End of the course' : 'Exam',
          style: type.heading.copyWith(fontSize: 20),
        ),
        if (paper != null)
          Text(
            '${context.fmt.weekday(paper.startsAt)}, '
            '${switch (daysBetween(context.fmt.now, paper.startsAt)) {
              0 => 'today',
              1 => 'tomorrow',
              final days => 'in $days days',
            }}',
            style: type.small,
          ),
      ],
    );
  }
}
