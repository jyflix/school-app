import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../app/nav.dart';
import '../../app/people.dart';
import '../../core/core.dart';
import '../../data/data.dart';
import 'attendance_facts.dart';
import 'steady.dart';

/// How one class is doing: today's register, then every student's term.
class ClassAttendance extends StatefulWidget {
  const ClassAttendance({super.key, this.classId});

  /// Null lets a teacher choose between their own classes.
  final String? classId;

  @override
  State<ClassAttendance> createState() => _ClassAttendanceState();
}

class _ClassAttendanceState extends State<ClassAttendance> {
  String? _picked;

  @override
  Widget build(BuildContext context) {
    final me = context.watch<SessionStore>().me;
    final directory = context.watch<DirectoryStore>();
    final classes = <String>{
      if (widget.classId case final id?)
        id
      else ...{
        // Their own class comes first.
        for (final c in directory.homeroomsOf(me.id)) c.id,
        for (final l in context.watch<TimetableStore>().teachingLoad(me.id))
          l.classId,
      },
    }.toList();
    if (classes.isEmpty) {
      return PageFrame(
        title: Feature.attendance.title,
        children: const [
          EmptyState(
            title: 'No classes yet',
            message: 'When you are given a class, its attendance shows here.',
            moment: 1.25,
          ),
        ],
      );
    }
    final classId = _picked ?? classes.first;
    final attendance = context.watch<AttendanceStore>();
    final today = context.select((SchoolClock c) => c.today);
    final register = attendance.register(classId, today);
    final teaches = me.role == Role.teacher && isSchoolDay(today);
    final schoolClass = directory.classById(classId);
    return PageFrame(
      title: widget.classId == null
          ? Feature.attendance.title
          : schoolClass.label,
      subtitle: widget.classId == null
          ? null
          : switch (classTeacher(directory, schoolClass)) {
              final t? => 'Class teacher: ${t.displayName}',
              null => 'No class teacher',
            },
      bottom: teaches
          ? AppButton(
              register == null
                  ? 'Take the register for $classId'
                  : 'Correct the register for $classId',
              icon: Feature.register.icon,
              wide: true,
              kind: register == null ? ButtonKind.primary : ButtonKind.soft,
              onPressed: () => context.open(Feature.register, arg: classId),
            )
          : null,
      children: steady(context, [
        if (classes.length > 1)
          Padding(
            padding: const EdgeInsets.only(bottom: 22),
            child: Choices<String>(
              options: [for (final c in classes) (c, c)],
              value: classId,
              wrap: true,
              onChanged: (c) => setState(() => _picked = c),
            ),
          ),
        KeyedSubtree(
          key: ValueKey(classId),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              _ClassToday(classId: classId, register: register, today: today),
              _ClassTerm(classId),
            ],
          ),
        ),
      ]),
    );
  }
}

class _ClassToday extends StatelessWidget {
  const _ClassToday({
    required this.classId,
    required this.register,
    required this.today,
  });

  final String classId;
  final Register? register;
  final DateTime today;

  @override
  Widget build(BuildContext context) {
    final type = context.type;
    final directory = context.watch<DirectoryStore>();
    final me = context.watch<SessionStore>().me;
    final register = this.register;
    final size = directory.studentsIn(classId).length;
    if (register == null) {
      final teacher = classTeacher(directory, directory.classById(classId));
      return Row(
        children: [
          IconMark(
            isSchoolDay(today)
                ? Symbols.pending_actions_rounded
                : Symbols.weekend_rounded,
            quiet: true,
            size: 56,
          ),
          const SizedBox(width: 16),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  isSchoolDay(today)
                      ? 'Not taken yet today'
                      : 'No school today',
                  style: type.title,
                ),
                const SizedBox(height: 2),
                Text(
                  !isSchoolDay(today)
                      ? 'Registers are taken on school days.'
                      : teacher == null
                      ? 'Whoever teaches $classId can take it.'
                      : teacher.id == me.id
                      ? 'Your ${Fmt.count(size, 'student')} are waiting for '
                            'their register.'
                      : '${teacher.displayName} takes this register.',
                  style: type.small,
                ),
              ],
            ),
          ),
        ],
      );
    }
    final sum = context.watch<AttendanceStore>().onDate(
      today,
      classId: classId,
    );
    final away = [
      for (final s in directory.studentsIn(classId))
        if (register.marks[s.id] case final mark?
            when mark != AttendanceMark.present)
          (s, mark),
    ];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        MergeSemantics(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              CountUp(
                sum.present + sum.late,
                style: type.figure.copyWith(fontSize: 54),
              ),
              Text('of $size in school today', style: type.body),
            ],
          ),
        ),
        const SizedBox(height: 16),
        MarkShare(sum),
        const SizedBox(height: 8),
        Text(
          'Taken at ${context.fmt.time(register.takenAt)} by '
          '${directory.nameOf(register.takenBy)}',
          style: type.caption,
        ),
        if (away.isNotEmpty)
          Section(
            title: 'Late or away today',
            child: Rows(
              indent: 58,
              children: [
                for (final (s, mark) in away)
                  RowTile(
                    leading: Avatar(s),
                    title: s.name,
                    trailing: Tag(mark.label, icon: mark.icon, tone: mark.tone),
                    onTap: () => context.open(Feature.attendance, arg: s.id),
                  ),
              ],
            ),
          ),
      ],
    );
  }
}

