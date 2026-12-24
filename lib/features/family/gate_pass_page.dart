import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../app/nav.dart';
import '../../core/core.dart';
import '../../data/data.dart';
import 'big_code_page.dart';
import 'family_bits.dart';
import 'gate_pass_form.dart';
import 'gate_ticket.dart';
import 'ticket_halves.dart';

/// Passes for leaving early, drawn as the paper tickets they stand for.
class GatePassPage extends StatefulWidget {
  const GatePassPage({super.key, this.id});

  /// A pass to show first, usually because it has just been used.
  final String? id;

  @override
  State<GatePassPage> createState() => _GatePassPageState();
}

class _GatePassPageState extends State<GatePassPage> {
  /// Made a moment ago, so its ticket is still coming out of the printer.
  String? _fresh;

  /// Tickets seen while they were good. They stay where they are after they are
  /// used or cancelled, so that the change is seen where it happened.
  late final _kept = <String>{?widget.id};

  Future<void> _make() async {
    final id = await context.push<String>(
      const GatePassForm(),
      name: Feature.gatePass.name,
    );
    if (id != null && mounted) setState(() => _fresh = id);
  }

  @override
  Widget build(BuildContext context) {
    final me = context.watch<SessionStore>().me;
    final directory = context.watch<DirectoryStore>();
    final desk = context.watch<FrontDeskStore>();
    final today = context.select((SchoolClock c) => c.today);
    final mine = [
      for (final s in me is Guardian ? directory.childrenOf(me.id) : [me])
        ...desk.passes(studentId: s.id),
    ];
    if (widget.id != null && !mine.any((g) => g.id == widget.id)) {
      return const GonePage(
        Feature.gatePass,
        title: 'That pass is gone',
        message:
            'It may belong to someone else. Your own passes are under '
            'Leave early.',
      );
    }
    for (final g in mine) {
      if (g.state == PassState.active && !g.pickupAt.isBefore(today)) {
        _kept.add(g.id);
      }
    }
    int rank(GatePass g) => g.id == _fresh
        ? 0
        : g.id == widget.id
        ? 1
        : 2;
    final shown =
        [
          for (final g in mine)
            if (_kept.contains(g.id)) g,
        ]..sort((a, b) {
          final by = rank(a).compareTo(rank(b));
          return by != 0 ? by : a.pickupAt.compareTo(b.pickupAt);
        });
    final earlier = [
      for (final g in mine)
        if (!_kept.contains(g.id)) g,
    ]..sort((a, b) => b.pickupAt.compareTo(a.pickupAt));
    final parent = me is Guardian;

    return PageFrame(
      title: Feature.gatePass.title,
      bottom: parent
          ? AppButton(
              'Make a gate pass',
              wide: true,
              icon: Symbols.confirmation_number_rounded,
              onPressed: _make,
            )
          : null,
      children: [
        Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          spacing: 26,
          children: [
            if (shown.isEmpty)
              EmptyState(
                title: 'No passes right now',
                message: parent
                    ? 'Make one when someone needs to collect your child '
                          'before the last bell. It shows up here as a ticket '
                          'with a code.'
                    : 'When a parent asks for you to leave early, the ticket '
                          'and its code show up here.',
              ),
            for (final g in shown)
              GateTicket(
                g,
                key: ValueKey((g.id, g.id == _fresh)),
                foot: _Foot(g, parent: parent),
                printed: g.id == _fresh,
                replay: g.id == widget.id,
                onOpenCode: () => context.push(
                  BigCodePage(g.id),
                  name: Feature.gatePass.name,
                ),
              ),
          ],
        ),
        if (earlier.isNotEmpty)
          Section(
            title: 'Earlier',
            child: Rows(
              indent: 66,
              children: [for (final g in earlier) _Earlier(g)],
            ),
          ),
      ],
    );
  }
}

/// What can still be done with a ticket, or what became of it.
class _Foot extends StatelessWidget {
  const _Foot(this.pass, {required this.parent});

  final GatePass pass;
  final bool parent;

