import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../app/nav.dart';
import '../../core/core.dart';
import '../../data/data.dart';
import 'family_bits.dart';
import 'ink.dart';
import 'letter_paper.dart';
import 'slip_letter.dart';
import 'slip_page.dart';
import 'slip_words.dart';

/// The answer a parent gave: stamped, with their signature, and what is next.
class SlipAnswer extends StatelessWidget {
  const SlipAnswer({
    super.key,
    required this.form,
    required this.child,
    required this.answer,
    required this.onChange,
  });

  final ConsentForm form;
  final Student child;
  final Consent answer;

  /// Null once the slip is closed.
  final VoidCallback? onChange;

  @override
  Widget build(BuildContext context) {
    final p = context.colors;
    final type = context.type;
    final directory = context.watch<DirectoryStore>();
    final teacher = directory.nameOf(form.createdBy);
    final signer = directory.nameOf(answer.signedBy);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(form.title, style: type.heading),
        const SizedBox(height: 14),
        LetterPaper(
          striped: false,
          padding: const EdgeInsets.fromLTRB(20, 22, 20, 18),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Center(
                child: Stamp(
                  answer.agreed ? 'AGREED' : 'NOT AGREED',
                  detail: context.fmt.shortDate(answer.signedAt),
                  color: answer.agreed ? p.goodText : p.badText,
                  size: answer.agreed ? 36 : 30,
                  angle: -.07,
                ),
              ),
              const SizedBox(height: 14),
              Align(
                alignment: AlignmentDirectional.centerStart,
                child: SignatureLine(
                  name: signer,
                  on: answer.signedAt,
                  child: Signature(strokesOf(answer.signature)),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 14),
        Semantics(
          liveRegion: true,
          child: Text(
            answer.agreed
                ? '$teacher knows that ${child.firstName} may take part.'
                : '$teacher knows that you said no for ${child.firstName}.',
            style: type.body,
          ),
        ),
        if (onChange != null) ...[
          const SizedBox(height: 4),
          Text(
            'You can change your answer until '
            '${context.fmt.weekday(form.dueOn)}.',
            style: type.small,
          ),
          const SizedBox(height: 14),
          AppButton(
            'Change my answer',
            wide: true,
            kind: ButtonKind.soft,
            onPressed: onChange,
          ),
        ],
        _Next(except: form.id),
        Section(
          title: 'What you signed',
          child: SlipLetter(form, student: child),
        ),
      ],
    );
  }
}

/// The next slip still waiting for this parent, if there is one.
class _Next extends StatelessWidget {
  const _Next({required this.except});

  final String except;

  @override
  Widget build(BuildContext context) {
    final me = context.watch<SessionStore>().me;
    final family = context.watch<FamilyStore>();
    final waiting = [
      for (final c in context.watch<DirectoryStore>().childrenOf(me.id))
        for (final f in family.unsigned(c.id)) (form: f, child: c),
    ]..sort((a, b) => a.form.dueOn.compareTo(b.form.dueOn));
    final next = waiting.firstOrNull;
    if (next == null) return const SizedBox.shrink();
    return Padding(
      padding: const EdgeInsets.only(top: 22),
      child: Panel(
        radius: Corners.tile,
        padding: const EdgeInsets.fromLTRB(14, 12, 12, 12),
        onTap: () => Navigator.of(context).pushReplacement(
          MaterialPageRoute<void>(
            builder: (_) =>
                SlipPage(formId: next.form.id, studentId: next.child.id),
            settings: RouteSettings(name: Feature.consents.name),
          ),
        ),
        child: Row(
          children: [
            Avatar(next.child, size: 36),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Still to sign for ${next.child.firstName}',
                    style: context.type.small,
                  ),
                  Text(next.form.title, style: context.type.row),
                ],
              ),
            ),
            Icon(
              Symbols.chevron_right_rounded,
              color: context.colors.inkFaint,
              size: 22,
            ),
          ],
        ),
      ),
    );
  }
}

/// A slip nobody answered in time.
class SlipClosed extends StatelessWidget {
  const SlipClosed({super.key, required this.form, required this.child});

  final ConsentForm form;
  final Student child;

  @override
  Widget build(BuildContext context) {
    final teacher = context.watch<DirectoryStore>().nameOf(form.createdBy);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Note(
          'This slip closed on ${context.fmt.weekday(form.dueOn)} without an '
          'answer for ${child.firstName}. Send $teacher a message if it still '
          'matters.',
          icon: Symbols.lock_clock_rounded,
          tone: Tone.warn,
          action: 'Message $teacher',
          onAction: () => chatWith(context, form.createdBy),
        ),
        const SizedBox(height: 18),
        SlipLetter(form, student: child),
      ],
    );
  }
}
