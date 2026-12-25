import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../app/nav.dart';
import '../../core/core.dart';
import '../../data/data.dart';
import 'leave_form.dart';

/// Something only a parent can sort out.
@immutable
class ParentTask {
  const ParentTask({
    required this.icon,
    required this.title,
    required this.detail,
    required this.action,
    required this.kind,
    required this.onTap,
    this.late = false,
  });

  final IconData icon;
  final String title;
  final String detail;

  /// What the button says.
  final String action;
  final TaskKind kind;
  final VoidCallback onTap;
  final bool late;

  /// How far back an absence without a reason is still worth asking about.
  static const _lookBack = 5;

  /// How many days ahead a bill starts to matter.
  static const _billsWithin = 7;

  /// What a child needs from their parent now, most pressing first.
  static List<ParentTask> of(BuildContext context, Student child) {
    final fmt = context.fmt;
    // Homework is late from its hour, not from the next day.
    final (today, _) = context.select(
      (SchoolClock c) => (c.today, c.minuteOfDay),
    );
    final attendance = context.watch<AttendanceStore>();
    final leave = context.watch<LeaveStore>();
    final family = context.watch<FamilyStore>();
    final finance = context.watch<FinanceStore>();
    final homework = context.watch<HomeworkStore>();
    final canteen = context.watch<CanteenStore>();
    final me = context.watch<SessionStore>().me;
    final asked = leave.madeBy(me.id).where((r) => r.personId == child.id);

    String dueIn(DateTime due) => due.isBefore(today)
        ? 'was due ${fmt.dayInline(due)}'
        : 'due ${fmt.dayInline(due)}';

    return [
      for (final d in attendance.schoolDays().reversed.take(_lookBack))
        if (attendance.markFor(child.id, d) == AttendanceMark.absent &&
            !attendance.isExcused(child.id, d) &&
            !asked.any((r) => r.covers(d)))
          ParentTask(
            icon: Symbols.event_busy_rounded,
            title: sameDay(d, today)
                ? 'Marked absent today'
                : 'Absent ${fmt.dayInline(d)}',
            detail: 'The school has no reason yet',
            action: 'Explain',
            kind: TaskKind.absence,
            late: true,
            onTap: () => context.push(
              LeaveForm(kind: LeaveKind.sick, day: d),
              name: Feature.leave.name,
            ),
          ),
      for (final f in family.unsigned(child.id))
        ParentTask(
          icon: Feature.consents.icon,
          title: f.title,
          detail: 'Slip to sign by ${fmt.dayInline(f.dueOn)}',
          action: 'Sign',
          kind: TaskKind.slip,
          onTap: () => context.open(Feature.consents, arg: f.id),
        ),
      for (final i in finance.unpaidFor(child.id))
        if (daysBetween(today, i.dueOn) <= _billsWithin)
          ParentTask(
            icon: Feature.fees.icon,
            title: i.title,
            detail: '${fmt.money(i.balance)}, ${dueIn(i.dueOn)}',
            action: 'Pay',
            kind: TaskKind.bill,
            late: i.dueOn.isBefore(today),
            onTap: () => context.open(Feature.fees, arg: i.id),
          ),
      for (final h in homework.openFor(child.id))
        if (homework.statusFor(h, child.id) == HomeworkStatus.overdue)
          ParentTask(
            icon: Feature.homework.icon,
            title: h.title,
            detail:
                'Homework, was due '
                '${sameDay(h.dueOn, today) ? 'at ${fmt.time(h.dueOn)}' : fmt.dayInline(h.dueOn)}',
            action: 'See it',
            kind: TaskKind.homework,
            late: true,
            onTap: () =>
                context.open(Feature.homework, arg: '${h.id}/${child.id}'),
          ),
      if (canteen.balance(child.id) < CanteenStore.lowBalance)
        ParentTask(
          icon: Symbols.account_balance_wallet_rounded,
          title: 'Lunch money is low',
          detail: '${fmt.money(canteen.balance(child.id))} left',
          action: 'Top up',
          kind: TaskKind.lunch,
          onTap: () => context.open(Feature.canteen, arg: child.id),
        ),
    ];
  }
}

/// What a task is about, for the short line about another child.
enum TaskKind {
  absence('an absence to explain', 'absences to explain'),
  slip('a slip to sign', 'slips to sign'),
  bill('a bill to pay', 'bills to pay'),
  homework('homework overdue', 'pieces of homework overdue'),
  lunch('low lunch money', 'low lunch money');

  const TaskKind(this.one, this._many);

  final String one;
  final String _many;

  /// `a slip to sign and 2 bills to pay`.
  static String sum(List<ParentTask> tasks) => Fmt.list([
    for (final k in values)
      if (tasks.where((t) => t.kind == k).length case final n when n > 0)
        n == 1 ? k.one : '$n ${k._many}',
  ]);
}
