import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../app/contact.dart';
import '../../app/nav.dart';
import '../../app/people.dart';
import '../../core/core.dart';
import '../../data/data.dart';
import 'badge.dart';
import 'desk_rows.dart';
import 'pass_check.dart';
import 'pass_ticket.dart';

/// Gate passes: check the code someone shows, or see who is expected.
class PassesPage extends StatefulWidget {
  const PassesPage({super.key, this.list = false});

  /// Starts on who is expected instead of the code.
  final bool list;

  @override
  State<PassesPage> createState() => _PassesPageState();
}

class _PassesPageState extends State<PassesPage> {
  late bool _list = widget.list;

  @override
  Widget build(BuildContext context) {
    final desk = context.watch<FrontDeskStore>();
    final today = context.select((SchoolClock c) => c.today);
    final expected = desk.passes().where(
      (p) => p.state == PassState.active && sameDay(p.pickupAt, today),
    );
    return PassCheck(
      builder: (context, ticket, foot) => PageFrame(
        title: Feature.passes.title,
        bottom: _list ? null : foot,
        children: [
          Padding(
            padding: const EdgeInsets.only(bottom: 18),
            child: Segments<bool>(
              value: _list,
              options: [
                (false, 'Check a pass'),
                (
                  true,
                  expected.isEmpty ? 'Expected' : '${expected.length} expected',
                ),
              ],
              onChanged: (v) => setState(() => _list = v),
            ),
          ),
          Visibility(visible: !_list, maintainState: true, child: ticket),
          if (_list) _AllPasses(today: today),
        ],
      ),
    );
  }
}

/// Everyone expected today, then other days and the passes that are done.
class _AllPasses extends StatelessWidget {
  const _AllPasses({required this.today});

  final DateTime today;

  @override
  Widget build(BuildContext context) {
    final all = context.watch<FrontDeskStore>().passes();
    List<GatePass> where(bool Function(GatePass p) test) =>
        all.where(test).toList();
    final expected = where(
      (p) => p.state == PassState.active && sameDay(p.pickupAt, today),
    );
    final later = where(
      (p) => p.state == PassState.active && daysBetween(today, p.pickupAt) > 0,
    );
    final done = where(
      (p) => p.state != PassState.active || daysBetween(today, p.pickupAt) < 0,
    )..sort((a, b) => b.pickupAt.compareTo(a.pickupAt));
    Widget rows(List<GatePass> passes) =>
        Rows(indent: 58, children: [for (final p in passes) PassRow(p)]);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (expected.isEmpty)
          const EmptyState(
            title: 'Nobody else is leaving early',
            message:
                'When a parent makes a gate pass for today, it shows here.',
            compact: true,
          )
        else
          Section(title: 'Leaving today', top: 4, child: rows(expected)),
        if (later.isNotEmpty)
          Section(title: 'On other days', child: rows(later)),
        if (done.isNotEmpty) Section(title: 'Done', child: rows(done)),
      ],
    );
  }
}

/// One pick-up: who, with whom, and when.
class PassRow extends StatelessWidget {
  const PassRow(this.pass, {super.key});

  final GatePass pass;

