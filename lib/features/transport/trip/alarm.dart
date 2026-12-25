import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../../app/contact.dart';
import '../../../core/core.dart';
import '../../../data/data.dart';
import '../shared/words.dart';
import 'big_action.dart';

/// Press and hold to raise the alarm.
///
/// The ring round it fills while it is held. Letting go early does nothing. A
/// plain tap, which is also what screen readers and keyboards do, asks first.
class AlarmButton extends StatefulWidget {
  const AlarmButton({super.key, required this.trip});

  final Trip trip;

  /// How long it has to be held.
  static const hold = Duration(milliseconds: 1600);

  @override
  State<AlarmButton> createState() => _AlarmButtonState();
}

class _AlarmButtonState extends State<AlarmButton>
    with SingleTickerProviderStateMixin {
  late final _ring =
      AnimationController(
        vsync: this,
        duration: AlarmButton.hold,
        reverseDuration: Motion.base,
        // It measures a person's hold, so it is as long without animations.
        animationBehavior: AnimationBehavior.preserve,
      )..addStatusListener((s) {
        if (s.isCompleted) _raise();
      });

  @override
  void dispose() {
    _ring.dispose();
    super.dispose();
  }

  Future<void> _raise() async {
    _ring.value = 0;
    await raiseAlarm(context, widget.trip);
  }

  Future<void> _ask() async {
    final sure = await confirm(
      context,
      title: 'Do you need help?',
      message:
          'The school office is told at once, with where you are and who is on '
          'the bus. To skip this question, press and hold.',
      action: 'Tell the office now',
      danger: true,
    );
    if (sure && mounted) await raiseAlarm(context, widget.trip);
  }

  /// What has become of the driver's last call for help. Null when there was
  /// none, or it was dealt with long enough ago to have been about another run.
  String? _told(BuildContext context) {
    final fmt = context.fmt;
    final last = context.watch<TransportStore>().lastAlarm(
      widget.trip.routeId,
      driverId: context.watch<SessionStore>().me.id,
    );
    return switch (last) {
      null => null,
      BusAlarm(isOpen: true) => 'Office told ${fmt.time(last.at)}',
      _ when fmt.now.difference(last.dealtAt!) < const Duration(hours: 1) =>
        '${context.read<DirectoryStore>().nameOf(last.dealtBy)} has it',
      _ => null,
    };
  }

  void _press() {
    Haptic.tap(context);
    _ring.forward(from: 0);
  }

  void _release() {
    if (_ring.isAnimating) _ring.reverse();
  }

  @override
  Widget build(BuildContext context) {
    final p = context.colors;
    final told = _told(context);
    return Semantics(
      button: true,
      label: 'Emergency. ${told ?? 'Hold to tell the office'}.',
      onTap: _ask,
      excludeSemantics: true,
      child: FocusableActionDetector(
        actions: {
          ActivateIntent: CallbackAction<ActivateIntent>(
            onInvoke: (_) => _ask(),
          ),
        },
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: _ask,
          // A long press rather than a raw touch, so a tap still means a tap.
          // The ring starts with the finger, which is why it is filled by hand.
          onTapDown: (_) => _press(),
          onTapUp: (_) => _release(),
          onTapCancel: () {},
          onLongPressEnd: (_) => _release(),
          onLongPressCancel: _release,
          child: AnimatedBuilder(
            animation: _ring,
            builder: (context, _) => _Face(_ring.value, told, p),
          ),
        ),
      ),
    );
  }
}

class _Face extends StatelessWidget {
  const _Face(this.held, this.told, this.p);

  final double held;

  /// Says that the office already knows.
  final String? told;
  final Palette p;

