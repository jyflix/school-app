import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../../core/core.dart';

/// Feeds a ticket out of a slot in short pushes. [t] runs from 0 to 1, when the
/// slot is gone.
class TicketPrinter extends StatelessWidget {
  const TicketPrinter(this.t, this.ticket, {super.key});

  final double t;
  final Widget ticket;

  static const _pushes = 5;

  /// When the whole ticket is out and the slot starts to close.
  static const _out = .88;

  @override
  Widget build(BuildContext context) {
    final p = context.colors;
    final feed = (t / _out).clamp(0.0, 1.0) * _pushes;
    final whole = feed.floor();
    final out = (whole + Motion.enter.transform(feed - whole)) / _pushes;
    final slot = 1 - ((t - _out) / (1 - _out)).clamp(0.0, 1.0);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        // The slot is wider than the ticket, which keeps its own width all the
        // way out. Made narrower, its words would break in other places.
        Stack(
          clipBehavior: Clip.none,
          children: [
            SizedBox(height: 8 * slot),
            Positioned(
              left: -7,
              right: -7,
              top: 0,
              bottom: 0,
              child: DecoratedBox(
                decoration: BoxDecoration(
                  color: p.ink.withValues(alpha: slot),
                  borderRadius: BorderRadius.circular(4),
                ),
              ),
            ),
          ],
        ),
        ClipRect(
          child: Align(
            alignment: Alignment.bottomCenter,
            heightFactor: math.min(1, out),
            child: ticket,
          ),
        ),
      ],
    );
  }
}
