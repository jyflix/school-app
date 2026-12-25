import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../app/contact.dart';
import '../../app/nav.dart';
import '../../app/people.dart';
import '../../core/core.dart';
import '../../data/data.dart';

/// How many times a student has been late since the first of the month.
int lateThisMonth(BuildContext context, String studentId) {
  final today = context.read<SchoolClock>().today;
  return context
      .read<AttendanceStore>()
      .summary(studentId, from: DateTime(today.year, today.month), to: today)
      .late;
}

/// Why nobody can be late right now, or null once school has started.
String? nobodyLateYet(BuildContext context) {
  final (open, minute) = context.select(
    (SchoolClock c) => (isSchoolDay(c.today), c.minuteOfDay),
  );
  if (!open) return 'There is no school today.';
  if (minute > TimetableStore.dayStart) return null;
  return 'The first bell is at '
      '${context.fmt.minute(TimetableStore.dayStart)}. Nobody is late yet.';
}

/// How long after the first bell someone came in: `44 min late`.
String minutesLate(DateTime at) =>
    '${Fmt.minutes(at.hour * 60 + at.minute - TimetableStore.dayStart)} late';

/// Opens a student's lateness this month, with the people worth a quiet word.
Future<void> showLateness(BuildContext context, Student student) => showSheet(
  context,
  title: student.name,
  message: describe(context, student),
  builder: (_) => _Lateness(student),
);

class _Lateness extends StatelessWidget {
  const _Lateness(this.student);

  final Student student;

  @override
  Widget build(BuildContext context) {
    final attendance = context.watch<AttendanceStore>();
    final desk = context.watch<FrontDeskStore>();
    final directory = context.watch<DirectoryStore>();
    final today = context.select((SchoolClock c) => c.today);
    final days = attendance.schoolDays(
      from: DateTime(today.year, today.month),
      to: today,
    );
    final marks = [for (final d in days) attendance.markFor(student.id, d)];
    final late = marks.where((m) => m == AttendanceMark.late).length;
    final name = student.firstName;
    // The last thing logged here, unless they were seen elsewhere since.
    final entry = switch (desk.lastSeen(student.id, today)) {
      InSchool(from: Collected() || SentHome()) => (
        undo: () => desk.undoReturn(
          desk.returnsOn(today).firstWhere((r) => r.studentId == student.id).id,
        ),
        then:
            '$name counts as gone again. If the family or the class teacher '
            'has read that $name is back, they are told it was a mistake.',
      ),
      _ => switch (attendance.arrivalOf(student.id, today)) {
        final late? => (
          undo: () => desk.undoLate(late.id),
          then:
              'The register says what it said before. If the family has read '
              'that $name was late, they are told it was a mistake.',
        ),
        null => null,
      },
    };
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          late == 0
              ? 'Not late this month'
              : 'Late on $late of ${Fmt.count(days.length, 'school day')} '
                    'this month',
          style: context.type.heading,
        ),
        const SizedBox(height: 12),
        Wrap(
          spacing: 7,
          runSpacing: 7,
          children: [
            for (final (i, d) in days.indexed)
              _Day(d, late: marks[i] == AttendanceMark.late),
          ],
        ),
        const SizedBox(height: 20),
        Rows(
          indent: 58,
          children: [
            _Reach(
              directory.homeroomTeacherOf(student.id),
              as: classLeadRole(
                directory,
                directory.classById(student.classId),
              ),
            ),
            for (final g in directory.guardiansOf(student.id))
              _Reach(g, as: g.relation),
          ],
        ),
        if (entry != null) ...[
          const SizedBox(height: 12),
          AppButton(
            'Logged by mistake',
            kind: ButtonKind.plain,
            onPressed: () async {
              final sure = await confirm(
                context,
                title: 'Take $name off the log?',
                message: entry.then,
                action: 'Take off the log',
                cancel: 'Keep it',
                danger: true,
              );
              if (!sure || !context.mounted) return;
              entry.undo();
              Haptic.success(context);
              Toast.show(context, "$name's entry is gone");
              Navigator.pop(context);
            },
          ),
        ],
      ],
    );
  }
}

/// A school day, filled in when the student was late.
class _Day extends StatelessWidget {
  const _Day(this.date, {required this.late});

  final DateTime date;
  final bool late;

  @override
  Widget build(BuildContext context) {
    final p = context.colors;
    return Semantics(
      label: '${context.fmt.shortDate(date)}, ${late ? 'late' : 'not late'}',
      excludeSemantics: true,
      child: Container(
        width: 38,
        height: 38,
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: late ? p.accent : null,
          border: Border.all(color: late ? p.accent : p.line, width: 1.5),
          borderRadius: BorderRadius.circular(11),
        ),
        child: Text(
          '${date.day}',
          textScaler: TextScaler.noScaling,
          style: context.type.number.copyWith(
            fontSize: 15.5,
            color: late ? p.onAccent : p.inkSoft,
          ),
        ),
      ),
    );
  }
}

class _Reach extends StatelessWidget {
  const _Reach(this.person, {required this.as});

  final Person person;
  final String as;

  @override
  Widget build(BuildContext context) => PersonTile(
    person,
    subtitle: as,
    trailing: Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        RoundButton(
          icon: Symbols.chat_rounded,
          label: 'Chat with ${person.displayName}',
          color: context.colors.accent,
          onTap: () {
            final me = context.read<SessionStore>().me;
            final thread = context.read<ChatStore>().openWith(me.id, person.id);
            context.open(Feature.chat, arg: thread.id);
          },
        ),
        RoundButton(
          icon: Symbols.call_rounded,
          label: 'Call ${person.displayName}',
          color: context.colors.accent,
          onTap: () => callNumber(context, person.phone),
        ),
      ],
    ),
  );
}
