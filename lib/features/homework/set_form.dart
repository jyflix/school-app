import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../app/due_tag.dart';
import '../../app/nav.dart';
import '../../app/on_time.dart';
import '../../core/core.dart';
import '../../data/data.dart';
import 'bits.dart';

/// A form to set homework for one class, or to change homework that is set.
/// Closes with what was set.
class SetForm extends StatefulWidget {
  const SetForm({super.key, this.classId}) : change = null;

  /// The same form, filled in with homework that is already set.
  const SetForm.change(Homework this.change, {super.key}) : classId = null;

  /// Already chosen, when it was opened from a class.
  final String? classId;

  /// What it looked like when the form was opened.
  final Homework? change;

  @override
  State<SetForm> createState() => _SetFormState();
}

typedef _Taught = ({String classId, String subjectId});

class _SetFormState extends State<SetForm> {
  late final _title = TextEditingController(text: widget.change?.title);
  late final _brief = TextEditingController(text: widget.change?.brief);
  late final List<_Taught> _load = context.read<TimetableStore>().teachingLoad(
    context.read<SessionStore>().me.id,
  );
  late _Taught? _taught = switch ((widget.change, widget.classId)) {
    (final h?, _) => (classId: h.classId, subjectId: h.subjectId),
    (_, final id?) => _load.where((t) => t.classId == id).firstOrNull,
    _ when _load.length == 1 => _load.first,
    _ => null,
  };

  DateTime? _picked;
  late int _points = widget.change?.points ?? 20;
  late int _minutes = widget.change?.minutes ?? 30;
  bool _tried = false;
  int _refused = 0;

  @override
  void dispose() {
    _title.dispose();
    _brief.dispose();
    super.dispose();
  }

  /// The day someone picked, as long as it is still to come. Without one it
  /// stays the day it was or, for new homework, is the next lesson.
  DateTime? get _day => switch (_picked) {
    final day? when day.isAfter(context.fmt.now) => day,
    _ => null,
  };

  static const _startOfDay = 8 * 60 + 20;

  /// When it is due, and why then: at the start of their lesson that day, or
  /// first thing.
  ({DateTime at, String why}) _due() {
    final fmt = context.fmt;
    final day = _day;
    final taught = _taught;
    if ((widget.change, day) case (final h?, null)) {
      return (at: h.dueOn, why: 'By ${unbroken(fmt.time(h.dueOn))}.');
    }
    final subject = taught == null
        ? null
        : DirectoryStore.subject(taught.subjectId).name;
    if (taught != null) {
      final timetable = context.read<TimetableStore>();
      final start = day == null
          ? nextLesson(
              timetable,
              classId: taught.classId,
              subjectId: taught.subjectId,
              after: fmt.now,
            )
          : lessonOn(
              timetable,
              classId: taught.classId,
              subjectId: taught.subjectId,
              day: day,
            );
      if (start != null) {
        return (
          at: start,
          why:
              'By ${unbroken(fmt.time(start))}, when their $subject lesson '
              'starts.',
        );
      }
    }
    final d = day ?? nextSchoolDay(fmt.now);
    final at = DateTime(d.year, d.month, d.day, 0, _startOfDay);
    return (
      at: at,
      why: taught == null
          ? 'By ${unbroken(fmt.time(at))}, when lessons start.'
          : '${taught.classId} has no $subject that day, so by '
                '${unbroken(fmt.time(at))}.',
    );
  }

  /// The first day it can be due. Once [begun], nobody gets less time than the
  /// others had.
  DateTime _soonest({required bool begun}) {
    final today = dayOf(context.fmt.now);
    final tomorrow = addDays(today, 1);
    final set = dayOf(widget.change?.dueOn ?? tomorrow);
    if (set.isBefore(today)) return tomorrow;
    return begun || set.isBefore(tomorrow) ? set : tomorrow;
  }

