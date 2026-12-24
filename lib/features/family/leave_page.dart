import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../app/nav.dart';
import '../../core/core.dart';
import '../../data/data.dart';
import 'approvals_page.dart';
import 'day_range.dart';
import 'family_bits.dart';
import 'leave_form.dart';
import 'leave_letter.dart';
import 'leave_words.dart';
import 'letter_paper.dart';

/// Requests for time off and what became of them.
class LeavePage extends StatelessWidget {
  const LeavePage({super.key});

  @override
  Widget build(BuildContext context) {
    final me = context.watch<SessionStore>().me;
    final today = context.select((SchoolClock c) => c.today);
    final all = context.watch<LeaveStore>().madeBy(me.id);
    final ahead = [
      for (final r in all)
        if (!r.to.isBefore(today)) r,
    ]..sort((a, b) => a.from.compareTo(b.from));
    final behind = [
      for (final r in all)
        if (r.to.isBefore(today)) r,
    ];
    void ask() => context.push(const LeaveForm(), name: Feature.leave.name);
    final parent = me is Guardian;

    return PageFrame(
      title: Feature.leave.title,
      bottom: AppButton(
        'Ask for time off',
        wide: true,
        icon: Symbols.edit_calendar_rounded,
        onPressed: ask,
      ),
      children: [
        if (all.isEmpty)
          EmptyState(
            title: 'No time off yet',
            message: parent
                ? 'Ask for a day off, or explain an absence. The reply from '
                      'the class teacher shows up here.'
                : 'Ask for a day off and the reply shows up here.',
          )
        else if (ahead.isEmpty)
          EmptyState(
            title: 'Nothing coming up',
            message: parent
                ? 'Ask for a day off, or explain an absence, and it shows up '
                      'here.'
                : 'Ask for a day off and it shows up here.',
            compact: true,
          )
        else
          for (final (i, r) in ahead.indexed)
            Padding(
              padding: EdgeInsets.only(top: i == 0 ? 0 : 12),
              child: _Ahead(r),
            ),
        if (behind.isNotEmpty)
          Section(
            title: 'Earlier',
            child: Rows(
              indent: 66,
              children: [for (final r in behind) _Behind(r)],
            ),
          ),
      ],
    );
  }
}

void _openRequest(BuildContext context, LeaveRequest r) =>
    context.push(LeaveRequestPage(r.id), name: Feature.leave.name);

/// A request whose days are still to come, or are now.
class _Ahead extends StatelessWidget {
  const _Ahead(this.request);

  final LeaveRequest request;

  @override
  Widget build(BuildContext context) {
    final type = context.type;
    final person = context.watch<DirectoryStore>().find(request.personId);
    final me = context.watch<SessionStore>().me;
    return Panel(
      onTap: () => _openRequest(context, request),
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              if (person != null && person.id != me.id) ...[
                Avatar(person, size: 28),
                const SizedBox(width: 9),
                Expanded(child: Text(person.firstName, style: type.heading)),
              ] else
                Expanded(child: Text(request.kind.label, style: type.heading)),
              LeaveTag(request.status),
            ],
          ),
          const SizedBox(height: 14),
          RangeFigure((from: request.from, to: request.to)),
          const SizedBox(height: 12),
          Text(
            request.reason,
            style: type.small,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
          ),
        ],
      ),
    );
  }
}

class _Behind extends StatelessWidget {
  const _Behind(this.request);

  final LeaveRequest request;

  @override
  Widget build(BuildContext context) {
    final person = context.watch<DirectoryStore>().find(request.personId);
    final me = context.watch<SessionStore>().me;
    final range = (from: request.from, to: request.to);
    return RowTile(
      leading: DateLeaf(request.from, quiet: true),
      title: [
        if (person != null && person.id != me.id) person.firstName,
        Fmt.count(request.schoolDays, 'day'),
      ].join(', '),
      subtitle: '${rangeShort(context, range)}. ${request.reason}',
      trailing: LeaveTag(request.status),
      onTap: () => _openRequest(context, request),
    );
  }
}

/// One request: the letter, the stamp on it, and the reply.
class LeaveRequestPage extends StatelessWidget {
  const LeaveRequestPage(this.id, {super.key});

  final String id;

