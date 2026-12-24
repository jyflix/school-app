import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../app/due_tag.dart';
import '../../app/nav.dart';
import '../../core/core.dart';
import '../../data/data.dart';
import 'bits.dart';

/// A form to set homework for one class. Closes with what was set.
class SetForm extends StatefulWidget {
  const SetForm({super.key, this.classId, this.announce = false});

  /// Already chosen, when it was opened from a class.
  final String? classId;

  /// Say that it worked, because the page underneath will not show it.
  final bool announce;

  @override
  State<SetForm> createState() => _SetFormState();
}

typedef _Taught = ({String classId, String subjectId});

class _SetFormState extends State<SetForm> {
  final _title = TextEditingController();
  final _brief = TextEditingController();
  late final List<_Taught> _load = context
      .read<TimetableStore>()
      .teachingLoad(context.read<SessionStore>().me.id);
  late _Taught? _taught = switch (widget.classId) {
    final id? => _load.where((t) => t.classId == id).firstOrNull,
    _ when _load.length == 1 => _load.first,
    _ => null,
  };

  /// Null until someone picks a day; until then it is the next lesson.
  DateTime? _day;
  int _points = 20;
  int _minutes = 30;
  bool _tried = false;
  int _refused = 0;

  @override
  void dispose() {
    _title.dispose();
    _brief.dispose();
    super.dispose();
  }

  static const _startOfDay = 8 * 60 + 20;

  /// When it is due: at the start of their lesson that day, or first thing.
  ({DateTime at, bool lesson}) _dueFor(_Taught? taught, DateTime now) {
    final timetable = context.read<TimetableStore>();
    final day = _day;
    if (taught != null) {
      final start = day == null
          ? nextLesson(
              timetable,
              classId: taught.classId,
              subjectId: taught.subjectId,
              after: now,
            )
          : lessonOn(
              timetable,
              classId: taught.classId,
              subjectId: taught.subjectId,
              day: day,
            );
      if (start != null) return (at: start, lesson: true);
    }
    final d = day ?? nextSchoolDay(now);
    return (at: DateTime(d.year, d.month, d.day, 0, _startOfDay), lesson: false);
  }

  void _set() {
    final taught = _taught;
    final title = _title.text.trim();
    final brief = _brief.text.trim();
    if (taught == null || title.isEmpty || brief.isEmpty) {
      Haptic.warn(context);
      return setState(() {
        _tried = true;
        _refused++;
      });
    }
    final made = context.read<HomeworkStore>().assign(
      classId: taught.classId,
      subjectId: taught.subjectId,
      teacherId: context.read<SessionStore>().me.id,
      title: title,
      brief: brief,
      dueOn: _dueFor(taught, context.fmt.now).at,
      points: _points,
      minutes: _minutes,
    );
    Haptic.success(context);
    if (widget.announce) {
      final size = context
          .read<DirectoryStore>()
          .studentsIn(taught.classId)
          .length;
      Toast.show(
        context,
        'Set for ${Fmt.count(size, 'student')} in ${taught.classId}',
      );
    }
    Navigator.pop(context, made);
  }

  Future<void> _leave() async {
    final go = await confirm(
      context,
      title: 'Leave without setting it?',
      message: 'What you have typed will be lost.',
      action: 'Leave',
      cancel: 'Keep writing',
      danger: true,
    );
    if (go && mounted) Navigator.pop(context);
  }

