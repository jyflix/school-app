import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../app/contact.dart';
import '../../app/nav.dart';
import '../../core/core.dart';
import '../../data/data.dart';

/// Opens the conversation between the signed-in person and someone else.
void openChat(BuildContext context, Person other) {
  final me = context.read<SessionStore>().me;
  final thread = context.read<ChatStore>().openWith(me.id, other.id);
  context.open(Feature.chat, arg: thread.id);
}

/// Who to ring, and three ways to reach each of them.
class FamilySection extends StatelessWidget {
  const FamilySection(this.student, {super.key});

  final Student student;

  @override
  Widget build(BuildContext context) {
    final guardians = context.watch<DirectoryStore>().guardiansOf(student.id);
    return Section(
      title: 'Family',
      child: guardians.isEmpty
          ? const EmptyState(
              title: 'No family contacts',
              message: 'The school office can add them.',
              compact: true,
            )
          : Column(
              spacing: 18,
              children: [
                for (final g in guardians)
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Row(
                        children: [
                          Avatar(g),
                          const SizedBox(width: 14),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(g.name, style: context.type.row),
                                Text(g.relation, style: context.type.small),
                              ],
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 12),
                      Wrap(
                        spacing: 8,
                        runSpacing: 8,
                        children: [
                          _Reach(
                            'Call',
                            Symbols.call_rounded,
                            'Call ${g.name}',
                            () => callNumber(context, g.phone),
                          ),
                          _Reach(
                            'Email',
                            Symbols.mail_rounded,
                            'Email ${g.name}',
                            () => sendEmail(
                              context,
                              g.email,
                              subject: 'About ${student.firstName}',
                            ),
                          ),
                          _Reach(
                            'Chat',
                            Feature.chat.icon,
                            'Chat with ${g.name}',
                            () => openChat(context, g),
                          ),
                        ],
                      ),
                    ],
                  ),
              ],
            ),
    );
  }
}

class _Reach extends StatelessWidget {
  const _Reach(this.text, this.icon, this.label, this.onTap);

  final String text;
  final IconData icon;
  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final p = context.colors;
    return Pressable(
      onTap: onTap,
      label: label,
      excludeChildSemantics: true,
      radius: 99,
      dip: .94,
      child: Container(
        constraints: const BoxConstraints(minHeight: 44),
        padding: const EdgeInsetsDirectional.fromSTEB(14, 8, 18, 8),
        decoration: BoxDecoration(
          color: p.wash,
          borderRadius: BorderRadius.circular(99),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: 20, fill: 1, color: p.accent),
            const SizedBox(width: 8),
            Text(
              text,
              style: context.type.label.copyWith(fontSize: 15, color: p.ink),
            ),
          ],
        ),
      ),
    );
  }
}

/// Days in school since the start of term.
class AttendanceSection extends StatelessWidget {
  const AttendanceSection(this.student, {super.key, required this.canOpen});

  final Student student;
  final bool canOpen;

  @override
  Widget build(BuildContext context) {
    final p = context.colors;
    final type = context.type;
    final store = context.watch<AttendanceStore>();
    final s = store.summary(student.id);
    final today = context.select((SchoolClock c) => c.today);
    return Section(
      title: 'Attendance this term',
      action: canOpen ? 'See days' : null,
      onAction: canOpen
          ? () => context.open(Feature.attendance, arg: student.id)
          : null,
      child: s.days == 0
          ? Text(
              'No registers since ${student.firstName} joined.',
              style: type.body,
            )
          : Row(
              children: [
                SunMeter(
                  s.rate,
                  width: 148,
                  label: 'Days in school',
                  child: ExcludeSemantics(
                    child: Text(
                      Fmt.percent(s.rate),
                      textScaler: TextScaler.noScaling,
                      style: type.title,
                    ),
                  ),
                ),
                const SizedBox(width: 22),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    spacing: 3,
                    children: [
                      for (final (mark, n) in [
                        (AttendanceMark.present, s.present),
                        (AttendanceMark.late, s.late),
                        (AttendanceMark.absent, s.absent),
                        (AttendanceMark.excused, s.excused),
                      ])
                        if (n > 0 || mark == AttendanceMark.present)
                          MergeSemantics(
                            child: Row(
                              children: [
                                Icon(
                                  mark.icon,
                                  size: 18,
                                  fill: 1,
                                  color: mark.colorIn(p),
                                ),
                                const SizedBox(width: 8),
                                Text('$n', style: type.number),
                                const SizedBox(width: 6),
                                Flexible(
                                  child: Text(
                                    // The one fact here that is about right now.
                                    mark == AttendanceMark.late &&
                                            store.markFor(student.id, today) ==
                                                mark
                                        ? 'late, today too'
                                        : mark.label.toLowerCase(),
                                    style: type.small,
                                  ),
                                ),
                              ],
                            ),
                          ),
                    ],
                  ),
                ),
              ],
            ),
    );
  }
}

/// The bus they take and where they get on.
class BusSection extends StatelessWidget {
  const BusSection(this.student, {super.key, required this.canOpen});

  final Student student;
  final bool canOpen;

  @override
  Widget build(BuildContext context) {
    final fmt = context.fmt;
    final route = context.watch<TransportStore>().routeOfStudent(student.id);
    if (route == null) return const SizedBox.shrink();
    final stop = route.stop(student.stopId);
    return Section(
      title: 'School bus',
      child: RowTile(
        leading: const IconMark(Symbols.directions_bus_rounded, quiet: true),
        title: stop == null ? route.name : '${route.name}, ${stop.name}',
        subtitle: stop == null
            ? null
            : 'Picked up at ${fmt.minute(stop.morning)}, '
                  'home by ${fmt.minute(stop.afternoon)}',
        onTap: canOpen
            ? () => context.open(Feature.transport, arg: route.id)
            : null,
      ),
    );
  }
}
