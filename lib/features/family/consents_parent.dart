import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../app/nav.dart';
import '../../core/core.dart';
import '../../data/data.dart';
import 'ink.dart';
import 'letter_paper.dart';
import 'slip_page.dart';
import 'slip_words.dart';

/// Slips a parent has to sign, for any of their children, then those answered.
class ParentSlips extends StatelessWidget {
  const ParentSlips({super.key});

  @override
  Widget build(BuildContext context) {
    final me = context.watch<SessionStore>().me;
    final family = context.watch<FamilyStore>();
    final children = context.watch<DirectoryStore>().childrenOf(me.id);
    final waiting = [
      for (final c in children)
        for (final f in family.unsigned(c.id)) (form: f, child: c),
    ]..sort((a, b) => a.form.dueOn.compareTo(b.form.dueOn));
    final done = [
      for (final c in children)
        for (final f in family.formsFor(c.id))
          if (!waiting.any((w) => w.form.id == f.id && w.child.id == c.id))
            (form: f, child: c, answer: f.answerFor(c.id)),
    ]..sort((a, b) => _when(b).compareTo(_when(a)));

    return PageFrame(
      title: Feature.consents.title,
      subtitle: waiting.isEmpty
          ? null
          : '${Fmt.count(waiting.length, 'slip')} to read and sign',
      children: [
        if (waiting.isEmpty)
          EmptyState(
            title: 'Nothing to sign',
            message:
                'When the school needs your permission, the slip shows up '
                'here.',
            compact: done.isNotEmpty,
          )
        else
          Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            spacing: 14,
            children: [
              for (final w in waiting)
                _Waiting(
                  w.form,
                  w.child,
                  key: ValueKey((w.form.id, w.child.id)),
                ),
            ],
          ),
        if (done.isNotEmpty)
          Section(
            title: 'Answered',
            child: Rows(
              indent: 86,
              children: [
                for (final d in done) _Done(d.form, d.child, d.answer),
              ],
            ),
          ),
      ],
    );
  }

  static DateTime _when(
    ({ConsentForm form, Student child, Consent? answer}) d,
  ) => d.answer?.signedAt ?? d.form.dueOn;
}

void _open(BuildContext context, ConsentForm form, Student child) =>
    context.push(
      SlipPage(formId: form.id, studentId: child.id),
      name: Feature.consents.name,
    );

/// A letter waiting to be read, folded so only its start shows.
class _Waiting extends StatelessWidget {
  const _Waiting(this.form, this.child, {super.key});

  final ConsentForm form;
  final Student child;

  @override
  Widget build(BuildContext context) {
    final p = context.colors;
    final type = context.type;
    final from = context.watch<DirectoryStore>().nameOf(form.createdBy);
    return Pressable(
      onTap: () => _open(context, form, child),
      child: LetterPaper(
        padding: const EdgeInsets.fromLTRB(18, 24, 18, 16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Wrap(
              spacing: 10,
              runSpacing: 8,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Avatar(child, size: 28),
                    const SizedBox(width: 8),
                    Text(child.firstName, style: type.row),
                  ],
                ),
                SlipDue(form.dueOn),
              ],
            ),
            const SizedBox(height: 12),
            Text(form.title, style: type.title.copyWith(fontSize: 21)),
            const SizedBox(height: 4),
            Text(
              form.details,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: type.small,
            ),
            const SizedBox(height: 12),
            Wrap(
              alignment: WrapAlignment.spaceBetween,
              crossAxisAlignment: WrapCrossAlignment.center,
              spacing: 12,
              runSpacing: 8,
              children: [
                Text(from, style: type.caption),
                Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(Symbols.draw_rounded, size: 19, color: p.accent),
                    const SizedBox(width: 6),
                    Text(
                      'Read and sign',
                      style: type.label.copyWith(color: p.accent, fontSize: 15),
                    ),
                  ],
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

/// A slip with its answer, beside a small copy of the signature on it.
class _Done extends StatelessWidget {
  const _Done(this.form, this.child, this.answer);

  final ConsentForm form;
  final Student child;

  /// Null when it closed before anyone answered.
  final Consent? answer;

  @override
  Widget build(BuildContext context) {
    final p = context.colors;
    return RowTile(
      leading: SizedBox(
        width: 72,
        height: 50,
        child: LetterPaper(
          striped: false,
          padding: const EdgeInsets.all(8),
          child: answer == null
              ? Icon(Symbols.remove_rounded, color: p.inkFaint)
              : Center(
                  child: Signature(strokesOf(answer!.signature), width: 1.4),
                ),
        ),
      ),
      title: form.title,
      subtitleWidget: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            answer == null
                ? '${child.firstName}, closed ${context.fmt.shortDate(form.dueOn)}'
                : '${child.firstName}, ${context.fmt.dayInline(answer!.signedAt)}',
            style: context.type.small,
          ),
          const SizedBox(height: 6),
          SlipTag(answer),
        ],
      ),
      onTap: () => _open(context, form, child),
    );
  }
}