typedef _Term = ({Student student, AttendanceSummary sum});

/// Every student's term, lowest first. Those who have never missed a day need
/// no figures, so they stand together at the end.
class _ClassTerm extends StatelessWidget {
  const _ClassTerm(this.classId);

  final String classId;

  @override
  Widget build(BuildContext context) {
    final attendance = context.watch<AttendanceStore>();
    final term = [
      for (final s in context.watch<DirectoryStore>().studentsIn(classId))
        (student: s, sum: attendance.summary(s.id)),
    ]..sort((a, b) => a.sum.rate.compareTo(b.sum.rate));
    final low = term.where((e) => e.sum.rate < lowAttendance).toList();
    final some = term
        .where((e) => e.sum.rate >= lowAttendance && e.sum.rate < 1)
        .toList();
    final full = term.where((e) => e.sum.rate == 1).toList();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (low.isNotEmpty)
          Section(
            title: '${low.length} under 90% this term',
            child: Rows(
              indent: 58,
              children: [for (final e in low) _TermRow(e, low: true)],
            ),
          ),
        if (some.isNotEmpty)
          Section(
            title: '${some.length} missed a few days',
            child: Rows(
              indent: 58,
              children: [for (final e in some) _TermRow(e, low: false)],
            ),
          ),
        if (full.isNotEmpty)
          Section(
            title: full.length == term.length
                ? 'Nobody has missed a day'
                : '${Fmt.count(full.length, 'has', 'have')} not missed a day',
            child: _Faces([for (final e in full) e.student]),
          ),
      ],
    );
  }
}

class _TermRow extends StatelessWidget {
  const _TermRow(this.entry, {required this.low});

  final _Term entry;
  final bool low;

  @override
  Widget build(BuildContext context) {
    final p = context.colors;
    final type = context.type;
    final (:student, :sum) = entry;
    return RowTile(
      leading: Avatar(student),
      title: student.name,
      subtitleWidget: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            'Missed ${sum.absent + sum.excused} of ${Fmt.count(sum.days, 'day')}',
            style: type.small,
          ),
          const SizedBox(height: 7),
          ExcludeSemantics(
            child: ProgressLine(
              sum.rate,
              height: 6,
              color: low ? p.warn : p.series.first,
            ),
          ),
        ],
      ),
      trailing: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (low) ...[
            Icon(Symbols.warning_rounded, size: 18, fill: 1, color: p.warnText),
            const SizedBox(width: 5),
          ],
          Text(
            Fmt.percent(sum.rate),
            style: type.number.copyWith(color: low ? p.warnText : null),
          ),
        ],
      ),
      onTap: () => context.open(Feature.attendance, arg: student.id),
    );
  }
}

/// Students side by side, each opening their own page.
class _Faces extends StatelessWidget {
  const _Faces(this.students);

  final List<Student> students;

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, box) {
      final least = MediaQuery.textScalerOf(context).scale(66);
      final across = (box.maxWidth / least).floor().clamp(3, 9);
      return Wrap(
        runSpacing: 14,
        children: [
          for (final s in students)
            SizedBox(
              width: box.maxWidth / across,
              child: Pressable(
                label: s.name,
                excludeChildSemantics: true,
                onTap: () => context.open(Feature.attendance, arg: s.id),
                child: Column(
                  children: [
                    Avatar(s, size: 46),
                    const SizedBox(height: 5),
                    Text(
                      s.firstName,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: context.type.caption.copyWith(
                        color: context.colors.ink,
                      ),
                    ),
                  ],
                ),
              ),
            ),
        ],
      );
    },
  );
}
