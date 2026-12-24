import 'package:material_ui/material_ui.dart';

import '../../../core/core.dart';
import '../shared/words.dart';
import 'ride.dart';

/// The answer to the only question a family has: when does it come?
class BigAnswer extends StatelessWidget {
  const BigAnswer(this.ride, {super.key});

  final Ride ride;

  @override
  Widget build(BuildContext context) {
    final p = context.colors;
    final type = context.type;
    final answer = ride.answer(context);
    final delay = delayWords(ride.trip);
    final digits = answer.startsWith(RegExp('[0-9]'));
    final big = type.figure.copyWith(
      fontSize: digits ? 74 : 54,
      height: 1.06,
      color: ride.stage == RideStage.overdue ? p.warnText : p.ink,
    );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Semantics(
          container: true,
          liveRegion: ride.live,
          label: '${ride.lead(context)} $answer. ${ride.detail(context)}',
          excludeSemantics: true,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Swap(
                value: ride.lead(context),
                child: Text(
                  ride.lead(context),
                  style: type.heading.copyWith(color: p.inkSoft),
                ),
              ),
              FittedBox(
                fit: BoxFit.scaleDown,
                alignment: AlignmentDirectional.centerStart,
                child: Swap(
                  // Digits roll on their own; only a new kind of answer slides in.
                  value: digits ? ride.stage : answer,
                  child: digits
                      ? _Rolling(answer, big)
                      : Text(answer, style: big),
                ),
              ),
              const SizedBox(height: 2),
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  if (ride.live)
                    Padding(
                      // Beside the first line, however many there are.
                      padding: EdgeInsetsDirectional.only(
                        end: 8,
                        top: MediaQuery.textScalerOf(context).scale(12) - 5,
                      ),
                      child: const LiveDot(size: 10),
                    ),
                  Expanded(
                    child: Swap(
                      value: ride.detail(context),
                      child: Text(
                        ride.detail(context),
                        style: type.body.copyWith(color: p.inkSoft),
                      ),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
        Unfold(
          open: delay != null,
          child: Padding(
            padding: const EdgeInsets.only(top: 14),
            child: Note(
              '${delay ?? ''}. ${_usual(context)}',
              icon: Symbols.schedule_rounded,
              tone: Tone.warn,
            ),
          ),
        ),
      ],
    );
  }

  /// What the timetable says, so the delay makes sense.
  String _usual(BuildContext context) {
    final goal = ride.goal;
    final planned = ride.morning ? goal.morning : goal.afternoon;
    return 'Usually at ${goal.name} at ${context.fmt.minute(planned)}.';
  }
}

/// Numbers roll like an odometer; the words beside them are smaller.
class _Rolling extends StatelessWidget {
  const _Rolling(this.text, this.style);

  final String text;
  final TextStyle style;

  @override
  Widget build(BuildContext context) {
    final unit = style.copyWith(fontSize: style.fontSize! * .5);
    return Row(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.baseline,
      textBaseline: TextBaseline.alphabetic,
      children: [
        for (final (i, part) in text.split(' ').indexed) ...[
          if (i > 0) SizedBox(width: style.fontSize! * .14),
          part.startsWith(RegExp('[0-9]'))
              ? Odometer(part, style: style)
              : Text(part, style: unit),
        ],
      ],
    );
  }
}
