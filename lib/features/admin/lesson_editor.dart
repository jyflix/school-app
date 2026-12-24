import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../core/core.dart';
import '../../data/data.dart';
import 'chart_plan.dart';
import 'week_owner.dart';

/// What someone did in the lesson editor: saved a change, or asked to swap the
/// lesson with another one.
sealed class LessonEdit {
  const LessonEdit();
}

final class LessonSaved extends LessonEdit {
  const LessonSaved(this.lesson);
  final Lesson lesson;
}

final class LessonSwap extends LessonEdit {
  const LessonSwap();
}

/// Changes the subject, teacher or room of one lesson, every week.
Future<LessonEdit?> showLessonEditor(BuildContext context, Lesson lesson) {
  final period = TimetableStore.periodForSlot(lesson.slot);
  return showSheet<LessonEdit>(
    context,
    title: '${weekdayName(lesson.weekday)}, ${period.label.toLowerCase()}',
    message:
        'What Grade ${lesson.classId} has then, every week. The class and '
        'their families are told when you save.',
    builder: (_) => _LessonEditor(lesson),
  );
}

class _LessonEditor extends StatefulWidget {
  const _LessonEditor(this.lesson);

  final Lesson lesson;

  @override
  State<_LessonEditor> createState() => _LessonEditorState();
}

class _LessonEditorState extends State<_LessonEditor> {
  late String _subject = widget.lesson.subjectId;
  late String? _teacher = widget.lesson.teacherId;
  late String _room = widget.lesson.room;
  bool _others = false;

  Lesson get _old => widget.lesson;

  /// Everyone who could take the lesson: nobody else has them at that time.
  List<Staff> _free(DirectoryStore directory, TimetableStore timetable) {
    final free = [
      for (final t in teachersWithLessons(directory, timetable))
        if (timetable.clash(
              t.id,
              _old.weekday,
              _old.slot,
              except: _old.classId,
            ) ==
            null)
          t,
    ];
    return free..sort(
      (a, b) => lessonsAWeek(
        timetable,
        a.id,
      ).compareTo(lessonsAWeek(timetable, b.id)),
    );
  }

  /// Rooms nobody else is in then.
  List<String> _rooms(DirectoryStore directory, TimetableStore timetable) {
    final taken = {
      for (final l in timetable.weekly(weekday: _old.weekday))
        if (l.slot == _old.slot && l.classId != _old.classId) l.room,
    };
    return {
      directory.classById(_old.classId).room,
      for (var day = DateTime.monday; day <= DateTime.friday; day++)
        for (final l in timetable.weekly(weekday: day)) l.room,
      _old.room,
    }.where((r) => !taken.contains(r)).toList()..sort();
  }

  void _pickSubject(String id) {
    final directory = context.read<DirectoryStore>();
    final timetable = context.read<TimetableStore>();
    final free = _free(directory, timetable);
    final rooms = _rooms(directory, timetable);
    final usual = timetable.teacherFor(_old.classId, id);
    final able = free.where((t) => t.subjectIds.contains(id));
    // The room this class has the subject in on other days.
    final known = [
      for (var day = DateTime.monday; day <= DateTime.friday; day++)
        for (final l in timetable.weekly(classId: _old.classId, weekday: day))
          if (l.subjectId == id) l.room,
    ].firstOrNull;
    setState(() {
      _subject = id;
      _teacher = able.any((t) => t.id == usual) ? usual : able.firstOrNull?.id;
      _room = known != null && rooms.contains(known)
          ? known
          : directory.classById(_old.classId).room;
      _others = able.isEmpty;
    });
  }

  @override
  Widget build(BuildContext context) {
    final directory = context.watch<DirectoryStore>();
    final timetable = context.watch<TimetableStore>();
    final free = _free(directory, timetable);
    final able = [
      for (final t in free)
        if (t.subjectIds.contains(_subject)) t,
    ];
    final rest = [
      for (final t in free)
        if (!able.contains(t)) t,
    ];
    final name = DirectoryStore.subject(_subject).name;
    final next = _teacher == null
        ? null
        : _old.copyWith(subjectId: _subject, teacherId: _teacher, room: _room);
    final changed =
        next != null &&
        (next.subjectId != _old.subjectId ||
            next.teacherId != _old.teacherId ||
            next.room != _old.room);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const FieldLabel('Subject'),
        const SizedBox(height: 8),
        Choices(
          wrap: true,
          options: [for (final s in DirectoryStore.subjects) (s.id, s.name)],
          icons: {
            for (final s in DirectoryStore.subjects)
              s.id: SubjectLook.of(s.id).icon,
          },
          value: _subject,
          onChanged: _pickSubject,
        ),
        const SizedBox(height: 24),
        const FieldLabel('Teacher'),
        const SizedBox(height: 4),
        if (able.isEmpty)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 8),
            child: Note(
              'Nobody who teaches $name is free then. You can pick someone '
              'else, or swap this lesson with another one.',
              tone: Tone.warn,
              icon: Symbols.person_off_rounded,
            ),
          ),
        for (final t in able) _teacherRow(timetable, t, 'Teaches $name'),
        if (rest.isNotEmpty) ...[
          if (able.isNotEmpty)
            Align(
              alignment: AlignmentDirectional.centerStart,
              child: AppButton(
                _others
                    ? 'Hide the others'
                    : 'Show ${Fmt.count(rest.length, 'other free teacher')}',
                kind: ButtonKind.plain,
                small: true,
                onPressed: () => setState(() => _others = !_others),
              ),
            ),
          Unfold(
            open: _others,
            child: Column(
              children: [
                for (final t in rest) _teacherRow(timetable, t, t.title),
              ],
            ),
          ),
        ],
        const SizedBox(height: 20),
        const FieldLabel('Room'),
        const SizedBox(height: 8),
        Choices(
          wrap: true,
          options: [for (final r in _rooms(directory, timetable)) (r, r)],
          value: _room,
          onChanged: (r) => setState(() => _room = r),
        ),
        const SizedBox(height: 26),
        AppButton(
          'Save change',
          wide: true,
          onPressed: changed
              ? () {
                  Haptic.success(context);
                  timetable
                    ..setLesson(next)
                    ..realignCovers();
                  Navigator.pop(context, LessonSaved(next));
                }
              : null,
        ),
        const SizedBox(height: 6),
        AppButton(
          'Swap with another lesson',
          wide: true,
          kind: ButtonKind.plain,
          onPressed: () => Navigator.pop(context, const LessonSwap()),
        ),
      ],
    );
  }

  Widget _teacherRow(
    TimetableStore timetable,
    Staff t,
    String detail,
  ) => Pressable(
    onTap: () => setState(() => _teacher = t.id),
    selected: _teacher == t.id,
    dip: .985,
    child: Padding(
      padding: const EdgeInsets.symmetric(vertical: 8),
      child: Row(
        children: [
          Avatar(t, size: 40),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(t.displayName, style: context.type.row),
                Text(
                  '$detail, ${lessonsAWeek(timetable, t.id)} lessons a week',
                  style: context.type.small,
                ),
              ],
            ),
          ),
          const SizedBox(width: 10),
          SizedBox(
            width: 26,
            child: _teacher == t.id
                ? DrawnTick(color: context.colors.accent, size: 26)
                : null,
          ),
        ],
      ),
    ),
  );
}