  @override
  Widget build(BuildContext context) {
    final request = context.watch<LeaveStore>().request(id);
    final me = context.watch<SessionStore>().me;
    final directory = context.watch<DirectoryStore>();
    // A link to a request goes to whoever asked, or to whoever decides. It can
    // be withdrawn, or pass to the new class teacher, before it is opened.
    if (request == null ||
        (request.requestedBy != me.id && request.approverId != me.id)) {
      if (me.role == Role.teacher || me.role == Role.admin) {
        return const GonePage(
          Feature.approvals,
          title: 'That request is not here any more',
          message:
              'It was withdrawn, or someone else looks after it now. Anything '
              'still waiting for you is under Approvals.',
        );
      }
      return const GonePage(
        Feature.leave,
        title: 'That request is gone',
        message:
            'It was withdrawn, or it never arrived. Your other requests '
            'are under Time off.',
      );
    }
    // The link to a new request goes to whoever decides it.
    if (request.approverId == me.id && request.requestedBy != me.id) {
      return ApprovalsPage(id: id);
    }
    final approver = directory.find(request.approverId);
    // What it set in motion depends on the register and the timetable.
    context.watch<AttendanceStore>();
    context.watch<TimetableStore>();
    final waiting = request.status == LeaveStatus.pending;

    return PageFrame(
      title: switch (request.status) {
        LeaveStatus.pending => 'Waiting for a reply',
        LeaveStatus.approved => 'Approved',
        LeaveStatus.declined => 'Not approved',
      },
      children: [
        LeaveLetter(
          request,
          foot: waiting
              ? Align(
                  alignment: AlignmentDirectional.centerEnd,
                  child: StampBox(
                    'With ${approver?.displayName ?? 'the school'}',
                  ),
                )
              : Align(
                  alignment: AlignmentDirectional.centerEnd,
                  child: Padding(
                    padding: const EdgeInsets.only(right: 4, bottom: 6),
                    child: DecisionStamp(request),
                  ),
                ),
        ),
        if (!waiting) _Reply(request, approver),
        if (waiting)
          Padding(
            padding: const EdgeInsets.only(top: 18),
            child: AppButton(
              'Withdraw this request',
              wide: true,
              kind: ButtonKind.soft,
              onPressed: () => _withdraw(context, request),
            ),
          )
        else if (approver != null && approver.id != me.id)
          Padding(
            padding: const EdgeInsets.only(top: 18),
            child: AppButton(
              'Message ${approver.displayName}',
              wide: true,
              kind: ButtonKind.soft,
              icon: Symbols.chat_bubble_rounded,
              onPressed: () => chatWith(context, approver.id),
            ),
          ),
        if (request.status == LeaveStatus.approved)
          if (context.read<LeaveStore>().effectOf(request) case final line?)
            Padding(
              padding: const EdgeInsets.only(top: 14),
              child: Text(
                line,
                style: context.type.small,
                textAlign: TextAlign.center,
              ),
            ),
      ],
    );
  }

  Future<void> _withdraw(BuildContext context, LeaveRequest request) async {
    final days = rangeInWords(context, (from: request.from, to: request.to));
    final sure = await confirm(
      context,
      title: 'Withdraw this request?',
      message: 'The school will no longer see it. You can ask again for $days.',
      action: 'Withdraw',
      cancel: 'Keep it',
      danger: true,
    );
    if (!sure || !context.mounted) return;
    final leave = context.read<LeaveStore>();
    final route = ModalRoute.of(context);
    Toast.show(context, 'Request withdrawn');
    if (Navigator.of(context).canPop()) {
      // Goes once this page is out of sight, so it never shows as missing.
      Navigator.of(context).pop();
      await route?.completed;
    }
    leave.withdraw(request.id);
  }
}

/// The decision, stamped, with the day it was made.
class DecisionStamp extends StatelessWidget {
  const DecisionStamp(this.request, {super.key});

  final LeaveRequest request;

  @override
  Widget build(BuildContext context) {
    final p = context.colors;
    final yes = request.status == LeaveStatus.approved;
    return Stamp(
      yes ? 'APPROVED' : 'DECLINED',
      detail: request.decidedAt == null
          ? null
          : context.fmt.shortDate(request.decidedAt!),
      color: yes ? p.goodText : p.badText,
      size: 25,
      angle: -.08,
    );
  }
}

/// What the approver wrote back, in their own hand.
class _Reply extends StatelessWidget {
  const _Reply(this.request, this.approver);

  final LeaveRequest request;
  final Person? approver;

  @override
  Widget build(BuildContext context) {
    final type = context.type;
    final name = approver?.displayName ?? 'The school';
    return Section(
      title: 'Reply',
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Avatar(approver, size: 40),
          const SizedBox(width: 13),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                if (request.reply.isEmpty)
                  Text(
                    request.status == LeaveStatus.approved
                        ? '$name said yes.'
                        : '$name said no and gave no reason. Send a message '
                              'to talk it over.',
                    style: type.body,
                  )
                else
                  Text(
                    request.reply,
                    style: type.pen.copyWith(color: context.colors.ink),
                  ),
                const SizedBox(height: 2),
                Text(
                  request.reply.isEmpty
                      ? context.fmt.dayTime(request.decidedAt!)
                      : '$name, ${context.fmt.dayInline(request.decidedAt!)}',
                  style: type.caption,
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
