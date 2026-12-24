import 'package:material_ui/material_ui.dart';

import '../../../core/core.dart';
import '../../../data/data.dart';
import '../trip/big_action.dart';
import 'bus_side.dart';
import 'check_items.dart';

/// The walk round the bus: the drawing with a point on everything to look at, and
/// under it the one to look at now.
class WalkRound extends StatefulWidget {
  const WalkRound({
    super.key,
    required this.marks,
    required this.onMark,
    this.nudge = 0,
  });

  /// What has been looked at so far, by name.
  final Map<String, bool?> marks;
  final void Function(String name, bool fine) onMark;

  /// Shakes the thing to look at next whenever this changes.
  final int nudge;

  @override
  State<WalkRound> createState() => _WalkRoundState();
}

class _WalkRoundState extends State<WalkRound> {
  /// What is in view when it is not simply the next one: a point that was tapped,
  /// or a problem that was just marked.
  CheckItem? _picked;

  CheckItem? get _next =>
      CheckItem.walk.where((i) => widget.marks[i.name] == null).firstOrNull;

  void _mark(CheckItem item, bool fine) {
    widget.onMark(item.name, fine);
    // A problem stays in view, so it can be taken back. Fine moves on.
    setState(() => _picked = fine ? null : item);
  }

  @override
  Widget build(BuildContext context) {
    final current = _picked ?? _next;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 520),
            child: _Drawing(
              marks: widget.marks,
              current: current,
              // Only to look at. The two buttons are what mark it.
              onTap: (item) => setState(() => _picked = item),
            ),
          ),
        ),
        const SizedBox(height: 12),
        Shake(
          trigger: widget.nudge,
          child: Swap(
            value: current?.name ?? 'done',
            child: current == null
                ? _AllLookedAt(widget.marks)
                : _LookAt(
                    current,
                    mark: widget.marks[current.name],
                    done: widget.marks.values.nonNulls.length,
                    onMark: (fine) => _mark(current, fine),
                    onNext: () => setState(() => _picked = null),
                  ),
          ),
        ),
      ],
    );
  }
}

class _Drawing extends StatefulWidget {
  const _Drawing({
    required this.marks,
    required this.current,
    required this.onTap,
  });

  final Map<String, bool?> marks;
  final CheckItem? current;
  final ValueChanged<CheckItem> onTap;

  @override
  State<_Drawing> createState() => _DrawingState();
}

class _DrawingState extends State<_Drawing>
    with SingleTickerProviderStateMixin {
  /// The bus rolls up to be checked when the page opens.
  late final _arrive = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1000),
  );
  bool _started = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_started) return;
    _started = true;
    context.calm ? _arrive.value = 1 : _arrive.forward();
  }

  @override
  void dispose() {
    _arrive.dispose();
    super.dispose();
  }

  static const _reach = 48.0;

  @override
  Widget build(BuildContext context) => AspectRatio(
    aspectRatio: BusSide.size.aspectRatio,
    child: LayoutBuilder(
      builder: (context, box) {
        final scale = box.maxWidth / BusSide.size.width;
        return Stack(
          clipBehavior: Clip.none,
          children: [
            Positioned.fill(
              child: ClipRect(
                child: AnimatedBuilder(
                  animation: _arrive,
                  builder: (context, _) => BusSide(
                    marks: widget.marks,
                    away: Motion.enter.transform(_arrive.value) - 1,
                  ),
                ),
              ),
            ),
            for (final (i, item) in CheckItem.walk.indexed)
              Positioned.fromRect(
                rect: Rect.fromCenter(
                  center: item.at * scale,
                  width: _reach,
                  height: _reach,
                ),
                child: FadeTransition(
                  opacity: CurvedAnimation(
                    parent: _arrive,
                    curve: Interval(.45 + i * .06, .55 + i * .06),
                  ),
                  child: _Point(
                    item,
                    mark: widget.marks[item.name],
                    current: item == widget.current,
                    onTap: () => widget.onTap(item),
                  ),
                ),
              ),
          ],
        );
      },
    ),
  );
}

class _Point extends StatelessWidget {
  const _Point(
    this.item, {
    required this.mark,
    required this.current,
    required this.onTap,
  });