  @override
  Widget build(BuildContext context) {
    final holding = held > 0;
    return DecoratedBox(
      decoration: BoxDecoration(
        color: p.raised,
        borderRadius: BorderRadius.circular(40),
        border: Border.all(color: p.isDark ? p.line : p.canvas, width: 2),
      ),
      child: Padding(
        padding: const EdgeInsetsDirectional.fromSTEB(6, 6, 18, 6),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            CustomPaint(
              painter: _RingPainter(held, p),
              child: SizedBox.square(
                dimension: 52,
                child: Center(
                  child: Transform.scale(
                    scale: 1 + held * .18,
                    child: Icon(
                      Symbols.e911_emergency_rounded,
                      size: 27,
                      fill: 1,
                      color: p.badText,
                    ),
                  ),
                ),
              ),
            ),
            const SizedBox(width: 9),
            Flexible(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  // These shrink rather than being cut: it has to be readable.
                  FittedBox(
                    fit: BoxFit.scaleDown,
                    child: Text(
                      'Emergency',
                      style: context.type.label.copyWith(
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                  FittedBox(
                    fit: BoxFit.scaleDown,
                    child: Text(
                      holding ? 'Keep holding' : told ?? 'Press and hold',
                      style: context.type.caption.copyWith(
                        color: holding || told != null ? p.badText : p.inkSoft,
                        height: 1.2,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _RingPainter extends CustomPainter {
  const _RingPainter(this.held, this.p);

  final double held;
  final Palette p;

  @override
  void paint(Canvas canvas, Size size) {
    final c = size.center(Offset.zero);
    final r = size.shortestSide / 2;
    canvas.drawCircle(c, r, Paint()..color = p.tint(p.bad, .14));
    if (held == 0) return;
    canvas.drawArc(
      Rect.fromCircle(center: c, radius: r - 2.5),
      -math.pi / 2,
      held * math.pi * 2,
      false,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeCap = StrokeCap.round
        ..strokeWidth = 5
        ..color = p.bad,
    );
  }

  @override
  bool shouldRepaint(_RingPainter old) => old.held != held || old.p != p;
}

/// Tells the office straight away, then says so and asks what happened.
Future<void> raiseAlarm(BuildContext context, Trip trip) async {
  final transport = context.read<TransportStore>();
  final me = context.read<SessionStore>().me;
  final riders = transport.onBoard(trip).length;
  transport.sos(
    trip.routeId,
    me.id,
    '${whereabouts(context, trip)}, with '
    '${Fmt.count(riders, 'child', 'children')} on board.',
  );
  Haptic.warn(context);
  await showSheet<void>(
    context,
    title: 'The office has been told',
    message:
        'They can see where you are and who is on the bus. '
        'What has happened?',
    builder: (_) => _WhatHappened(trip),
  );
}

class _WhatHappened extends StatefulWidget {
  const _WhatHappened(this.trip);

  final Trip trip;

  @override
  State<_WhatHappened> createState() => _WhatHappenedState();
}

class _WhatHappenedState extends State<_WhatHappened> {
  static const _options = [
    ('Someone is hurt', Symbols.personal_injury_rounded),
    ('The bus has broken down', Symbols.car_repair_rounded),
    ('There has been a crash', Symbols.minor_crash_rounded),
    ('I need help with a rider', Symbols.group_rounded),
  ];

  /// What has been added to the alarm so far.
  final _sent = <String>{};

  void _send(String what) {
    if (!_sent.add(what)) return;
    context.read<TransportStore>().sos(
      widget.trip.routeId,
      context.read<SessionStore>().me.id,
      '$what.',
    );
    Haptic.success(context);
    setState(() {});
  }

  @override
  Widget build(BuildContext context) {
    final p = context.colors;
    final directory = context.watch<DirectoryStore>();
    final alarm = context.watch<TransportStore>().lastAlarm(
      widget.trip.routeId,
      driverId: context.watch<SessionStore>().me.id,
    );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: 10,
      children: [
        if (alarm != null && !alarm.isOpen)
          Note(
            '${directory.nameOf(alarm.dealtBy)} has your call for help.',
            icon: Symbols.support_agent_rounded,
            tone: Tone.good,
          ),
        for (final (what, icon) in _options)
          Pressable(
            onTap: _sent.contains(what) ? null : () => _send(what),
            label: _sent.contains(what) ? '$what. The office knows' : what,
            excludeChildSemantics: true,
            child: AnimatedContainer(
              duration: context.motion(Motion.base),
              constraints: const BoxConstraints(minHeight: 64),
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
              decoration: BoxDecoration(
                color: _sent.contains(what) ? p.tint(p.good) : p.surface,
                borderRadius: BorderRadius.circular(Corners.tile),
              ),
              child: Row(
                children: [
                  Icon(icon, size: 26, color: p.ink),
                  const SizedBox(width: 14),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(what, style: context.type.heading),
                        if (_sent.contains(what))
                          Text(
                            'The office knows',
                            style: context.type.small.copyWith(
                              color: p.goodText,
                            ),
                          ),
                      ],
                    ),
                  ),
                  if (_sent.contains(what))
                    DrawnTick(color: p.goodText, size: 26),
                ],
              ),
            ),
          ),
        const SizedBox(height: 4),
        BigAction(
          'Call the school',
          icon: Symbols.call_rounded,
          onTap: () => callNumber(context, directory.info.phone),
        ),
        AppButton(
          'Back to the run',
          kind: ButtonKind.plain,
          wide: true,
          onPressed: () => Navigator.pop(context),
        ),
      ],
    );
  }
}
