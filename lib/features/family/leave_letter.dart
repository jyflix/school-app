import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../app/people.dart';
import '../../core/core.dart';
import '../../data/data.dart';
import 'day_range.dart';
import 'family_bits.dart';
import 'leave_words.dart';
import 'letter_paper.dart';

/// A request for time off, written as the letter it is: who, how long, why, and
/// what it would mean.
class LeaveLetter extends StatelessWidget {
  const LeaveLetter(
    this.request, {
    super.key,
    this.effects = const [],
    this.foot,
  });

  final LeaveRequest request;

  /// What saying yes would mean, for whoever decides.
  final List<LeaveEffect> effects;

  /// Sits below the letter's text, such as the stamp or the box waiting for it.
  final Widget? foot;

  @override
  Widget build(BuildContext context) {
    final p = context.colors;
    final type = context.type;
    final directory = context.watch<DirectoryStore>();
    final person = directory.find(request.personId);
    final by = directory.nameOf(request.requestedBy);
    final range = (from: request.from, to: request.to);
    final forSomeoneElse = request.requestedBy != request.personId;
    return LetterPaper(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        children: [
          Row(
            children: [
              Avatar(person, size: 48),
              const SizedBox(width: 13),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      person?.displayName ?? directory.nameOf(null),
                      style: type.heading,
                    ),
                    if (person != null)
                      Text(describe(context, person), style: type.small),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 18),
          RangeFigure(range),
          if (request.backOn case final day?) ...[
            const SizedBox(height: 12),
            Text(
              'Back on ${context.fmt.weekday(day)}',
              style: type.pen.copyWith(color: p.ink),
            ),
          ],
          const SizedBox(height: 16),
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Padding(
                padding: const EdgeInsets.only(top: 1),
                child: Icon(
                  request.kind.icon,
                  size: 20,
                  color: p.inkSoft,
                  fill: 1,
                ),
              ),
              const SizedBox(width: 9),
              Expanded(
                child: Text.rich(
                  TextSpan(
                    children: [
                      TextSpan(
                        text: '${request.kind.label}. ',
                        style: const TextStyle(fontWeight: FontWeight.w600),
                      ),
                      TextSpan(text: request.reason),
                    ],
                  ),
                  style: type.body.copyWith(height: 1.4),
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Text(
            forSomeoneElse
                ? '$by, ${context.fmt.dayInline(request.requestedAt)} at '
                      '${context.fmt.time(request.requestedAt)}'
                : 'Asked ${context.fmt.dayInline(request.requestedAt)} at '
                      '${context.fmt.time(request.requestedAt)}',
            style: type.caption.copyWith(color: p.inkSoft),
          ),
          if (effects.isNotEmpty) ...[
            const SizedBox(height: 14),
            _Effects(effects),
          ],
          if (foot != null) ...[const SizedBox(height: 18), foot!],
        ],
      ),
    );
  }
}

/// How long, big, beside the dates it covers.
class RangeFigure extends StatelessWidget {
  const RangeFigure(this.range, {super.key});

  final DayRange range;

  @override
  Widget build(BuildContext context) {
    final p = context.colors;
    final type = context.type;
    final days = schoolDaysIn(range);
    final dates = Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        DateLeaf(range.from),
        if (!sameDay(range.from, range.to)) ...[
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 5),
            child: Icon(
              Symbols.arrow_forward_rounded,
              size: 18,
              color: p.inkFaint,
            ),
          ),
          DateLeaf(range.to),
        ],
      ],
    );
    final words = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          Fmt.count(days, 'school day'),
          style: type.title.copyWith(height: 1.15),
        ),
        const SizedBox(height: 2),
        Text(rangeShort(context, range), style: type.small),
      ],
    );
    return MergeSemantics(
      child: context.cramped
          ? Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [dates, const SizedBox(height: 10), words],
            )
          : Row(
              children: [
                dates,
                const SizedBox(width: 15),
                Expanded(child: words),
              ],
            ),
    );
  }
}

class _Effects extends StatelessWidget {
  const _Effects(this.effects);

  final List<LeaveEffect> effects;

  @override
  Widget build(BuildContext context) {
    final p = context.colors;
    return DecoratedBox(
      decoration: BoxDecoration(
        color: p.ink.withValues(alpha: p.isDark ? .07 : .045),
        borderRadius: BorderRadius.circular(Corners.control),
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 9),
        child: Column(
          children: [
            for (final e in effects)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 4),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Padding(
                      padding: const EdgeInsets.only(top: 1),
                      child: Icon(
                        e.icon,
                        size: 18,
                        fill: 1,
                        color: e.tone == Tone.warn ? p.warnText : p.inkSoft,
                      ),
                    ),
                    const SizedBox(width: 9),
                    Expanded(
                      child: Text(
                        e.text,
                        style: context.type.small.copyWith(
                          color: e.tone == Tone.warn ? p.warnText : p.ink,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
          ],
        ),
      ),
    );
  }
}
