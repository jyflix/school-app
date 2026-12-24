import 'package:material_symbols_icons/symbols.dart';
import 'package:material_ui/material_ui.dart';

import '../motion/effects.dart';
import '../motion/motion.dart';
import '../theme/theme.dart';

/// Slide to confirm, for things that must not happen by accident: paying,
/// letting a child go, ending a route.
///
/// Screen readers and keyboards get an ordinary button.
class SlideAction extends StatefulWidget {
  const SlideAction(
    this.label, {
    super.key,
    required this.onDone,
    this.icon = Symbols.arrow_forward_rounded,
    this.color,
    this.onColor,
  });

  final String label;

  /// Called once, when the thumb reaches the end. Null turns it off.
  final VoidCallback? onDone;
  final IconData icon;

  /// Defaults to the role's colour.
  final Color? color;
  final Color? onColor;

  @override
  State<SlideAction> createState() => _SlideActionState();
}

class _SlideActionState extends State<SlideAction>
    with SingleTickerProviderStateMixin {
  static const _height = 62.0;
  static const _inset = 5.0;
  static const _thumb = _height - _inset * 2;

  /// Where the thumb is, 0 to 1.
  late final AnimationController _at = AnimationController(
    vsync: this,
    duration: Motion.slow,
  );
  bool _done = false;
  bool _focused = false;

  bool get _enabled => widget.onDone != null && !_done;

  @override
  void dispose() {
    _at.dispose();
    super.dispose();
  }

  void _finish() {
    if (!_enabled) return;
    setState(() => _done = true);
    Haptic.success(context);
    if (context.calm) {
      _at.value = 1;
    } else {
      _at.animateTo(1, duration: Motion.base, curve: Motion.enter);
    }
    widget.onDone!();
  }

  void _release() {
    if (_done) return;
    if (_at.value > .82) return _finish();
    context.calm
        ? _at.value = 0
        : _at.animateTo(0, duration: Motion.slow, curve: Motion.pop);
  }

  @override
  Widget build(BuildContext context) {
    final p = context.colors;
    final fill = widget.onDone == null ? p.inkFaint : widget.color ?? p.accent;
    final ink = widget.onDone == null ? p.canvas : widget.onColor ?? p.onAccent;
    return Semantics(
      button: true,
      enabled: _enabled,
      label: widget.label,
      excludeSemantics: true,
      onTap: _enabled ? _finish : null,
      child: FocusableActionDetector(
        enabled: _enabled,
        onShowFocusHighlight: (v) => setState(() => _focused = v),
        actions: {
          ActivateIntent: CallbackAction<ActivateIntent>(
            onInvoke: (_) {
              _finish();
              return null;
            },
          ),
        },
        child: LayoutBuilder(
          builder: (context, box) {
            final travel = box.maxWidth - _thumb - _inset * 2;
            return GestureDetector(
              behavior: HitTestBehavior.opaque,
              onHorizontalDragUpdate: _enabled
                  ? (d) => _at.value += d.delta.dx / travel
                  : null,
              onHorizontalDragEnd: _enabled ? (_) => _release() : null,
              onHorizontalDragCancel: _enabled ? _release : null,
              child: AnimatedBuilder(
                animation: _at,
                builder: (context, _) {
                  final t = _at.value.clamp(0.0, 1.0);
                  return Container(
                    width: box.maxWidth,
                    height: _height,
                    decoration: BoxDecoration(
                      color: p.tint(fill),
                      borderRadius: BorderRadius.circular(_height / 2),
                      border: _focused
                          ? Border.all(color: p.ink, width: 2.5)
                          : null,
                    ),
                    child: Stack(
                      alignment: Alignment.center,
                      children: [
                        Opacity(
                          opacity: (1 - t * 1.8).clamp(0, 1),
                          child: Padding(
                            padding: const EdgeInsets.only(
                              left: _thumb + 14,
                              right: 20,
                            ),
                            child: Text(
                              widget.label,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: context.type.label.copyWith(
                                color: widget.onDone == null
                                    ? p.inkFaint
                                    : p.ink,
                              ),
                            ),
                          ),
                        ),
                        Positioned(
                          left: _inset,
                          top: _inset,
                          bottom: _inset,
                          width: _thumb + travel * t,
                          child: DecoratedBox(
                            decoration: BoxDecoration(
                              color: fill,
                              borderRadius: BorderRadius.circular(_thumb / 2),
                            ),
                            child: Align(
                              alignment: _done
                                  ? Alignment.center
                                  : Alignment.centerRight,
                              child: SizedBox.square(
                                dimension: _thumb,
                                child: Center(
                                  child: _done
                                      ? DrawnTick(
                                          color: ink,
                                          size: 30,
                                          width: 3.6,
                                        )
                                      : Icon(widget.icon, color: ink, size: 26),
                                ),
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),
                  );
                },
              ),
            );
          },
        ),
      ),
    );
  }
}
