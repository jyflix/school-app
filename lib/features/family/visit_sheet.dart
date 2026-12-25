import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../app/contact.dart';
import '../../core/core.dart';
import '../../data/data.dart';
import 'health_bits.dart';

/// Opens one visit so the front desk can say what became of it.
Future<void> showVisit(BuildContext context, HealthVisit visit) {
  final name = context.read<DirectoryStore>().nameOf(visit.studentId);
  return showSheet<void>(
    context,
    title: name,
    message:
        '${visit.complaint}, ${context.fmt.dayInline(visit.at)} at '
        '${context.fmt.time(visit.at)}. ${visit.care}',
    builder: (_) => _Outcome(visit.id),
  );
}

class _Outcome extends StatelessWidget {
  const _Outcome(this.visitId);

  final String visitId;

  @override
  Widget build(BuildContext context) {
    final p = context.colors;
    final desk = context.watch<FrontDeskStore>();
    final directory = context.watch<DirectoryStore>();
    final visit = desk.healthVisits().where((v) => v.id == visitId).firstOrNull;
    if (visit == null) return const SizedBox.shrink();
    final student = directory.find(visit.studentId);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Rows(
          indent: 58,
          children: [
            for (final o in const [
              CareOutcome.resting,
              CareOutcome.backToClass,
              CareOutcome.sentHome,
            ])
              RowTile(
                leading: IconMark(o.icon, quiet: true),
                title: o.label,
                trailing: visit.outcome == o
                    ? DrawnTick(size: 24, color: p.accent)
                    : const SizedBox.shrink(),
                onTap: () {
                  if (visit.outcome != o) {
                    final where = context.read<TransportStore>().whereabouts(
                      visit.studentId,
                    );
                    desk.updateOutcome(
                      visit.id,
                      o,
                      gone: where is OnBus || where is OffBus,
                    );
                    Haptic.success(context);
                  }
                  Navigator.of(context).pop();
                },
              ),
          ],
        ),
        if (student is Student)
          for (final g in directory.guardiansOf(student.id).take(2))
            Padding(
              padding: const EdgeInsets.only(top: 12),
              child: AppButton(
                'Call ${g.name}',
                wide: true,
                kind: ButtonKind.soft,
                icon: Symbols.call_rounded,
                onPressed: () => callNumber(context, g.phone),
              ),
            ),
      ],
    );
  }
}
