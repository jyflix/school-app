import 'package:material_ui/material_ui.dart';

import '../../core/core.dart';

/// The end of a round: how many cards are known now, and the ones left.
class DeckFinish extends StatelessWidget {
  const DeckFinish({
    super.key,
    required this.known,
    required this.total,
    required this.onLeft,
    required this.onAll,
  });

  final int known;
  final int total;
  final VoidCallback onLeft;
  final VoidCallback onAll;

  @override
  Widget build(BuildContext context) {
    final type = context.type;
    final left = total - known;
    return Center(
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(24),
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 420),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Center(
                child: SunMeter(
                  known / total,
                  width: 240,
                  label: 'Cards known',
                  child: Padding(
                    padding: const EdgeInsets.only(bottom: 4),
                    child: CountUp(
                      known,
                      style: type.figure.copyWith(fontSize: 68),
                    ),
                  ),
                ),
              ),
              const SizedBox(height: 14),
              Text(
                left == 0
                    ? 'You know all $total cards'
                    : 'You know $known of $total cards',
                textAlign: TextAlign.center,
                style: type.title,
              ),
              const SizedBox(height: 6),
              Text(
                left == 0
                    ? 'Come back to them before the exam to keep them fresh.'
                    : left == 1
                    ? 'One is still to learn. Another look now helps it stick.'
                    : '$left are still to learn. Another look now helps them '
                          'stick.',
                textAlign: TextAlign.center,
                style: type.body.copyWith(color: context.colors.inkSoft),
              ),
              const SizedBox(height: 26),
              if (left > 0)
                AppButton(
                  left == 1
                      ? 'Practise the last one'
                      : 'Practise the $left left',
                  wide: true,
                  onPressed: onLeft,
                )
              else
                AppButton(
                  'Done',
                  wide: true,
                  onPressed: () => Navigator.maybePop(context),
                ),
              const SizedBox(height: 8),
              if (left > 0)
                AppButton(
                  'Done for now',
                  wide: true,
                  kind: ButtonKind.plain,
                  onPressed: () => Navigator.maybePop(context),
                )
              else
                AppButton(
                  'Go through them again',
                  wide: true,
                  kind: ButtonKind.plain,
                  onPressed: onAll,
                ),
            ],
          ),
        ),
      ),
    );
  }
}
