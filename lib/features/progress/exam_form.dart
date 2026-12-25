import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../core/core.dart';
import '../../data/data.dart';
import 'exam_facts.dart';
import 'exam_path.dart';
import 'steady.dart';

/// Sets the dates of a new exam: one subject a day, for the classes chosen.
///
/// Closes with a line that says what happened, or null when nothing did.
class ExamForm extends StatefulWidget {
  const ExamForm({super.key});

  @override
  State<ExamForm> createState() => _ExamFormState();
}

class _ExamFormState extends State<ExamForm> {
  final _name = TextEditingController();
  final _keys = (
    name: GlobalKey(),
    day: GlobalKey(),
    time: GlobalKey(),
    classes: GlobalKey(),
    subjects: GlobalKey(),
  );

  DateTime? _day;
  int _start = 9 * 60;
  int _minutes = 60;
  Set<String> _classes = {};
  Set<String> _subjects = {...DirectoryStore.examSubjects};

  /// Shows what is missing. Off until they first try to save.
  bool _tried = false;
  int _refused = 0;

  @override
  void dispose() {
    _name.dispose();
    super.dispose();
  }

  /// The days the papers fall on, in the same order the store sets them.
  List<PathFlag> get _flags {
    final day = _day;
    if (day == null) return const [];
    final out = <PathFlag>[];
    var date = isSchoolDay(day) ? dayOf(day) : nextSchoolDay(day);
    for (final s in DirectoryStore.examSubjects) {
      if (!_subjects.contains(s)) continue;
      out.add((date: date, subjectId: s));
      date = nextSchoolDay(date);
    }
    return out;
  }

  // What is wrong with each part, or null.

  String? _nameProblem(ExamStore store) {
    final name = _name.text.trim();
    if (name.isEmpty) return 'Give it a name, such as Summer exams.';
    final taken = store.exams.any(
      (e) => e.name.toLowerCase() == name.toLowerCase(),
    );
    return taken ? 'There is already an exam called $name.' : null;
  }

  String? _dayProblem(ExamStore store, Fmt fmt) {
    if (_day == null) return 'Pick the first day.';
    final days = {for (final f in _flags) dayKey(f.date)};
    for (final p in store.papers()) {
      if (_classes.contains(p.classId) && days.contains(dayKey(p.startsAt))) {
        final last = store.exam(p.examId).endsOn;
        return '${p.classId} already has '
            '${DirectoryStore.subject(p.subjectId).name} on '
            '${fmt.weekday(p.startsAt)}. Start after ${fmt.weekday(last)}.';
      }
    }
    return null;
  }

  String? _timeProblem(Fmt fmt) {
    if (_start < TimetableStore.dayStart) {
      return 'School starts at ${fmt.minute(TimetableStore.dayStart)}.';
    }
    final ends = 'school ends at ${fmt.minute(TimetableStore.dayEnd)}.';
    if (_start >= TimetableStore.dayEnd) return 'Start earlier, because $ends';
    if (_start + _minutes > TimetableStore.dayEnd) {
      return 'That would finish at ${fmt.minute(_start + _minutes)}, and $ends';
    }
    return null;
  }

  Future<void> _save() async {
    final store = context.read<ExamStore>();
    final directory = context.read<DirectoryStore>();
    final fmt = context.fmt;
    final wrong = [
      if (_nameProblem(store) != null) _keys.name,
      if (_dayProblem(store, fmt) != null) _keys.day,
      if (_timeProblem(fmt) != null) _keys.time,
      if (_classes.isEmpty) _keys.classes,
      if (_subjects.isEmpty) _keys.subjects,
    ];
    if (wrong.isNotEmpty) {
      Haptic.warn(context);
      setState(() {
        _tried = true;
        _refused++;
      });
      await Scrollable.ensureVisible(
        wrong.first.currentContext!,
        duration: context.motion(Motion.slow),
        curve: Motion.enter,
        alignment: .3,
      );
      return;
    }
    final name = _name.text.trim();
    final flags = _flags;
    final families = Fmt.count(
      familiesOf([
        for (final s in directory.students)
          if (_classes.contains(s.classId)) s,
      ]),
      'family',
      'families',
    );
    final sure = await confirm(
      context,
      title: 'Schedule $name?',
      message:
          '${Fmt.count(flags.length, 'paper')} for each class, from '
          '${fmt.weekday(flags.first.date)} to '
          '${fmt.weekday(flags.last.date)}. $families will be told the dates.',
      action: 'Schedule exams',
    );
    if (!sure || !mounted) return;
    store.schedule(
      name: name,
      startsOn: flags.first.date,
      startMinute: _start,
      minutes: _minutes,
      classIds: [
        for (final c in directory.classes)
          if (_classes.contains(c.id)) c.id,
      ],
      subjectIds: [for (final f in flags) f.subjectId],
    );
    Haptic.success(context);
    Navigator.pop(context, '$name scheduled. $families told.');
  }