  @override
  Widget build(BuildContext context) {
    final type = context.type;
    final fmt = context.fmt;
    final child = context.watch<DirectoryStore>().find(pass.studentId);
    final name = child?.firstName ?? 'your child';
    context.select((SchoolClock c) => c.minuteOfDay);
    final past = daysBetween(pass.pickupAt, fmt.now) > 0;
    final missed = pass.pickupAt.isBefore(fmt.now);
    final Widget foot = switch (pass.state) {
      PassState.active when past => Text(
        'Nobody used this pass. The code no longer works.',
        style: type.small,
      ),
      PassState.active when parent => Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            'The front desk has this pass. Whoever comes shows the code.',
            style: type.small,
          ),
          const SizedBox(height: 12),
          Wrap(
            spacing: 10,
            runSpacing: 10,
            children: [
              AppButton(
                'Copy the details',
                small: true,
                kind: ButtonKind.soft,
                icon: Symbols.content_copy_rounded,
                onPressed: () => _copy(context, name),
              ),
              AppButton(
                'Cancel pass',
                small: true,
                kind: ButtonKind.plain,
                onPressed: () => _cancel(context, name),
              ),
            ],
          ),
        ],
      ),
      PassState.active => Text(
        missed
            ? 'It was due at ${fmt.time(pass.pickupAt)}. Ask at the front desk '
                  'if ${pass.pickupBy} has not come.'
            : 'Meet ${pass.pickupBy} at the front desk.',
        style: type.small,
      ),
      PassState.used => Text(
        '${pass.pickupBy} collected ${parent ? name : 'you'} at '
        '${fmt.time(pass.usedAt!)}.',
        style: type.small,
      ),
      PassState.cancelled => Text(
        'Cancelled. The code no longer works.',
        style: type.small,
      ),
    };
    return Padding(
      padding: const EdgeInsets.only(top: 14),
      child: Swap(value: (pass.state, past, !parent && missed), child: foot),
    );
  }

  /// Something to paste into a message for whoever is collecting.
  Future<void> _copy(BuildContext context, String name) async {
    final school = context.read<DirectoryStore>().info.name;
    final fmt = context.fmt;
    await Clipboard.setData(
      ClipboardData(
        text:
            'Collecting $name from $school, ${fmt.weekday(pass.pickupAt)} at '
            '${fmt.time(pass.pickupAt)}. Show this code at the front desk: '
            '${spacedCode(pass.code)}',
      ),
    );
    if (context.mounted) Toast.show(context, 'Copied. Paste it in a message.');
  }

  Future<void> _cancel(BuildContext context, String name) async {
    final sure = await confirm(
      context,
      title: 'Cancel this pass?',
      message:
          '${pass.pickupBy} will not be able to collect $name with the code '
          '${spacedCode(pass.code)}.',
      action: 'Cancel pass',
      cancel: 'Keep it',
      danger: true,
    );
    if (!sure || !context.mounted) return;
    context.read<FrontDeskStore>().cancelPass(pass.id);
    Haptic.warn(context);
  }
}

class _Earlier extends StatelessWidget {
  const _Earlier(this.pass);

  final GatePass pass;

  @override
  Widget build(BuildContext context) {
    final child = context.watch<DirectoryStore>().find(pass.studentId);
    final off = pass.state == PassState.cancelled;
    final tag = switch (pass.state) {
      PassState.used => const Tag(
        'Collected',
        icon: Symbols.check_circle_rounded,
        tone: Tone.good,
      ),
      PassState.cancelled => const Tag(
        'Cancelled',
        icon: Symbols.cancel_rounded,
      ),
      PassState.active => const Tag('Not used', icon: Symbols.schedule_rounded),
    };
    return RowTile(
      leading: DateLeaf(pass.pickupAt, quiet: true),
      title: '${child?.firstName ?? 'Student'}, with ${pass.pickupBy}',
      titleStyle: off
          ? context.type.row.copyWith(
              decoration: TextDecoration.lineThrough,
              color: context.colors.inkSoft,
            )
          : null,
      subtitle:
          '${context.fmt.time(pass.usedAt ?? pass.pickupAt)}, ${pass.reason}',
      trailing: tag,
    );
  }
}
