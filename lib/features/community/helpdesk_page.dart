import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../app/nav.dart';
import '../../core/core.dart';
import '../../data/data.dart';
import 'looks.dart';
export 'ticket_page.dart';

/// Whether someone answers requests, rather than only sending them.
bool runsHelpdesk(Role role) => role == Role.frontDesk || role == Role.admin;

/// How a request is getting on, from the side of whoever is looking.
extension StatusLook on TicketStatus {
  String get label => switch (this) {
    TicketStatus.open => 'Waiting',
    TicketStatus.working => 'In hand',
    TicketStatus.solved => 'Solved',
  };

  Tone get tone => switch (this) {
    TicketStatus.open => Tone.warn,
    TicketStatus.working => Tone.accent,
    TicketStatus.solved => Tone.good,
  };
}

/// Requests to the school office: a broken tap, a slow computer, a worry.
class HelpdeskPage extends StatelessWidget {
  const HelpdeskPage({super.key});

  @override
  Widget build(BuildContext context) {
    final desk = context.watch<FrontDeskStore>();
    final me = context.watch<SessionStore>().me;
    final office = runsHelpdesk(me.role);
    final tickets = desk.tickets(raisedBy: office ? null : me.id);
    return PageFrame(
      title: 'Helpdesk',
      subtitle: office
          ? desk.openTickets == 0
                ? 'Nothing waiting'
                : '${desk.openTickets} still to solve'
          : 'Tell the office what needs fixing',
      floating: FloatingAction(
        'Ask for help',
        icon: Symbols.add_rounded,
        onTap: () => showSheet<void>(
          context,
          title: 'What is wrong?',
          builder: (_) => const _AskForm(),
        ),
      ),
      children: [
        if (tickets.isEmpty)
          EmptyState(
            title: office ? 'Everything works' : 'No requests yet',
            message: office
                ? 'When someone needs help, it will land here.'
                : 'Something broken, or something on your mind? Ask, and you '
                      'can follow what happens here.',
          ),
        for (final status in TicketStatus.values)
          if ([
                for (final t in tickets)
                  if (t.status == status) t,
              ]
              case final group when group.isNotEmpty)
            Section(
              title: '${status.label} (${group.length})',
              top: status == tickets.first.status ? 6 : 28,
              child: Rows(
                indent: 58,
                children: [
                  for (final t in group)
                    RowTile(
                      key: ValueKey(t.id),
                      leading: IconMark(
                        t.area.icon,
                        quiet: t.status == TicketStatus.solved,
                      ),
                      title: t.title,
                      subtitle: _about(context, t, office: office),
                      onTap: () => context.open(Feature.helpdesk, arg: t.id),
                    ),
                ],
              ),
            ),
        const SizedBox(height: 72),
      ],
    );
  }

  static String _about(BuildContext context, Ticket t, {required bool office}) {
    final when = context.fmt.agoInline(t.raisedAt);
    if (t.replies.isNotEmpty) {
      final last = t.replies.last;
      return '${context.read<DirectoryStore>().nameOf(last.authorId)}: '
          '${last.text}';
    }
    return office
        ? '${context.read<DirectoryStore>().nameOf(t.raisedBy)}, $when'
        : '${t.area.label}, $when';
  }
}

class _AskForm extends StatefulWidget {
  const _AskForm();

  @override
  State<_AskForm> createState() => _AskFormState();
}

class _AskFormState extends State<_AskForm> {
  final _title = TextEditingController();
  final _details = TextEditingController();
  TicketArea _area = TicketArea.building;
  bool _tried = false;

  @override
  void dispose() {
    _title.dispose();
    _details.dispose();
    super.dispose();
  }

  void _send() {
    setState(() => _tried = true);
    if (_title.text.trim().isEmpty) {
      Haptic.warn(context);
      return;
    }
    context.read<FrontDeskStore>().raise(
      title: _title.text.trim(),
      details: _details.text.trim(),
      area: _area,
      raisedBy: context.read<SessionStore>().me.id,
    );
    Haptic.success(context);
    Toast.show(context, 'Sent to the front desk', icon: Symbols.send_rounded);
    Navigator.pop(context);
  }

  @override
  Widget build(BuildContext context) => KeepWriting(
    fields: [_title, _details],
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: 18,
      children: [
        AppField(
          label: 'In a few words',
          controller: _title,
          hint: 'The projector in Room 201 is upside down',
          maxLength: 70,
          error: _tried && _title.text.trim().isEmpty
              ? 'Write what is wrong.'
              : null,
          onChanged: (_) => setState(() {}),
        ),
        Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const FieldLabel('What is it about?'),
            const SizedBox(height: 8),
            Choices<TicketArea>(
              wrap: true,
              options: [for (final a in TicketArea.values) (a, a.label)],
              icons: {for (final a in TicketArea.values) a: a.icon},
              value: _area,
              onChanged: (a) => setState(() => _area = a),
            ),
          ],
        ),
        AppField(
          label: 'Anything else? (optional)',
          controller: _details,
          lines: 3,
          maxLength: 600,
        ),
        AppButton('Send', wide: true, onPressed: _send),
      ],
    ),
  );
}