  @override
  Widget build(BuildContext context) {
    final fmt = context.fmt;
    final store = context.watch<ExamStore>();
    final today = context.select((SchoolClock c) => c.today);
    final classes = context.watch<DirectoryStore>().classes;
    final flags = _flags;
    String? shown(String? problem) => _tried ? problem : null;
    return KeepWriting(
      fields: [_name],
      child: PageFrame(
        title: 'Schedule exams',
        subtitle: 'One subject each school day',
        bottom: Shake(
          trigger: _refused,
          child: AppButton('Schedule exams', wide: true, onPressed: _save),
        ),
        children: steady(context, [
          ListenableBuilder(
            listenable: _name,
            builder: (context, _) => AppField(
              key: _keys.name,
              label: 'Name',
              controller: _name,
              hint: 'Summer exams',
              error: shown(_nameProblem(store)),
              maxLength: 40,
            ),
          ),
          const SizedBox(height: 18),
          DateField(
            key: _keys.day,
            label: 'First day',
            value: _day,
            first: nextSchoolDay(today),
            last: DateTime(today.year + 1, today.month, today.day),
            schoolDaysOnly: true,
            // A clash is worth knowing about as soon as there is one.
            error: _tried || (_day != null && _classes.isNotEmpty)
                ? _dayProblem(store, fmt)
                : null,
            onChanged: (d) => setState(() => _day = d),
          ),
          const SizedBox(height: 18),
          KeyedSubtree(
            key: _keys.time,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                TimeField(
                  label: 'Papers start at',
                  value: _start,
                  onChanged: (v) => setState(() => _start = v),
                ),
                const SizedBox(height: 14),
                CountField(
                  label: 'Length',
                  value: _minutes,
                  min: 30,
                  max: 180,
                  step: 15,
                  format: Fmt.minutes,
                  onChanged: (v) => setState(() => _minutes = v),
                ),
                _Problem(_timeProblem(fmt)),
              ],
            ),
          ),
          const SizedBox(height: 22),
          Row(
            key: _keys.classes,
            children: [
              const Expanded(child: FieldLabel('Classes')),
              AppButton(
                _classes.length == classes.length ? 'Clear' : 'Choose all',
                small: true,
                kind: ButtonKind.plain,
                onPressed: () => setState(
                  () => _classes = _classes.length == classes.length
                      ? {}
                      : {for (final c in classes) c.id},
                ),
              ),
            ],
          ),
          const SizedBox(height: 6),
          MultiChoices<String>(
            options: [for (final c in classes) (c.id, c.id)],
            values: _classes,
            onChanged: (v) => setState(() => _classes = v),
          ),
          _Problem(
            shown(_classes.isEmpty ? 'Choose at least one class.' : null),
          ),
          const SizedBox(height: 24),
          FieldLabel('Subjects', key: _keys.subjects),
          const SizedBox(height: 10),
          MultiChoices<String>(
            options: [
              for (final s in DirectoryStore.examSubjects)
                (s, DirectoryStore.subject(s).name),
            ],
            values: _subjects,
            onChanged: (v) => setState(() => _subjects = v),
          ),
          _Problem(
            shown(_subjects.isEmpty ? 'Choose at least one subject.' : null),
          ),
          Unfold(
            open: flags.isNotEmpty,
            child: Padding(
              padding: const EdgeInsets.only(top: 28),
              child: flags.isEmpty
                  ? const SizedBox(width: double.infinity)
                  : _Preview(flags, today: today),
            ),
          ),
        ]),
      ),
    );
  }
}

/// What the choices add up to, drawn as the path families will see.
class _Preview extends StatelessWidget {
  const _Preview(this.flags, {required this.today});

  final List<PathFlag> flags;
  final DateTime today;

  @override
  Widget build(BuildContext context) {
    final fmt = context.fmt;
    return Panel(
      padding: EdgeInsets.zero,
      color: context.colors.wash,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(18, 16, 18, 0),
            child: Text(
              flags.length == 1
                  ? '1 paper on ${fmt.weekday(flags.first.date)}'
                  : '${flags.length} papers, ${fmt.weekday(flags.first.date)} '
                        'to ${fmt.weekday(flags.last.date)}',
              style: context.type.row,
            ),
          ),
          ExamPath(
            // Redraws from the start when the dates change.
            key: ValueKey((flags.first.date, flags.length)),
            from: today,
            flags: flags,
            height: 130,
          ),
        ],
      ),
    );
  }
}

/// What is wrong with a group of choices, under the group.
class _Problem extends StatelessWidget {
  const _Problem(this.text);

  final String? text;

  @override
  Widget build(BuildContext context) => Unfold(
    open: text != null,
    child: Padding(
      padding: const EdgeInsets.only(top: 9),
      child: SizedBox(
        width: double.infinity,
        child: Text(
          text ?? '',
          style: context.type.small.copyWith(color: context.colors.badText),
        ),
      ),
    ),
  );
}
