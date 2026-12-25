import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../app/close_page.dart';
import '../../core/core.dart';
import '../../data/data.dart';
import 'decline_sheet.dart';

/// What can still change about a request that has been answered, quietly at the
/// end of its page. Whoever is off, or answers for a child who is, can call it
/// off or be back early. Whoever decided can change their mind, or say that
/// someone is back.
class LeaveChange extends StatelessWidget {
  const LeaveChange(this.request, {super.key});

  final LeaveRequest request;

  @override
  Widget build(BuildContext context) {
    final leave = context.watch<LeaveStore>();
    // What is still possible depends on the time and on the register.
    context.watch<AttendanceStore>();
    context.select(
      (SchoolClock c) => (
        c.today,
        c.minuteOfDay >= TimetableStore.dayStart,
        c.minuteOfDay >= TimetableStore.dayEnd,
      ),
    );
    final person = context.watch<DirectoryStore>().find(request.personId);
    // Nothing changes any more for someone who has left the school.
    if (person == null || !person.active) return const SizedBox.shrink();
    final asked = context.watch<SessionStore>().me.id == request.requestedBy;
    final (label, change, kind) = switch (request.status) {
      LeaveStatus.approved when leave.returnDays(request).isNotEmpty => (
        'Back early',
        _comeBack,
        ButtonKind.soft,
      ),
      LeaveStatus.approved when asked && leave.canCancel(request) => (
        'Cancel this time off',
        _cancel,
        ButtonKind.danger,
      ),
      LeaveStatus.approved
          when !asked && leave.canDecide(request, approve: false) =>
        ('Decline after all', _decline, ButtonKind.danger),
      LeaveStatus.declined
          when !asked && leave.canDecide(request, approve: true) =>
        ('Approve after all', _approve, ButtonKind.soft),
      _ => ('', null, ButtonKind.plain),
    };
    if (change == null) return const SizedBox.shrink();
    return Padding(
      padding: const EdgeInsets.only(top: 30),
      child: Align(
        alignment: AlignmentDirectional.centerStart,
        child: AppButton(
          label,
          kind: kind,
          small: true,
          onPressed: () => change(context),
        ),
      ),
    );
  }

  /// What happens once someone is in school again from [day] on, which [when]
  /// says in words, and who is told.
  String _inSchool(BuildContext context, DateTime day, String when) {
    final directory = context.read<DirectoryStore>();
    final leave = context.read<LeaveStore>();
    final me = context.read<SessionStore>().me.id;
    final person = directory.person(request.personId);
    final self = person.id == me;
    final covered = leave.hasCover(request, from: day);
    final told = [
      if (request.requestedBy != me)
        directory.nameOf(request.requestedBy)
      else if (leave.approverFor(person) case final approver
          when approver.id != me)
        approver.displayName,
      if (covered) 'anyone covering for ${self ? 'you' : 'them'}',
    ];
    return [
      if (person is Student) '${person.firstName} is expected in school $when.',
      if (leave.lunchesOff(request, from: day) case final off
          when off.isNotEmpty)
        off.length == 1
            ? 'The lunch that was cancelled is ordered again.'
            : 'The lunches that were cancelled are ordered again.',
      if (covered)
        self
            ? 'Your lessons $when are yours again.'
            : 'Their lessons $when are theirs again.',
      if (told.isNotEmpty)
        '${Fmt.list(told)} ${told.length == 1 ? 'is' : 'are'} told.',
    ].join(' ');
  }

  Future<void> _comeBack(BuildContext context) async {
    final leave = context.read<LeaveStore>();
    final me = context.read<SessionStore>().me.id;
    final person = context.read<DirectoryStore>().person(request.personId);
    final days = leave.returnDays(request);
    final day = days.length == 1
        ? days.single
        : await pickDay(
            context,
            title: switch (person) {
              _ when person.id == me => 'When are you back?',
              Student(:final firstName) => 'When is $firstName back?',
              _ => 'When is ${person.displayName} back?',
            },
            value: days.first,
            first: days.first,
            last: days.last,
            schoolDaysOnly: true,
          );
    if (day == null || !context.mounted) return;
    final now = sameDay(day, context.fmt.now);
    final sure = await confirm(
      context,
      title: now ? 'Back today?' : 'Back on ${context.fmt.weekday(day)}?',
      message: _inSchool(context, day, 'from ${now ? 'now' : 'then'} on'),
      action: 'Back early',
      cancel: 'Keep it as it is',
    );
    if (!sure || !context.mounted) return;
    if (leave.comeBack(request.id, day, by: me)) {
      Haptic.success(context);
    } else {
      final then = context.fmt.weekday(day);
      Toast.problem(context, 'Too late to be back on $then.');
    }
  }

  Future<void> _cancel(BuildContext context) async {
    final leave = context.read<LeaveStore>();
    final sure = await confirm(
      context,
      title: 'Cancel this time off?',
      message: _inSchool(
        context,
        request.from,
        request.schoolDays == 1 ? 'on that day' : 'on those days',
      ),
      action: 'Cancel this time off',
      cancel: 'Keep it',
      danger: true,
    );
    if (!sure || !context.mounted) return;
    if (!leave.canCancel(request)) return _tooLate(context);
    Toast.show(context, 'Time off cancelled');
    await closeThen(context, () => leave.cancel(request.id));
  }

  Future<void> _decline(BuildContext context) async {
    final leave = context.read<LeaveStore>();
    final reply = await askWhyNot(context, request);
    if (reply == null || !context.mounted) return;
    if (!leave.canDecide(request, approve: false)) return _tooLate(context);
    leave.decide(request.id, approve: false, reply: reply);
  }

  /// For an answer given only after the days off had started.
  void _tooLate(BuildContext context) =>
      Toast.problem(context, 'Too late. The time off has begun.');

  Future<void> _approve(BuildContext context) async {
    final directory = context.read<DirectoryStore>();
    final person = directory.person(request.personId);
    final sure = await confirm(
      context,
      title: 'Approve it after all?',
      message: [
        if (person is Student)
          '${person.firstName} is marked as excused.'
        else if (person.role == Role.teacher &&
            !request.to.isBefore(dayOf(context.fmt.now)))
          'The lessons they miss are listed for cover.',
        '${directory.nameOf(request.requestedBy)} is told.',
      ].join(' '),
      action: 'Approve',
      cancel: 'Leave it declined',
    );
    if (!sure || !context.mounted) return;
    Haptic.success(context);
    context.read<LeaveStore>().decide(request.id, approve: true);
  }
}
