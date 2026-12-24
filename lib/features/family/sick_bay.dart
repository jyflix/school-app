import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../app/nav.dart';
import '../../app/people.dart';
import '../../core/core.dart';
import '../../data/data.dart';
import 'family_bits.dart';
import 'health_bits.dart';
import 'health_page.dart';
import 'sick_bed.dart';
import 'visit_form.dart';
import 'visit_sheet.dart';

/// The front desk's sick bay: who is lying down now, who has been, and a way to
/// log the next one.
class SickBay extends StatelessWidget {
  const SickBay({super.key});

  @override
  Widget build(BuildContext context) {
    final today = context.select((SchoolClock c) => c.today);
    final visits = context.watch<FrontDeskStore>().healthVisits();
    final resting = [
      for (final v in visits)
        if (v.outcome == CareOutcome.resting && sameDay(v.at, today)) v,
    ];
    final earlier = [
      for (final v in visits)
        if (!resting.contains(v)) v,
    ];
    final now = [
      for (final v in earlier)
        if (sameDay(v.at, today)) v,
    ];
    final before = [
      for (final v in earlier)
        if (!sameDay(v.at, today)) v,
    ];

    return PageFrame(
      title: 'Sick bay',
      subtitle: switch (resting.length) {
        0 => 'Nobody is resting',
        final n => '${Fmt.count(n, 'student')} resting now',
      },
      actions: [
        RoundButton(
          icon: Symbols.person_search_rounded,
          label: 'Look up a student',
          onTap: () => _lookUp(context),
        ),
      ],
      bottom: AppButton(
        'Log a visit',
        wide: true,
        icon: Symbols.add_rounded,
        onPressed: () =>
            context.push(const VisitForm(), name: Feature.health.name),
      ),
      slivers: [
        PageFrame.gutter(
          context,
          sliver: SliverList.separated(
            itemCount: before.length,
            separatorBuilder: (context, _) => Divider(
              height: 1,
              thickness: 1,
              indent: 58,
              color: context.colors.line,
            ),
            itemBuilder: (_, i) => _Visit(before[i]),
          ),
        ),
      ],
      children: [
        Grow(
          duration: Motion.slow,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            spacing: 18,
            children: [
              const SizedBox.shrink(),
              for (final v in resting)
                Reveal(
                  key: ValueKey(v.id),
                  child: SickBed(visit: v, onTap: () => showVisit(context, v)),
                ),
              if (resting.length < 2) const SickBed(),
            ],
          ),
        ),
        if (now.isNotEmpty)
          Section(
            title: 'Earlier today',
            child: Rows(
              indent: 58,
              children: [for (final v in now) _Visit(v, key: ValueKey(v.id))],
            ),
          ),
        if (before.isNotEmpty)
          const Section(title: 'Before today', child: SizedBox.shrink()),
      ],
    );
  }

  Future<void> _lookUp(BuildContext context) async {
    final student = await pickStudent(context, title: 'Whose health card?');
    if (student == null || !context.mounted) return;
    await context.push(HealthPage(id: student.id), name: Feature.health.name);
  }
}

class _Visit extends StatelessWidget {
  const _Visit(this.visit, {super.key});

  final HealthVisit visit;

  @override
  Widget build(BuildContext context) {
    final fmt = context.fmt;
    final person = context.watch<DirectoryStore>().find(visit.studentId);
    final today = context.select((SchoolClock c) => sameDay(visit.at, c.today));
    return RowTile(
      leading: Avatar(person),
      title: person?.name ?? 'A student who has left',
      subtitle:
          '${today ? fmt.time(visit.at) : fmt.day(visit.at)}. '
          '${visit.complaint}',
      trailing: Tag(
        visit.outcome.label,
        icon: visit.outcome.icon,
        tone: visit.outcome.tone,
      ),
      onTap: () => showVisit(context, visit),
    );
  }
}
