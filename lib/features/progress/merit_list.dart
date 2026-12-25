import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../app/nav.dart';
import '../../core/core.dart';
import '../../data/data.dart';

/// Merit points, and who gave them for what.
class MeritList extends StatefulWidget {
  const MeritList(this.student, {super.key});

  final Student student;

  @override
  State<MeritList> createState() => _MeritListState();
}

class _MeritListState extends State<MeritList> {
  static const _few = 4;
  bool _all = false;

  /// Shows nought for the first frame, so the figure rolls up to its value.
  bool _rolled = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) setState(() => _rolled = true);
    });
  }

  @override
  Widget build(BuildContext context) {
    final type = context.type;
    final store = context.watch<RecognitionStore>();
    final directory = context.watch<DirectoryStore>();
    context.select((SchoolClock c) => c.today);
    final merits = store.meritsFor(widget.student.id);
    final points = store.pointsOf(widget.student.id);
    final house = widget.student.house;
    return Section(
      title: 'Merit points',
      action: 'House race',
      onAction: () => context.open(Feature.houses),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Semantics(
                label: '$points',
                excludeSemantics: true,
                child: Odometer(
                  _rolled ? '$points' : '0',
                  style: type.figure.copyWith(fontSize: 54),
                ),
              ),
              const SizedBox(width: 16),
              Expanded(
                child: Text(
                  'Every point also counts for ${house.label} in the house '
                  'race.',
                  style: type.small,
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          if (merits.isEmpty)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 10),
              child: Text(
                'No merits yet. Teachers give them for good work, effort and '
                'kindness.',
                style: type.small,
              ),
            )
          else
            Rows.folding(
              indent: 58,
              children: [
                for (final m in _all ? merits : merits.take(_few))
                  RowTile(
                    key: ValueKey(m.id),
                    leading: _Points(m.points),
                    title: m.reason,
                    subtitle:
                        '${directory.nameOf(m.givenBy)}, '
                        '${context.fmt.dayInline(m.at)}',
                  ),
              ],
            ),
          if (merits.length > _few)
            Align(
              alignment: AlignmentDirectional.centerStart,
              child: AppButton(
                _all ? 'Show fewer' : 'Show all ${merits.length}',
                small: true,
                kind: ButtonKind.plain,
                onPressed: () => setState(() => _all = !_all),
              ),
            ),
        ],
      ),
    );
  }
}

/// The points of one merit, as a counter.
class _Points extends StatelessWidget {
  const _Points(this.points);

  final int points;

  @override
  Widget build(BuildContext context) {
    final p = context.colors;
    final up = points > 0;
    return Container(
      width: 44,
      height: 44,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: up ? p.tint(p.good) : p.tint(p.warn, .2),
        shape: BoxShape.circle,
      ),
      child: Text(
        up ? '+$points' : '\u2212${points.abs()}',
        textScaler: TextScaler.noScaling,
        style: context.type.number.copyWith(
          color: up ? p.goodText : p.warnText,
        ),
      ),
    );
  }
}