  @override
  Widget build(BuildContext context) {
    final now = context.fmt.now;
    final p = context.colors;
    final type = context.type;
    final taught = _taught;
    final subjects = {for (final t in _load) t.subjectId};
    final due = _dueFor(taught, now);
    final subject = taught == null
        ? null
        : DirectoryStore.subject(taught.subjectId).name;
    if (_load.isEmpty) {
      return const GonePage(
        Feature.homework,
        title: 'No classes to set it for',
        message: 'Classes you teach in the timetable will show up here.',
      );
    }
    return PopScope(
      canPop: _title.text.trim().isEmpty && _brief.text.trim().isEmpty,
      onPopInvokedWithResult: (popped, _) {
        if (!popped) _leave();
      },
      child: PageFrame(
        title: 'Set homework',
        bottom: Shake(
          trigger: _refused,
          child: AppButton(
            taught == null ? 'Set homework' : 'Set for ${taught.classId}',
            wide: true,
            onPressed: _set,
          ),
        ),
        children: [
          _Field(
            top: 0,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                FieldLabel(
                  subjects.length == 1
                      ? 'Class for ${DirectoryStore.subject(subjects.first).name}'
                      : 'Class and subject',
                ),
                const SizedBox(height: 9),
                Choices(
                  wrap: true,
                  options: [
                    for (final t in _load)
                      (
                        t,
                        subjects.length == 1
                            ? t.classId
                            : '${t.classId} '
                                  '${DirectoryStore.subject(t.subjectId).name}',
                      ),
                  ],
                  value: taught,
                  onChanged: (t) => setState(() => _taught = t),
                ),
                if (_tried && taught == null)
                  const Padding(
                    padding: EdgeInsets.only(top: 10),
                    child: ProblemLine('Pick a class.'),
                  ),
              ],
            ),
          ),
          _Field(
            child: AppField(
              label: 'Title',
              controller: _title,
              hint: 'Food web of a rock pool',
              error: _tried && _title.text.trim().isEmpty
                  ? 'Give it a title.'
                  : null,
              onChanged: (_) => setState(() {}),
            ),
          ),
          _Field(
            child: AppField(
              label: 'What to do',
              controller: _brief,
              hint: 'What to hand in, and how much is enough',
              lines: 3,
              error: _tried && _brief.text.trim().isEmpty
                  ? 'Say what to do.'
                  : null,
              onChanged: (_) => setState(() {}),
            ),
          ),
          _Field(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                DateField(
                  label: 'Due',
                  value: due.at,
                  first: addDays(dayOf(now), 1),
                  last: addDays(dayOf(now), 120),
                  schoolDaysOnly: true,
                  onChanged: (d) => setState(() => _day = d),
                ),
                Padding(
                  padding: const EdgeInsets.only(top: 7),
                  child: Text(
                    due.lesson
                        ? 'By ${context.fmt.time(due.at)}, when their '
                              '${subject!.toLowerCase()} lesson starts.'
                        : taught == null
                        ? 'By ${context.fmt.time(due.at)}, when lessons start.'
                        : '${taught.classId} has no ${subject!.toLowerCase()} '
                              'that day, so by ${context.fmt.time(due.at)}.',
                    style: type.small,
                  ),
                ),
              ],
            ),
          ),
          _Field(
            child: CountField(
              label: 'Points',
              value: _points,
              min: 5,
              max: 50,
              step: 5,
              onChanged: (v) => setState(() => _points = v),
            ),
          ),
          _Field(
            top: 12,
            child: CountField(
              label: 'Takes about',
              value: _minutes,
              min: 5,
              max: 120,
              step: 5,
              format: Fmt.minutes,
              onChanged: (v) => setState(() => _minutes = v),
            ),
          ),
          if (taught == null)
            const SizedBox.shrink()
          else
            Section(
              title: 'What ${taught.classId} will see',
              child: IgnorePointer(
                child: RowTile(
                  leading: SubjectMark(taught.subjectId),
                  title: _title.text.trim().isEmpty
                      ? 'Your title'
                      : _title.text.trim(),
                  titleStyle: _title.text.trim().isEmpty
                      ? type.row.copyWith(color: p.inkFaint)
                      : null,
                  subtitle: '$subject, about ${Fmt.minutes(_minutes)}',
                  trailing: DueTag(due.at),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

class _Field extends StatelessWidget {
  const _Field({required this.child, this.top = 22});

  final Widget child;
  final double top;

  @override
  Widget build(BuildContext context) =>
      Padding(padding: EdgeInsets.only(top: top), child: child);
}
