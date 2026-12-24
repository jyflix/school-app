import 'package:material_ui/material_ui.dart';

import '../../../core/core.dart';
import '../../../data/data.dart';
import '../shared/words.dart';

/// Earlier checks of a bus, newest first. Tap one for the numbers and the note.
class PastChecks extends StatefulWidget {
  const PastChecks(this.checks, {super.key, this.title = 'Past checks'});

  final List<VehicleCheck> checks;
  final String title;

  @override
  State<PastChecks> createState() => _PastChecksState();
}

class _PastChecksState extends State<PastChecks> {
  VehicleCheck? _open;

  @override
  Widget build(BuildContext context) {
    if (widget.checks.isEmpty) return const SizedBox.shrink();
    final p = context.colors;
    return Section(
      title: widget.title,
      child: Rows(
        indent: 58,
        children: [
          for (final c in widget.checks.take(10))
            Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                RowTile(
                  leading: IconMark(
                    c.allClear
                        ? Symbols.check_rounded
                        : Symbols.priority_high_rounded,
                    color: c.allClear ? p.goodText : p.badText,
                    quiet: true,
                  ),
                  title: context.fmt.dayTime(c.date),
                  subtitle: checkWords(c),
                  trailing: AnimatedRotation(
                    turns: _open == c ? .5 : 0,
                    duration: context.motion(Motion.base),
                    child: Icon(Symbols.expand_more_rounded, color: p.inkFaint),
                  ),
                  onTap: () => setState(() => _open = _open == c ? null : c),
                ),
                Unfold(
                  open: _open == c,
                  child: Padding(
                    padding: const EdgeInsetsDirectional.only(
                      start: 58,
                      bottom: 10,
                    ),
                    child: Facts([
                      ('Fuel', Fmt.percent(c.fuelPercent / 100)),
                      ('Odometer', grouped(c.odometer)),
                      if (c.note.isNotEmpty) ('Note', c.note),
                    ]),
                  ),
                ),
              ],
            ),
        ],
      ),
    );
  }
}

/// How a check went: "All fine", or what failed.
String checkWords(VehicleCheck check) {
  final failed = [
    for (final e in check.passed.entries)
      if (!e.value) e.key.toLowerCase(),
  ];
  return failed.isEmpty ? 'All fine' : 'Problem with ${Fmt.list(failed)}';
}
