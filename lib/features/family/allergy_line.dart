import 'package:material_ui/material_ui.dart';

import '../../core/core.dart';
import '../../data/data.dart';

/// Allergies in words that cannot be missed, or a plain line that there are
/// none on record.
class AllergyLine extends StatelessWidget {
  const AllergyLine(this.student, {super.key});

  final Student student;

  @override
  Widget build(BuildContext context) {
    final p = context.colors;
    final type = context.type;
    final list = [for (final a in student.allergies) a.toLowerCase()];
    if (list.isEmpty) {
      return Row(
        children: [
          Icon(Symbols.check_circle_rounded, color: p.goodText, fill: 1),
          const SizedBox(width: 12),
          Expanded(child: Text('No allergies on record', style: type.heading)),
        ],
      );
    }
    return Semantics(
      container: true,
      child: DecoratedBox(
        decoration: BoxDecoration(
          color: p.tint(p.bad, p.isDark ? .24 : .13),
          borderRadius: BorderRadius.circular(Corners.panel),
        ),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(18, 18, 20, 20),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Padding(
                padding: const EdgeInsets.only(top: 2),
                child: Icon(
                  Symbols.warning_rounded,
                  color: p.badText,
                  fill: 1,
                  size: 32,
                ),
              ),
              const SizedBox(width: 13),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      '${student.firstName} is allergic to',
                      style: type.body,
                    ),
                    Text(
                      Fmt.list(list),
                      style: type.display.copyWith(
                        color: p.badText,
                        height: 1.15,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
