import 'package:material_ui/material_ui.dart';

import '../../app/subject_tile.dart';
import '../../core/core.dart';
import '../../data/data.dart';

/// One side of a flashcard: the word on its subject's colour, or what it means
/// on paper.
class CardFace extends StatelessWidget {
  const CardFace(
    this.card,
    this.subjectId, {
    super.key,
    this.back = false,
    this.shade = 0,
  });

  final FlashCard card;
  final String subjectId;
  final bool back;

  /// Darkens cards further down the stack, 0 to 1.
  final double shade;

  static const _edge = 2.0;

  @override
  Widget build(BuildContext context) {
    final p = context.colors;
    final type = context.type;
    final look = SubjectLook.of(subjectId);
    final tile = tileLook(subjectId);
    final fill = back ? p.raised : tile.fill;
    final ink = back ? p.ink : tile.ink;
    return Container(
      // A thin cut edge, so cards of one colour can be told apart.
      padding: const EdgeInsets.all(_edge),
      decoration: BoxDecoration(
        color: p.canvas,
        borderRadius: BorderRadius.circular(Corners.sheet),
      ),
      child: Container(
        clipBehavior: Clip.antiAlias,
        decoration: BoxDecoration(
          color: Color.alphaBlend(Colors.black.withValues(alpha: shade), fill),
          borderRadius: BorderRadius.circular(Corners.sheet - _edge),
          border: back ? Border.all(color: p.line, width: 1.5) : null,
        ),
        padding: const EdgeInsets.fromLTRB(18, 16, 18, 14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Icon(
                  look.icon,
                  size: 22,
                  fill: 1,
                  color: back ? look.color : ink,
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    back ? card.front : DirectoryStore.subject(subjectId).name,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: type.label.copyWith(
                      fontSize: 15,
                      color: back ? p.inkSoft : ink,
                    ),
                  ),
                ),
                Icon(
                  Symbols.flip_rounded,
                  size: 21,
                  color: back ? p.inkFaint : ink.withValues(alpha: .85),
                ),
              ],
            ),
            const SizedBox(height: 8),
            Expanded(
              child: FitText(
                back ? card.back : card.front,
                style: (back ? type.title : type.display).copyWith(
                  color: ink,
                  height: 1.2,
                ),
                sizes: back
                    ? const [28, 25, 22, 19.5, 17]
                    : const [44, 38, 33, 28, 24, 20],
              ),
            ),
            const SizedBox(height: 14),
          ],
        ),
      ),
    );
  }
}

/// Centred text at the largest of [sizes] that fits, scrolling if none does.
class FitText extends StatelessWidget {
  const FitText(
    this.text, {
    super.key,
    required this.style,
    required this.sizes,
  });

  final String text;
  final TextStyle style;

  /// From largest to smallest.
  final List<double> sizes;

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, box) {
      final scaler = MediaQuery.textScalerOf(context);
      final size = sizes.firstWhere(
        (size) => _fits(context, box, scaler, size),
        orElse: () => sizes.last,
      );
      return Center(
        child: SingleChildScrollView(
          child: Text(
            text,
            textAlign: TextAlign.center,
            style: style.copyWith(fontSize: size),
          ),
        ),
      );
    },
  );

  bool _fits(
    BuildContext context,
    BoxConstraints box,
    TextScaler scaler,
    double size,
  ) {
    TextPainter measure(String text) => TextPainter(
      text: TextSpan(
        text: text,
        style: asShown(context, style.copyWith(fontSize: size)),
      ),
      textDirection: Directionality.of(context),
      textAlign: TextAlign.center,
      textScaler: scaler,
    )..layout(maxWidth: box.maxWidth);

    final whole = measure(text);
    final tall = whole.height > box.maxHeight;
    whole.dispose();
    if (tall) return false;
    // A long word must not break in the middle either.
    for (final word in text.split(RegExp(r'\s+'))) {
      final one = TextPainter(
        text: TextSpan(
          text: word,
          style: asShown(context, style.copyWith(fontSize: size)),
        ),
        textDirection: Directionality.of(context),
        textScaler: scaler,
        maxLines: 1,
      )..layout();
      final wide = one.width > box.maxWidth;
      one.dispose();
      if (wide) return false;
    }
    return true;
  }
}
