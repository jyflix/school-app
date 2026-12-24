import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../app/nav.dart';
import '../../core/core.dart';
import '../../data/data.dart';
import 'slip_new.dart';
import 'slip_replies.dart';
import 'slip_words.dart';

/// Slips a teacher or the principal can follow, with how the replies stand.
class StaffSlips extends StatelessWidget {
  const StaffSlips({super.key});

  @override
  Widget build(BuildContext context) {
    final me = context.watch<SessionStore>().me;
    final today = context.select((SchoolClock c) => c.today);
    final directory = context.watch<DirectoryStore>();
    final forms = [
      for (final f in context.watch<FamilyStore>().forms)
        if (SlipScope.canSee(directory, me, f)) f,
    ];
    final open = [
      for (final f in forms)
        if (!f.dueOn.isBefore(today)) f,
    ]..sort((a, b) => a.dueOn.compareTo(b.dueOn));
    final closed = [
      for (final f in forms)
        if (f.dueOn.isBefore(today)) f,
    ]..sort((a, b) => b.dueOn.compareTo(a.dueOn));

    return PageFrame(
      title: Feature.consents.title,
      bottom: AppButton(
        'New slip',
        wide: true,
        icon: Symbols.edit_document_rounded,
        onPressed: () =>
            context.push(const NewSlip(), name: Feature.consents.name),
      ),
      children: [
        if (forms.isEmpty)
          const EmptyState(
            title: 'No slips yet',
            message:
                'Write one when you need permission from families. Their '
                'answers show up here.',
          )
        else if (open.isEmpty)
          const EmptyState(
            title: 'No open slips',
            message: 'Everything you sent is closed. The replies are below.',
            compact: true,
          )
        else
          Section(
            title: 'Collecting replies',
            top: 6,
            child: Rows(children: [for (final f in open) _Form(f)]),
          ),
        if (closed.isNotEmpty)
          Section(
            title: 'Closed',
            child: Rows(children: [for (final f in closed) _Form(f)]),
          ),
      ],
    );
  }
}

class _Form extends StatelessWidget {
  const _Form(this.form);

  final ConsentForm form;

  @override
  Widget build(BuildContext context) {
    final type = context.type;
    final me = context.watch<SessionStore>().me;
    final directory = context.watch<DirectoryStore>();
    final scope = SlipScope.of(context, form);
    return Pressable(
      onTap: () =>
          context.push(SlipReplies(form.id), name: Feature.consents.name),
      dip: .985,
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(child: Text(form.title, style: type.heading)),
                Padding(
                  padding: const EdgeInsets.only(top: 1),
                  child: Icon(
                    Symbols.chevron_right_rounded,
                    size: 22,
                    color: context.colors.inkFaint,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 2),
            Text(
              [
                scope.classes,
                if (form.createdBy != me.id)
                  'from ${directory.nameOf(form.createdBy)}',
              ].join(', '),
              style: type.small,
            ),
            const SizedBox(height: 10),
            Align(
              alignment: AlignmentDirectional.centerStart,
              child: SlipDue(form.dueOn),
            ),
            const SizedBox(height: 14),
            RepliesBar(scope),
          ],
        ),
      ),
    );
  }
}
