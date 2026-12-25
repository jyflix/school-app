import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../app/nav.dart';
import '../../core/core.dart';
import '../../data/data.dart';
import 'approval_pile.dart';
import 'day_range.dart';
import 'family_bits.dart';
import 'leave_changes.dart';
import 'leave_letter.dart';
import 'leave_page.dart';
import 'leave_words.dart';

/// Requests for time off waiting on this person, and what they decided.
class ApprovalsPage extends StatefulWidget {
  const ApprovalsPage({super.key, this.id});

  /// A request to put on top of the pile, or to show if it is decided.
  final String? id;

  @override
  State<ApprovalsPage> createState() => _ApprovalsPageState();
}

class _ApprovalsPageState extends State<ApprovalsPage> {
  /// Settled when the page opens. Deciding the linked letter here must not
  /// swap the pile for its own page.
  late final _opensDecided = switch (widget.id) {
    null => false,
    final id =>
      context.read<LeaveStore>().request(id)?.status != LeaveStatus.pending,
  };

  @override
  Widget build(BuildContext context) {
    final id = widget.id;
    if (id != null && _opensDecided) return _DecidedPage(id);
    final me = context.watch<SessionStore>().me;
    final mine = context.watch<LeaveStore>().forApprover(me.id);
    final waiting =
        [
          for (final r in mine)
            if (r.status == LeaveStatus.pending) r,
        ]..sort((a, b) {
          if (a.id == id || b.id == id) return a.id == id ? -1 : 1;
          return a.from.compareTo(b.from);
        });
    final decided = [
      for (final r in mine)
        if (r.status != LeaveStatus.pending) r,
    ]..sort((a, b) => b.decidedAt!.compareTo(a.decidedAt!));

    return PageFrame(
      title: Feature.approvals.title,
      subtitle: switch (waiting.length) {
        0 => 'Nothing waiting',
        1 => '1 request waiting',
        final n => '$n requests waiting',
      },
      children: [
        Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const SizedBox(height: 8),
            ApprovalPile(waiting),
            if (waiting.isEmpty)
              const EmptyState(
                title: 'All answered',
                message: 'New requests for time off land here.',
              ),
          ],
        ),
        FoldingColumn(
          children: [
            if (decided.isNotEmpty)
              Section(
                key: const ValueKey('decided'),
                title: 'Decided',
                child: Rows.folding(
                  indent: 58,
                  children: [
                    for (final r in decided) _Decided(r, key: ValueKey(r.id)),
                  ],
                ),
              ),
          ],
        ),
      ],
    );
  }
}

class _Decided extends StatelessWidget {
  const _Decided(this.request, {super.key});

  final LeaveRequest request;

  @override
  Widget build(BuildContext context) {
    final directory = context.watch<DirectoryStore>();
    return RowTile(
      leading: Avatar(directory.find(request.personId)),
      title: directory.nameOf(request.personId),
      subtitle:
          '${daysAway(request)}, ${rangeShort(context, daysOff(request))}',
      trailing: LeaveTag(request.status),
      onTap: () =>
          context.push(_DecidedPage(request.id), name: Feature.approvals.name),
    );
  }
}

/// A letter that has its stamp.
class _DecidedPage extends StatelessWidget {
  const _DecidedPage(this.id);

  final String id;

  @override
  Widget build(BuildContext context) {
    final request = context.watch<LeaveStore>().request(id);
    final me = context.watch<SessionStore>().me;
    if (request == null || request.approverId != me.id) {
      return const GonePage(
        Feature.approvals,
        title: 'That request is not here any more',
        message:
            'It was withdrawn, or someone else looks after it now. Anything '
            'still waiting for you is under Approvals.',
      );
    }
    final asker = context.watch<DirectoryStore>().find(request.requestedBy);
    return PageFrame(
      title: request.status == LeaveStatus.approved
          ? 'You approved this'
          : 'You declined this',
      children: [
        LeaveLetter(
          request,
          foot: Align(
            alignment: AlignmentDirectional.centerEnd,
            child: Padding(
              padding: const EdgeInsets.only(right: 4, bottom: 6),
              child: DecisionStamp(request),
            ),
          ),
        ),
        if (request.reply.isNotEmpty)
          Section(
            title: 'What you wrote',
            child: Text(
              request.reply,
              style: context.type.pen.copyWith(color: context.colors.ink),
            ),
          ),
        if (asker != null && asker.id != me.id)
          Padding(
            padding: const EdgeInsets.only(top: 22),
            child: AppButton(
              'Message ${asker.displayName}',
              wide: true,
              kind: ButtonKind.soft,
              icon: Symbols.chat_bubble_rounded,
              onPressed: () => chatWith(context, asker.id),
            ),
          ),
        LeaveChange(request),
      ],
    );
  }
}
