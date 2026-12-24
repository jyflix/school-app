import 'package:material_ui/material_ui.dart';

import '../../../core/core.dart';
import '../../../data/data.dart';
import '../shared/seat_plan.dart';

/// The last look before a run ends: the bus with its roof off, and a light that
/// goes from the front to the back seat once the driver has walked down it.
///
/// While [stillOn] is not empty it cannot be ticked.
class SeatCheck extends StatefulWidget {
  const SeatCheck({
    super.key,
    required this.seats,
    required this.stillOn,
    required this.checked,
    required this.onCheck,
  });

  final int seats;
  final List<Student> stillOn;
  final bool checked;
  final VoidCallback onCheck;

  @override
  State<SeatCheck> createState() => _SeatCheckState();
}

class _SeatCheckState extends State<SeatCheck>
    with SingleTickerProviderStateMixin {
  late final _walk = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1300),
    value: widget.checked ? 1 : 0,
  );

  @override
  void dispose() {
    _walk.dispose();
    super.dispose();
  }

  void _check() {
    Haptic.success(context);
    context.calm ? _walk.value = 1 : _walk.forward();
    widget.onCheck();
  }

  @override
  Widget build(BuildContext context) {
    final p = context.colors;
    final type = context.type;
    final names = [for (final s in widget.stillOn) s.firstName];
    final blocked = names.isNotEmpty;
    final words = blocked
        ? '${Fmt.list(names.take(3).toList())}'
              '${names.length > 3 ? ' and ${names.length - 3} more' : ''} '
              '${names.length == 1 ? 'is' : 'are'} still on the bus'
        : widget.checked
        ? 'Every seat is empty'
        : 'I walked to the back and checked every seat';
    return Pressable(
      onTap: blocked || widget.checked ? null : _check,
      label: words,
      selected: widget.checked,
      excludeChildSemantics: true,
      radius: Corners.panel,
      child: Container(
        padding: const EdgeInsets.fromLTRB(16, 18, 16, 16),
        decoration: BoxDecoration(
          color: p.surface,
          borderRadius: BorderRadius.circular(Corners.panel),
        ),
        child: Column(
          children: [
            SeatPlan(
              seats: widget.seats,
              taken: widget.stillOn.length,
              walk: _walk,
            ),
            const SizedBox(height: 14),
            Row(
              children: [
                AnimatedContainer(
                  duration: context.motion(Motion.base),
                  width: 40,
                  height: 40,
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(12),
                    color: widget.checked ? p.accent : p.canvas,
                    border: Border.all(
                      width: 2.5,
                      color: widget.checked
                          ? p.accent
                          : blocked
                          ? p.line
                          : p.inkFaint,
                    ),
                  ),
                  child: DrawnTick(
                    done: widget.checked,
                    color: p.onAccent,
                    size: 24,
                    width: 3.6,
                  ),
                ),
                const SizedBox(width: 14),
                Expanded(
                  child: Swap(
                    value: words,
                    child: Text(
                      words,
                      style: type.heading.copyWith(
                        color: blocked ? p.warnText : null,
                      ),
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