  void _done() {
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
    final store = context.read<HomeworkStore>();
    final dueOn = _due().at;
    Haptic.success(context);
    if (widget.change case final h?) {
      store.change(
        h.id,
        title: title,
        brief: brief,
        dueOn: dueOn,
        points: _points,
        minutes: _minutes,
      );
      return Navigator.pop(context);
    }
    final made = store.assign(
      classId: taught.classId,
      subjectId: taught.subjectId,
      teacherId: context.read<SessionStore>().me.id,
      title: title,
      brief: brief,
      dueOn: dueOn,
      points: _points,
      minutes: _minutes,
    );
    final size = store.studentsFor(made).length;
    Toast.show(
      context,
      'Set for ${Fmt.count(size, 'student')} in ${taught.classId}',
      action: 'Undo',
      onAction: () => store.takeBack(made.id),
    );
    Navigator.pop(context, made);
  }

  @override
  Widget build(BuildContext context) {
    watchMinute(context);
    final now = context.fmt.now;
    final p = context.colors;
    final type = context.type;
    final change = widget.change;
    final store = context.watch<HomeworkStore>();
    if (change != null && store.find(change.id) == null) return goneHomework;
    final taught = _taught;
    if (change == null && _load.isEmpty) {
      return const GonePage(
        Feature.homework,
        title: 'No classes to set it for',
        message: 'Classes you teach in the timetable will show up here.',
      );
    }
    final due = _due();
    final subject = taught == null
        ? null
        : DirectoryStore.subject(taught.subjectId).name;
    final begun = change != null && store.isBegun(change.id);
    return KeepWriting(
      fields: [_title, _brief],
      child: PageFrame(
        title: change == null ? 'Set homework' : 'Change homework',
        subtitle: change == null ? null : 'Grade ${change.classId}, $subject',
        bottom: Shake(
          trigger: _refused,
          child: AppButton(
            change != null
                ? 'Save changes'
                : taught == null
                ? 'Set homework'
                : 'Set for ${taught.classId}',
            wide: true,
            onPressed: _done,
          ),
        ),
        children: [
          if (change == null) _whom(),
          _Field(
            top: change == null ? 22 : 0,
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
                  first: _soonest(begun: begun),
                  last: addDays(dayOf(now), 120),
                  schoolDaysOnly: true,
                  onChanged: (d) => setState(
                    // Back on the day it was, it is due when it was.
                    () => _picked = change != null && sameDay(d, change.dueOn)
                        ? null
                        : d,
                  ),
                ),
                const SizedBox(height: 7),
                Text(due.why, style: type.small),
                if (change != null && _day != null)
                  Text(
                    'Students and parents who have seen it will be told.',
                    style: type.small,
                  ),
              ],
            ),
          ),
          if (begun)
            _Field(
              child: Note(
                'Some of ${change.classId} have handed it in, so the points '
                'stay and it can only be due later.',
              ),
            )
          else ...[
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
          ],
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
                  subtitle:
                      '$subject, about ${unbroken(Fmt.minutes(_minutes))}',
                  trailing: DueTag(due.at),
                ),
              ),
            ),
        ],
      ),
    );
  }

  /// Which class, and which subject for a teacher of more than one.
  Widget _whom() {
    final several = {for (final t in _load) t.subjectId}.length > 1;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        FieldLabel(several ? 'Class and subject' : 'Class'),
        const SizedBox(height: 9),
        Choices(
          wrap: true,
          options: [
            for (final t in _load)
              (
                t,
                several
                    ? '${t.classId} ${DirectoryStore.subject(t.subjectId).name}'
                    : t.classId,
              ),
          ],
          value: _taught,
          onChanged: (t) => setState(() => _taught = t),
        ),
        if (_tried && _taught == null)
          const Padding(
            padding: EdgeInsets.only(top: 10),
            child: ProblemLine('Pick a class.'),
          ),
      ],
    );
  }
}

class _Field extends StatelessWidget {
  const _Field({required this.child, this.top = 22});

  final Widget child;
  final double top;

  @override
  Widget build(BuildContext context) => Padding(
    padding: EdgeInsets.only(top: top),
    child: child,
  );
}
