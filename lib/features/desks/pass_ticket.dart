import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../app/people.dart';
import '../../core/core.dart';
import '../../data/data.dart';
import 'badge.dart';
import 'desk_rows.dart';

/// A gate pass on paper. Until its code has been checked, only the top and the
/// stub show; then it opens up to say who is going home with whom.
class PassTicket extends StatelessWidget {
  const PassTicket({
    super.key,
    required this.pass,
    required this.stub,
    this.stamp,
  });

  /// Null while nobody knows which pass it is.
  final GatePass? pass;
  final Widget stub;

  /// Set once it has been used or cancelled.
  final Widget? stamp;

  @override
  Widget build(BuildContext context) {
    final p = context.colors;
    final pass = this.pass;
    return PaperTicket(
      color: BadgeInk.of(context).paper,
      torn: pass?.state == PassState.used,
      padding: EdgeInsets.zero,
      body: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Container(
            color: p.hill,
            padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 11),
            child: Row(
              spacing: 9,
              children: [
                const Icon(
                  Symbols.door_open_rounded,
                  color: Colors.white,
                  size: 21,
                ),
                Expanded(
                  child: Text(
                    context.select((DirectoryStore d) => d.info.name),
                    style: context.type.label.copyWith(color: Colors.white),
                  ),
                ),
              ],
            ),
          ),
          Unfold(
            open: pass != null,
            child: pass == null
                ? const SizedBox(width: double.infinity)
                : Stack(
                    alignment: Alignment.bottomRight,
                    children: [
                      _Who(pass),
                      if (stamp case final stamp?)
                        Padding(
                          padding: const EdgeInsets.fromLTRB(0, 0, 14, 22),
                          child: stamp,
                        ),
                    ],
                  ),
          ),
        ],
      ),
      stub: Padding(
        padding: const EdgeInsets.fromLTRB(20, 14, 20, 20),
        child: stub,
      ),
    );
  }
}

/// The student, large enough to compare with the one standing there, and who
/// they are leaving with.
class _Who extends StatelessWidget {
  const _Who(this.pass);

  final GatePass pass;

  @override
  Widget build(BuildContext context) {
    final type = context.type;
    final fmt = context.fmt;
    final student = context.watch<DirectoryStore>().student(pass.studentId);
    final small = type.small.copyWith(color: BadgeInk.inkSoft);
    final large = hasLargeText(context);
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 20, 20, 18),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Flex(
            // Large text needs the whole width for a name.
            direction: large ? Axis.vertical : Axis.horizontal,
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: large
                ? CrossAxisAlignment.start
                : CrossAxisAlignment.center,
            spacing: large ? 10 : 16,
            children: [
              Avatar(student, size: 92),
              Flexible(
                fit: large ? FlexFit.loose : FlexFit.tight,
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      student.name,
                      style: type.title.copyWith(
                        fontSize: 25,
                        height: 1.12,
                        color: BadgeInk.ink,
                      ),
                    ),
                    const SizedBox(height: 3),
                    Text(describe(context, student), style: small),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 18),
          Text('Leaving with', style: small),
          Text(
            '${pass.pickupBy}, ${pass.relation.toLowerCase()}',
            style: type.heading.copyWith(color: BadgeInk.ink),
          ),
          const SizedBox(height: 12),
          Text('Expected', style: small),
          Text(
            fmt.dayTime(pass.pickupAt),
            style: type.heading.copyWith(color: BadgeInk.ink),
          ),
          if (pass.reason.isNotEmpty) ...[
            const SizedBox(height: 12),
            Text(pass.reason, style: type.body.copyWith(color: BadgeInk.ink)),
          ],
        ],
      ),
    );
  }
}

/// The mark on a pass that can no longer be used, or null.
Widget? passStamp(BuildContext context, GatePass pass) => switch (pass.state) {
  PassState.active => null,
  PassState.cancelled => const Stamp(
    'CANCELLED',
    color: Color(0xFFA82C24),
    size: 21,
  ),
  PassState.used => Stamp(
    'RELEASED',
    detail: pass.usedAt == null ? null : context.fmt.time(pass.usedAt!),
    color: const Color(0xFF1B7046),
    size: 23,
  ),
};
