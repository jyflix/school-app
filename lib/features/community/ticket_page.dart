import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../core/core.dart';
import '../../data/data.dart';
import 'composer.dart';
import 'helpdesk_page.dart' show runsHelpdesk;
import 'one_step.dart';

/// One request: how far it has got, and what was said about it.
class TicketPage extends StatelessWidget {
  const TicketPage({super.key, required this.ticketId});

  final String ticketId;

  @override
  Widget build(BuildContext context) {
    final desk = context.watch<FrontDeskStore>();
    final directory = context.read<DirectoryStore>();
    final me = context.watch<SessionStore>().me;
    final ticket = desk.ticket(ticketId);
    final office = runsHelpdesk(me.role);
    if (ticket == null || (!office && ticket.raisedBy != me.id)) {
      return const PageFrame(
        title: 'Helpdesk',
        children: [
          EmptyState(
            title: 'This request is not here',
            message: 'It may belong to another account.',
            moment: 1.25,
          ),
        ],
      );
    }
    final p = context.colors;
    final type = context.type;
    final fmt = context.fmt;
    final solved = ticket.status == TicketStatus.solved;
    void setStatus(TicketStatus s) {
      desk.setStatus(ticket.id, s, me.id);
      s == TicketStatus.solved ? Haptic.success(context) : Haptic.tap(context);
    }

    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: overlayFor(p.brightness),
      child: Column(
        children: [
          Expanded(
            child: MediaQuery.removePadding(
              context: context,
              removeBottom: true,
              child: PageFrame(
                title: ticket.title,
                subtitle:
                    '${ticket.area.label}, from '
                    '${ticket.raisedBy == me.id ? 'you' : directory.nameOf(ticket.raisedBy)}, '
                    '${fmt.dayInline(ticket.raisedAt)}',
                children: [
                  const SizedBox(height: 6),
                  _Path(ticket.status),
                  const SizedBox(height: 22),
                  if (office)
                    OneStep(
                      value: ticket.status,
                      child: Row(
                        spacing: 10,
                        children: [
                          if (ticket.status == TicketStatus.open)
                            Expanded(
                              child: AppButton(
                                'Take it on',
                                wide: true,
                                kind: ButtonKind.soft,
                                onPressed: () =>
                                    setStatus(TicketStatus.working),
                              ),
                            ),
                          Expanded(
                            child: AppButton(
                              solved ? 'Open it again' : 'It is solved',
                              wide: true,
                              kind: solved
                                  ? ButtonKind.soft
                                  : ButtonKind.primary,
                              onPressed: () => setStatus(
                                solved
                                    ? TicketStatus.open
                                    : TicketStatus.solved,
                              ),
                            ),
                          ),
                        ],
                      ),
                    )
                  else if (solved)
                    AppButton(
                      'It is still not right',
                      wide: true,
                      kind: ButtonKind.soft,
                      onPressed: () => setStatus(TicketStatus.open),
                    ),
                  if (ticket.details.isNotEmpty) ...[
                    const SizedBox(height: 24),
                    Text(ticket.details, style: type.body),
                  ],
                  if (ticket.replies.isNotEmpty) ...[
                    const SizedBox(height: 26),
                    for (final (i, r) in ticket.replies.indexed)
                      Reveal(
                        key: ValueKey(r.at),
                        order: i,
                        child: _Reply(r, mine: r.authorId == me.id),
                      ),
                  ],
                ],
              ),
            ),
          ),
          Material(
            type: MaterialType.transparency,
            child: Padding(
              padding: EdgeInsets.only(
                bottom: MediaQuery.viewInsetsOf(context).bottom,
              ),
              child: Composer(
                about: ticket.id,
                hint: 'Write a reply',
                onSend: (text) => desk.replyTo(ticket.id, me.id, text),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _Reply extends StatelessWidget {
  const _Reply(this.reply, {required this.mine});

  final TicketReply reply;
  final bool mine;

  @override
  Widget build(BuildContext context) {
    final p = context.colors;
    final author = context.read<DirectoryStore>().find(reply.authorId);
    return Padding(
      padding: const EdgeInsets.only(bottom: 16),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Avatar(author, size: 36),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  '${mine ? 'You' : author?.displayName ?? 'Someone who left'}, '
                  '${context.fmt.agoInline(reply.at)}',
                  style: context.type.caption,
                ),
                const SizedBox(height: 4),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 14,
                    vertical: 10,
                  ),
                  decoration: BoxDecoration(
                    color: mine ? p.wash : p.surface,
                    borderRadius: const BorderRadius.only(
                      topLeft: Radius.circular(6),
                      topRight: Radius.circular(18),
                      bottomLeft: Radius.circular(18),
                      bottomRight: Radius.circular(18),
                    ),
                  ),
                  child: Text(
                    reply.text,
                    style: context.type.body.copyWith(height: 1.4),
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

/// Three stops on a line: sent, in hand, solved. The line fills up as the
/// office gets to work.
class _Path extends StatelessWidget {
  const _Path(this.status);

  final TicketStatus status;

  @override
  Widget build(BuildContext context) {
    final p = context.colors;
    const stops = ['Sent', 'In hand', 'Solved'];
    return Semantics(
      label: 'Progress: ${stops[status.index]}',
      excludeSemantics: true,
      child: TweenAnimationBuilder<double>(
        tween: Tween(begin: 0, end: status.index.toDouble()),
        duration: context.motion(Motion.scene),
        curve: Motion.move,
        builder: (context, at, _) => Column(
          children: [
            CustomPaint(
              size: const Size(double.infinity, 28),
              painter: _PathPainter(
                at: at,
                accent: status == TicketStatus.solved && at > 1.9
                    ? p.good
                    : p.accent,
                rest: p.tint(p.ink, .16),
                canvas: p.canvas,
              ),
            ),
            const SizedBox(height: 6),
            Row(
              children: [
                for (final (i, s) in stops.indexed)
                  Expanded(
                    child: Text(
                      s,
                      textAlign: [
                        TextAlign.start,
                        TextAlign.center,
                        TextAlign.end,
                      ][i],
                      style: context.type.caption.copyWith(
                        color: i == status.index ? p.ink : p.inkFaint,
                        fontWeight: i == status.index
                            ? FontWeight.w700
                            : FontWeight.w500,
                      ),
                    ),
                  ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _PathPainter extends CustomPainter {
  _PathPainter({
    required this.at,
    required this.accent,
    required this.rest,
    required this.canvas,
  });

  /// Where the request has got to, 0 to 2.
  final double at;
  final Color accent;
  final Color rest;
  final Color canvas;

  @override
  void paint(Canvas c, Size size) {
    const r = 12.0;
    final y = size.height / 2;
    double x(num i) => r + (size.width - r * 2) * i / 2;
    final line = Paint()
      ..strokeWidth = 5
      ..strokeCap = StrokeCap.round;
    c
      ..drawLine(Offset(x(0), y), Offset(x(2), y), line..color = rest)
      ..drawLine(Offset(x(0), y), Offset(x(at), y), line..color = accent);
    for (var i = 0; i < 3; i++) {
      final reached = (at - i + .15).clamp(0.0, .15) / .15;
      c
        ..drawCircle(Offset(x(i), y), r, Paint()..color = rest)
        ..drawCircle(
          Offset(x(i), y),
          r * Motion.pop.transform(reached.toDouble()),
          Paint()..color = accent,
        );
      if (reached < 1) {
        c.drawCircle(
          Offset(x(i), y),
          r * .5 * (1 - reached),
          Paint()..color = canvas,
        );
      } else {
        c.drawPath(
          Path()
            ..moveTo(x(i) - 4.6, y + .4)
            ..lineTo(x(i) - 1.4, y + 3.8)
            ..lineTo(x(i) + 5, y - 3.4),
          Paint()
            ..style = PaintingStyle.stroke
            ..strokeWidth = 2.6
            ..strokeCap = StrokeCap.round
            ..strokeJoin = StrokeJoin.round
            ..color = canvas,
        );
      }
    }
  }

  @override
  bool shouldRepaint(_PathPainter old) =>
      old.at != at || old.accent != accent || old.rest != rest;
}
