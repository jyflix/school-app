import 'package:material_ui/material_ui.dart';

import '../../core/core.dart';
import '../../data/data.dart';

/// How long is left to answer a slip.
class SlipDue extends StatelessWidget {
  const SlipDue(this.dueOn, {super.key});

  final DateTime dueOn;

  @override
  Widget build(BuildContext context) {
    final fmt = context.fmt;
    final days = daysBetween(fmt.now, dueOn);
    if (days < 0) {
      return Tag('Closed ${fmt.shortDate(dueOn)}');
    }
    return Tag(
      days == 0 ? 'Last day' : 'By ${fmt.dayInline(dueOn)}',
      icon: Symbols.schedule_rounded,
      tone: days <= 1 ? Tone.warn : Tone.plain,
    );
  }
}

/// The answer to a slip, as a tag.
class SlipTag extends StatelessWidget {
  const SlipTag(this.answer, {super.key});

  final Consent? answer;

  @override
  Widget build(BuildContext context) => switch (answer?.agreed) {
    true => const Tag(
      'Agreed',
      icon: Symbols.check_circle_rounded,
      tone: Tone.good,
    ),
    false => const Tag(
      'Not agreed',
      icon: Symbols.cancel_rounded,
      tone: Tone.bad,
    ),
    null => const Tag('No answer', icon: Symbols.remove_rounded),
  };
}

/// `class 8B`, `classes 8A and 8B`, or `6 classes` when naming them all would
/// be too long.
String classesInWords(List<String> ids) => switch (ids.length) {
  0 => 'no class yet',
  1 => 'class ${ids.single}',
  <= 3 => 'classes ${Fmt.list([...ids]..sort())}',
  final n => '$n classes',
};

/// Pen strokes from the plain numbers a slip is saved with, and back.
List<PenStroke> strokesOf(List<List<double>> signature) => [
  for (final s in signature)
    if (s.length >= 4) PenStroke(s),
];

List<List<double>> signatureOf(List<PenStroke> strokes) => [
  for (final s in strokes) s.points,
];