  @override
  Widget build(BuildContext context) {
    // Keeps "in 20 min" moving.
    context.select((SchoolClock c) => c.minuteOfDay);
    final fmt = context.fmt;
    final student = context.watch<DirectoryStore>().student(pass.studentId);
    final today = sameDay(pass.pickupAt, fmt.now);
    final active = pass.state == PassState.active;
    final wait = pass.pickupAt.difference(fmt.now).inMinutes;
    return RoomyRow(
      leading: Avatar(student),
      title: student.name,
      subtitle: '${pass.pickupBy}, ${pass.relation.toLowerCase()}',
      end: active && today
          ? Column(
              crossAxisAlignment: hasLargeText(context)
                  ? CrossAxisAlignment.start
                  : CrossAxisAlignment.end,
              children: [
                Text(fmt.time(pass.pickupAt), style: context.type.number),
                Text(
                  wait > 0
                      ? 'in ${Fmt.minutes(wait)}'
                      : wait == 0
                      ? 'now'
                      : '${Fmt.minutes(-wait)} ago',
                  style: context.type.caption,
                ),
              ],
            )
          : switch (pass.state) {
              PassState.used => Tag(
                fmt.day(pass.usedAt ?? pass.pickupAt),
                icon: Symbols.check_circle_rounded,
                tone: Tone.good,
              ),
              PassState.cancelled => const Tag(
                'Cancelled',
                icon: Symbols.cancel_rounded,
              ),
              PassState.active when pass.pickupAt.isBefore(fmt.now) =>
                const Tag('Not used', icon: Symbols.schedule_rounded),
              PassState.active => Tag(fmt.day(pass.pickupAt)),
            },
      onTap: () => context.open(Feature.passes, arg: pass.id),
    );
  }
}

/// One gate pass. The front desk can check its code here too.
class PassPage extends StatelessWidget {
  const PassPage(this.id, {super.key});

  final String id;

  @override
  Widget build(BuildContext context) {
    final desk = context.watch<FrontDeskStore>();
    context.select((SchoolClock c) => c.today);
    final pass = desk.pass(id);
    if (pass == null) {
      return PageFrame(
        title: 'Gate pass',
        children: [
          EmptyState(
            title: 'This pass is gone',
            message: 'It may have been made on another phone.',
            action: 'Go back',
            onAction: () => Navigator.maybePop(context),
          ),
        ],
      );
    }
    final atDesk = context.watch<SessionStore>().role == Role.frontDesk;
    final parent = context.watch<DirectoryStore>().person(pass.createdBy);
    final canCheck =
        atDesk &&
        pass.state != PassState.cancelled &&
        sameDay(pass.pickupAt, context.fmt.now);
    Widget page(Widget ticket, [Widget? foot]) => PageFrame(
      title: 'Gate pass',
      bottom: foot,
      children: [
        ticket,
        Section(
          title: 'Made by',
          child: PersonTile(
            parent,
            trailing: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                RoundButton(
                  icon: Symbols.chat_rounded,
                  label: 'Chat with ${parent.displayName}',
                  color: context.colors.accent,
                  onTap: () {
                    final me = context.read<SessionStore>().me;
                    final thread = context.read<ChatStore>().openWith(
                      me.id,
                      parent.id,
                    );
                    context.open(Feature.chat, arg: thread.id);
                  },
                ),
                RoundButton(
                  icon: Symbols.call_rounded,
                  label: 'Call ${parent.displayName}',
                  color: context.colors.accent,
                  onTap: () => callNumber(context, parent.phone),
                ),
              ],
            ),
          ),
        ),
      ],
    );
    if (canCheck) {
      return PassCheck(
        expecting: pass.id,
        builder: (context, ticket, foot) => page(ticket, foot),
      );
    }
    return page(
      PassTicket(
        pass: pass,
        stamp: passStamp(context, pass),
        stub: _StubNote(pass),
      ),
    );
  }
}

/// What the stub says when there is no code to type.
class _StubNote extends StatelessWidget {
  const _StubNote(this.pass);

  final GatePass pass;

  @override
  Widget build(BuildContext context) {
    final fmt = context.fmt;
    return Text(switch (pass.state) {
      PassState.used =>
        'Left ${fmt.dayInline(pass.usedAt ?? pass.pickupAt)} at '
            '${fmt.time(pass.usedAt ?? pass.pickupAt)}.',
      PassState.cancelled => 'This pass no longer opens the gate.',
      PassState.active when daysBetween(fmt.now, pass.pickupAt) < 0 =>
        'Nobody used this pass. The code no longer works.',
      PassState.active => 'The front desk checks the code when they leave.',
    }, style: context.type.body.copyWith(color: BadgeInk.ink));
  }
}
