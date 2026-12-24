import 'package:material_ui/material_ui.dart';

import '../theme/theme.dart';
import 'motion.dart';

/// Makes anything tappable: it dips under the finger, works from a keyboard and
/// reads as a button to screen readers.
class Pressable extends StatefulWidget {
  const Pressable({
    super.key,
    required this.child,
    required this.onTap,
    this.onLongPress,
    this.label,
    this.selected,
    this.dip = .97,
    this.radius = Corners.tile,
    this.haptic = true,
    this.excludeChildSemantics = false,
  });

  final Widget child;

  /// Null turns the whole thing off.
  final VoidCallback? onTap;
  final VoidCallback? onLongPress;

  /// What screen readers say. Defaults to the text inside.
  final String? label;

  /// Set for toggles and choices, so their state is announced.
  final bool? selected;

  /// How far it shrinks while held.
  final double dip;

  /// Corner radius of the keyboard focus ring.
  final double radius;
  final bool haptic;
  final bool excludeChildSemantics;

  @override
  State<Pressable> createState() => _PressableState();
}

class _PressableState extends State<Pressable> {
  bool _down = false;
  bool _focused = false;

  bool get _enabled => widget.onTap != null;

  void _setDown(bool value) {
    if (_down != value && mounted) setState(() => _down = value);
  }

  void _activate() {
    if (!_enabled) return;
    if (widget.haptic) Haptic.tap(context);
    widget.onTap!();
  }

  @override
  Widget build(BuildContext context) {
    final calm = context.calm;
    return MergeSemantics(
      child: Semantics(
        button: true,
        enabled: _enabled,
        selected: widget.selected,
        label: widget.label,
        excludeSemantics: widget.excludeChildSemantics,
        onTap: _enabled ? _activate : null,
        child: FocusableActionDetector(
          enabled: _enabled,
          mouseCursor: _enabled
              ? SystemMouseCursors.click
              : SystemMouseCursors.basic,
          onShowFocusHighlight: (v) => setState(() => _focused = v),
          actions: {
            ActivateIntent: CallbackAction<ActivateIntent>(
              onInvoke: (_) {
                _activate();
                return null;
              },
            ),
          },
          child: GestureDetector(
            behavior: HitTestBehavior.opaque,
            excludeFromSemantics: true,
            onTapDown: _enabled ? (_) => _setDown(true) : null,
            onTapUp: _enabled ? (_) => _setDown(false) : null,
            onTapCancel: _enabled ? () => _setDown(false) : null,
            onTap: _enabled ? _activate : null,
            onLongPress: widget.onLongPress,
            child: AnimatedScale(
              scale: _down && !calm ? widget.dip : 1,
              duration: _down ? const Duration(milliseconds: 90) : Motion.slow,
              curve: _down ? Curves.easeOut : Motion.pop,
              child: AnimatedOpacity(
                opacity: _down && calm ? .7 : 1,
                duration: Motion.quick,
                child: DecoratedBox(
                  position: DecorationPosition.foreground,
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(widget.radius),
                    border: _focused
                        ? Border.all(
                            color: context.colors.ink,
                            width: 2.5,
                            strokeAlign: BorderSide.strokeAlignOutside,
                          )
                        : null,
                  ),
                  child: widget.child,
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
