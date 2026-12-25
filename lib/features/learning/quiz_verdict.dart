import 'package:material_ui/material_ui.dart';

import '../../core/core.dart';
import '../../data/data.dart';

/// Says how the answer went and why, and offers the next question.
class QuizVerdict extends StatelessWidget {
  const QuizVerdict({
    super.key,
    required this.question,
    required this.choice,
    required this.next,
    required this.onNext,
  });

  final QuizQuestion question;
  final int choice;
  final String next;
  final VoidCallback onNext;

  @override
  Widget build(BuildContext context) {
    final p = context.colors;
    final type = context.type;
    final (text, icon, ink, fill) = choice == question.answer
        ? ('Right', Symbols.check_circle_rounded, p.goodText, p.tint(p.good))
        : choice < 0
        ? (
            'The time ran out',
            Symbols.timer_off_rounded,
            p.warnText,
            p.tint(p.warn, .2),
          )
        : ('Not this one', Symbols.cancel_rounded, p.badText, p.tint(p.bad));
    final side = PageFrame.margin(context);
    return ColoredBox(
      color: fill,
      child: Padding(
        padding: EdgeInsets.fromLTRB(
          side,
          16,
          side,
          14 + MediaQuery.paddingOf(context).bottom,
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            ConstrainedBox(
              constraints: BoxConstraints(
                maxHeight: MediaQuery.heightOf(context) * .3,
              ),
              child: SingleChildScrollView(
                child: Semantics(
                  liveRegion: true,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Icon(icon, size: 26, color: ink, fill: 1),
                          const SizedBox(width: 9),
                          Expanded(
                            child: Text(
                              text,
                              style: type.heading.copyWith(
                                color: ink,
                                fontSize: 20,
                              ),
                            ),
                          ),
                        ],
                      ),
                      if (question.why.isNotEmpty) ...[
                        const SizedBox(height: 6),
                        Text(question.why, style: type.body),
                      ],
                    ],
                  ),
                ),
              ),
            ),
            const SizedBox(height: 14),
            AppButton(next, wide: true, onPressed: onNext),
          ],
        ),
      ),
    );
  }
}
