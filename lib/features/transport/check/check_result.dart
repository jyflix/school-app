import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../../app/nav.dart';
import '../../../core/core.dart';
import '../../../data/data.dart';
import '../shared/words.dart';
import '../trip/big_action.dart';
import 'bus_side.dart';

/// Today's check once it is saved: the bus, stamped, and what comes next.
class CheckResult extends StatelessWidget {
  const CheckResult(this.check, {super.key, required this.onAgain});

  final VehicleCheck check;
  final VoidCallback onAgain;

  @override
  Widget build(BuildContext context) {
    final p = context.colors;
    final type = context.type;
    final fmt = context.fmt;
    final ok = check.allClear;
    final principal = context.read<DirectoryStore>().firstWithRole(Role.admin);
    final failed = [
      for (final e in check.passed.entries)
        if (!e.value) e.key.toLowerCase(),
    ];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 520),
            child: AspectRatio(
              aspectRatio: BusSide.size.aspectRatio,
              child: Stack(
                clipBehavior: Clip.none,
                alignment: Alignment.center,
                children: [
                  Positioned.fill(child: BusSide(marks: check.passed)),
                  _Stamped(
                    ok ? 'READY' : 'NOT READY',
                    detail: fmt.time(check.date),
                    color: ok ? p.goodText : p.badText,
                  ),
                ],
              ),
            ),
          ),
        ),
        const SizedBox(height: 14),
        Text(
          ok ? 'Ready to drive' : 'The office has been told',
          style: type.display,
        ),
        const SizedBox(height: 6),
        Text(
          ok
              ? 'All ${check.passed.length} checks were fine.'
              : '${principal.displayName} has a message about the '
                    '${Fmt.list(failed)}. Talk to the office before you set off.',
          style: type.body.copyWith(color: p.inkSoft),
        ),
        const SizedBox(height: 18),
        Facts([
          ('Fuel', Fmt.percent(check.fuelPercent / 100)),
          ('Odometer', grouped(check.odometer)),
          if (check.note.isNotEmpty) ('Note', check.note),
        ]),
        const SizedBox(height: 20),
        if (ok)
          BigAction(
            'Go to the run',
            icon: Symbols.directions_bus_rounded,
            onTap: () => context.open(Feature.trip),
          )
        else
          BigAction(
            'Message the office',
            icon: Symbols.chat_rounded,
            onTap: () {
              final me = context.read<SessionStore>().me.id;
              final thread = context.read<ChatStore>().openWith(
                me,
                principal.id,
              );
              context.open(Feature.chat, arg: thread.id);
            },
          ),
        AppButton(
          'Check it again',
          kind: ButtonKind.plain,
          wide: true,
          onPressed: onAgain,
        ),
      ],
    );
  }
}

/// A stamp on a paper label, so that it can be read on top of the drawing.
class _Stamped extends StatefulWidget {
  const _Stamped(this.text, {required this.detail, required this.color});

  final String text;
  final String detail;
  final Color color;

  @override
  State<_Stamped> createState() => _StampedState();
}

class _StampedState extends State<_Stamped> {
  bool _landed = false;

  static const _angle = -.12;

  @override
  Widget build(BuildContext context) => Stack(
    children: [
      Positioned.fill(
        child: Transform.rotate(
          angle: _angle,
          child: AnimatedOpacity(
            opacity: _landed || context.calm ? 1 : 0,
            duration: context.motion(Motion.quick),
            child: DecoratedBox(
              decoration: BoxDecoration(
                color: context.colors.canvas,
                borderRadius: BorderRadius.circular(9),
              ),
            ),
          ),
        ),
      ),
      Stamp(
        widget.text,
        detail: widget.detail,
        color: widget.color,
        size: 36,
        angle: _angle,
        // Without motion the stamp is down from the start, and says so while the
        // page is still being built.
        onLand: context.calm ? null : () => setState(() => _landed = true),
      ),
    ],
  );
}
