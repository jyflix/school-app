import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../../core/core.dart';
import '../../../data/data.dart';
import 'big_action.dart';

/// Lets the driver say how late the bus is and why. Every family still waiting
/// for it is told.
Future<void> reportLate(BuildContext context, Trip trip) => showSheet<void>(
  context,
  title: 'How late is the bus?',
  builder: (_) => _LateForm(trip),
);

class _LateForm extends StatefulWidget {
  const _LateForm(this.trip);

  final Trip trip;

  @override
  State<_LateForm> createState() => _LateFormState();
}

class _LateFormState extends State<_LateForm> {
  static const _reasons = [
    'Traffic',
    'Roadworks',
    'Weather',
    'Waiting for a rider',
    'Trouble with the bus',
  ];

  late int? _minutes = widget.trip.delayMinutes > 0
      ? widget.trip.delayMinutes
      : null;
  late String? _reason = widget.trip.delayReason.isEmpty
      ? null
      : widget.trip.delayReason;

  void _save(int minutes, String reason) {
    final transport = context.read<TransportStore>();
    transport.reportDelay(
      transport.trip(widget.trip.routeId, widget.trip.run),
      minutes,
      reason,
    );
    Haptic.success(context);
    Navigator.pop(context);
  }

  @override
  Widget build(BuildContext context) {
    final transport = context.read<TransportStore>();
    final families = {
      for (final s in transport.expected(widget.trip)) ...s.guardianIds,
    }.length;
    final ready = _minutes != null && _reason != null;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          spacing: 10,
          children: [
            for (final m in const [5, 10, 15])
              Expanded(
                child: _Minutes(
                  m,
                  selected: _minutes == m,
                  onTap: () => setState(() => _minutes = m),
                ),
              ),
          ],
        ),
        const SizedBox(height: 20),
        const FieldLabel('Why'),
        const SizedBox(height: 4),
        Choices<String>(
          options: [for (final r in _reasons) (r, r)],
          value: _reason,
          onChanged: (r) => setState(() => _reason = r),
          wrap: true,
        ),
        const SizedBox(height: 24),
        BigAction(
          ready
              ? families == 0
                    ? 'Save'
                    : 'Tell ${Fmt.count(families, 'family', 'families')}'
              : _minutes == null
              ? 'Choose how late'
              : 'Choose a reason',
          onTap: ready ? () => _save(_minutes!, _reason!) : null,
        ),
        if (widget.trip.delayMinutes > 0) ...[
          const SizedBox(height: 10),
          BigAction(
            'Back on time',
            kind: ButtonKind.soft,
            onTap: () => _save(0, ''),
          ),
        ],
      ],
    );
  }
}

class _Minutes extends StatelessWidget {
  const _Minutes(this.minutes, {required this.selected, required this.onTap});

  final int minutes;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final p = context.colors;
    final ink = selected ? p.onAccent : p.ink;
    return Pressable(
      onTap: onTap,
      selected: selected,
      label: '$minutes minutes',
      excludeChildSemantics: true,
      radius: Corners.panel,
      child: AnimatedContainer(
        duration: context.motion(Motion.base),
        constraints: const BoxConstraints(minHeight: 96),
        alignment: Alignment.center,
        padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 4),
        decoration: BoxDecoration(
          color: selected ? p.accent : p.surface,
          borderRadius: BorderRadius.circular(Corners.panel),
        ),
        child: FittedBox(
          fit: BoxFit.scaleDown,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                '$minutes',
                style: context.type.figure.copyWith(color: ink, height: 1),
              ),
              Text('min', style: context.type.label.copyWith(color: ink)),
            ],
          ),
        ),
      ),
    );
  }
}
