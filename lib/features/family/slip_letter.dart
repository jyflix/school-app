import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../core/core.dart';
import '../../data/data.dart';
import 'letter_paper.dart';
import 'slip_words.dart';

/// A permission slip as the letter that comes home: from whom, about whom, the
/// text, and room at the foot for the answer.
class SlipLetter extends StatelessWidget {
  const SlipLetter(this.form, {super.key, this.student, this.foot});

  final ConsentForm form;

  /// Null shows the letter as it goes to every family.
  final Student? student;
  final Widget? foot;

  @override
  Widget build(BuildContext context) {
    final p = context.colors;
    final type = context.type;
    final directory = context.watch<DirectoryStore>();
    final from = directory.find(form.createdBy);
    return LetterPaper(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            directory.info.name,
            style: type.small.copyWith(
              color: p.inkSoft,
              fontWeight: FontWeight.w600,
            ),
          ),
          const SizedBox(height: 14),
          Text(form.title, style: type.title),
          const SizedBox(height: 10),
          Text(
            student == null
                ? 'For ${classesInWords(form.classIds)}'
                : 'For ${student!.name}, class ${student!.classId}',
            style: type.small.copyWith(color: p.ink),
          ),
          const SizedBox(height: 12),
          Text(form.details, style: type.body.copyWith(height: 1.5)),
          const SizedBox(height: 14),
          Row(
            children: [
              Avatar(from, size: 28),
              const SizedBox(width: 9),
              Expanded(
                child: Text(
                  from?.displayName ?? directory.nameOf(null),
                  style: type.small.copyWith(color: p.ink),
                ),
              ),
            ],
          ),
          if (foot != null) ...[
            const SizedBox(height: 18),
            Divider(
              height: 1,
              thickness: 1,
              color: p.ink.withValues(alpha: .14),
            ),
            const SizedBox(height: 14),
            foot!,
          ],
        ],
      ),
    );
  }
}

/// A box on the letter, ticked with a pen.
class TickBox extends StatelessWidget {
  const TickBox(this.label, {super.key, required this.ticked, this.onTap});

  final String label;
  final bool ticked;

  /// Null on a letter that is already signed.
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final p = context.colors;
    final row = Padding(
      padding: const EdgeInsets.symmetric(vertical: 8),
      child: Row(
        children: [
          SizedBox.square(
            dimension: 30,
            child: Stack(
              clipBehavior: Clip.none,
              children: [
                Positioned.fill(
                  child: DecoratedBox(
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(8),
                      border: Border.all(
                        color: ticked ? p.ink : p.inkFaint,
                        width: 2,
                      ),
                    ),
                  ),
                ),
                if (ticked)
                  Positioned(
                    left: 2,
                    bottom: 2,
                    child: DrawnTick(size: 34, width: 4, color: p.ink),
                  ),
              ],
            ),
          ),
          const SizedBox(width: 13),
          Expanded(child: Text(label, style: context.type.row)),
        ],
      ),
    );
    if (onTap == null) return row;
    return Pressable(onTap: onTap, selected: ticked, child: row);
  }
}

/// The line to sign on, with the date beside it.
class SignatureLine extends StatelessWidget {
  const SignatureLine({
    super.key,
    required this.name,
    required this.on,
    required this.child,
  });

  /// Whoever signs, printed under the line.
  final String name;
  final DateTime on;

  /// The pad, or the finished signature.
  final Widget child;

  static const _widest = 420.0;

  @override
  Widget build(BuildContext context) {
    final p = context.colors;
    final type = context.type;
    return ConstrainedBox(
      constraints: const BoxConstraints(maxWidth: _widest),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        children: [
          child,
          Container(height: 1.6, color: p.ink.withValues(alpha: .55)),
          const SizedBox(height: 6),
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(child: Text(name, style: type.caption)),
              const SizedBox(width: 10),
              Text(context.fmt.shortDate(on), style: type.caption),
            ],
          ),
        ],
      ),
    );
  }
}
