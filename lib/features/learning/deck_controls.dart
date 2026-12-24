import 'package:material_ui/material_ui.dart';

import '../../core/core.dart';

/// The two buttons that do what flicking does.
class SortButtons extends StatelessWidget {
  const SortButtons({super.key, required this.onAgain, required this.onKnown});

  final VoidCallback onAgain;
  final VoidCallback onKnown;

  @override
  Widget build(BuildContext context) {
    // Large words need the room more than the icons do.
    final icons = MediaQuery.textScalerOf(context).scale(10) < 13;
    return ConstrainedBox(
      constraints: const BoxConstraints(maxWidth: 420),
      child: Row(
        spacing: 10,
        children: [
          Expanded(
            flex: icons ? 1 : 4,
            child: AppButton(
              'Again',
              icon: icons ? Symbols.replay_rounded : null,
              kind: ButtonKind.soft,
              wide: true,
              onPressed: onAgain,
            ),
          ),
          Expanded(
            flex: icons ? 1 : 5,
            child: AppButton(
              'I know it',
              icon: icons ? Symbols.check_rounded : null,
              wide: true,
              onPressed: onKnown,
            ),
          ),
        ],
      ),
    );
  }
}

/// One line under the stack. It explains the two moves at first; once a card
/// has gone, it offers that card back.
class UnderStack extends StatelessWidget {
  const UnderStack({
    super.key,
    required this.turned,
    required this.last,
    required this.onBringBack,
  });

  /// Whether the top card shows its back.
  final bool turned;

  /// The card sorted last, if one was.
  final ({Object tag, String word})? last;
  final VoidCallback onBringBack;

  @override
  Widget build(BuildContext context) {
    final last = this.last;
    return SizedBox(
      height: MediaQuery.textScalerOf(context).scale(46),
      child: Center(
        child: Swap(
          value: last?.tag ?? turned,
          alignment: Alignment.center,
          child: last != null
              ? _BringBack(last.word, onTap: onBringBack)
              : Text(
                  turned
                      ? 'Flick right if you know it, left to see it again'
                      : 'Tap the card to turn it over',
                  textAlign: TextAlign.center,
                  maxLines: 2,
                  style: context.type.small.copyWith(height: 1.25),
                ),
        ),
      ),
    );
  }
}

class _BringBack extends StatelessWidget {
  const _BringBack(this.word, {required this.onTap});

  final String word;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final p = context.colors;
    final ink = p.isDark ? p.ink : p.accent;
    return Pressable(
      onTap: onTap,
      radius: Corners.control,
      child: Container(
        constraints: const BoxConstraints(minHeight: 44),
        padding: const EdgeInsets.symmetric(horizontal: 12),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(Symbols.undo_rounded, size: 20, color: ink),
            const SizedBox(width: 7),
            Flexible(
              child: Text(
                'Bring back “$word”',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: context.type.label.copyWith(color: ink, fontSize: 15),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