  final CheckItem item;
  final bool? mark;
  final bool current;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final p = context.colors;
    final (fill, ink, icon) = switch (mark) {
      null when current => (p.accent, p.onAccent, item.icon),
      null => (p.raised, p.ink, item.icon),
      true => (p.isDark ? p.goodText : p.good, p.canvas, Symbols.check_rounded),
      false => (p.bad, const Color(0xFFFFFFFF), Symbols.priority_high_rounded),
    };
    return Pressable(
      onTap: onTap,
      dip: .86,
      radius: 24,
      label:
          '${item.name}: ${switch (mark) {
            null => 'not checked',
            true => 'fine',
            false => 'problem',
          }}',
      excludeChildSemantics: true,
      child: Center(
        child: AnimatedContainer(
          duration: context.motion(Motion.base),
          curve: Motion.pop,
          width: current ? 42 : 32,
          height: current ? 42 : 32,
          alignment: Alignment.center,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            color: fill,
            border: Border.all(
              width: 2.2,
              color: mark == null && !current ? p.inkFaint : p.canvas,
            ),
          ),
          child: Icon(
            icon,
            size: current ? 23 : 18,
            color: ink,
            fill: 1,
            weight: 700,
          ),
        ),
      ),
    );
  }
}

/// The thing to look at now, with two big answers.
class _LookAt extends StatelessWidget {
  const _LookAt(
    this.item, {
    required this.mark,
    required this.done,
    required this.onMark,
    required this.onNext,
  });

  final CheckItem item;
  final bool? mark;
  final int done;
  final ValueChanged<bool> onMark;

  /// Leaves a problem as it is and goes on.
  final VoidCallback onNext;

  @override
  Widget build(BuildContext context) {
    final type = context.type;
    final p = context.colors;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          switch (mark) {
            null => '${done + 1} of ${CheckItem.walk.length}',
            true => 'Marked as fine',
            false => 'Marked as a problem',
          },
          style: type.label.copyWith(
            color: switch (mark) {
              null => p.inkSoft,
              true => p.goodText,
              false => p.badText,
            },
          ),
        ),
        const SizedBox(height: 2),
        Text(item.name, style: type.display.copyWith(fontSize: 28)),
        const SizedBox(height: 4),
        Text(
          mark == false ? 'Say what is wrong in the note below.' : item.look,
          style: type.body.copyWith(color: p.inkSoft),
        ),
        const SizedBox(height: 16),
        Row(
          spacing: 10,
          children: [
            Expanded(
              // The one with the most to say gets the room.
              flex: mark == false ? 5 : 4,
              child: mark == false
                  ? BigAction(
                      'Fine after all',
                      kind: ButtonKind.soft,
                      onTap: () => onMark(true),
                    )
                  : BigAction(
                      'Problem',
                      kind: ButtonKind.danger,
                      onTap: () => onMark(false),
                    ),
            ),
            Expanded(
              flex: mark == false ? 4 : 5,
              child: mark == false
                  ? BigAction(
                      done == CheckItem.walk.length ? 'Done' : 'Next',
                      icon: Symbols.arrow_forward_rounded,
                      onTap: onNext,
                    )
                  : BigAction(
                      'Fine',
                      icon: Symbols.check_rounded,
                      onTap: () => onMark(true),
                    ),
            ),
          ],
        ),
      ],
    );
  }
}

class _AllLookedAt extends StatelessWidget {
  const _AllLookedAt(this.marks);

  final Map<String, bool?> marks;

  @override
  Widget build(BuildContext context) {
    final type = context.type;
    final p = context.colors;
    final failed = marks.values.where((m) => m == false).length;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: Row(
        children: [
          Container(
            width: 48,
            height: 48,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: p.tint(failed == 0 ? p.good : p.bad),
            ),
            child: failed == 0
                ? DrawnTick(color: p.goodText, size: 28, width: 4)
                : Icon(Symbols.priority_high_rounded, color: p.badText),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  failed == 0
                      ? 'All ${CheckItem.walk.length} are fine'
                      : Fmt.count(failed, 'problem'),
                  style: type.title,
                ),
                Text('Tap a point to change it.', style: type.small),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// The same walk as a plain list, for large text and screen readers.
class WalkList extends StatelessWidget {
  const WalkList({super.key, required this.marks, required this.onMark});

  final Map<String, bool?> marks;
  final void Function(String name, bool fine) onMark;

  @override
  Widget build(BuildContext context) => Rows(
    children: [
      for (final item in CheckItem.walk)
        Padding(
          padding: const EdgeInsets.symmetric(vertical: 14),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Icon(item.icon, size: 24, color: context.colors.inkSoft),
                  const SizedBox(width: 12),
                  Expanded(child: Text(item.name, style: context.type.heading)),
                ],
              ),
              Padding(
                padding: const EdgeInsets.only(top: 2, bottom: 10),
                child: Text(item.look, style: context.type.small),
              ),
              Choices<bool>(
                options: const [(true, 'Fine'), (false, 'Problem')],
                icons: const {
                  true: Symbols.check_rounded,
                  false: Symbols.priority_high_rounded,
                },
                value: marks[item.name],
                onChanged: (fine) => onMark(item.name, fine),
                wrap: true,
              ),
            ],
          ),
        ),
    ],
  );
}

/// A check with nothing looked at yet.
Map<String, bool?> blankMarks() => {
  for (final name in TransportStore.checklist) name: null,
};
