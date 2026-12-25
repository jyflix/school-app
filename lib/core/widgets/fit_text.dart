import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import 'roomy.dart';

/// How wide [text] is on one line, at the phone's text size unless [scaler] says
/// otherwise.
double lineWidth(
  BuildContext context,
  String text,
  TextStyle style, {
  TextScaler? scaler,
}) {
  final painter = TextPainter(
    text: TextSpan(text: text, style: style),
    textScaler: scaler ?? MediaQuery.textScalerOf(context),
    textDirection: Directionality.of(context),
    maxLines: 1,
  )..layout();
  final width = painter.width + 1;
  painter.dispose();
  return width;
}

/// One line of text that gets a little smaller to fit, and is only cut short
/// when that is not enough.
class FitText extends StatelessWidget {
  const FitText(
    this.text, {
    super.key,
    this.style,
    this.smallest = .7,
    this.beside = const [],
    this.textAlign,
    this.textScaler,
  });

  final String text;
  final TextStyle? style;

  /// How far the text may shrink, as a share of its size.
  final double smallest;

  /// What stands next to it in as much room. They all shrink alike, as far as
  /// the longest of them has to.
  final List<String> beside;
  final TextAlign? textAlign;

  /// Replaces the phone's own text size.
  final TextScaler? textScaler;

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, box) {
      final scaler = textScaler ?? MediaQuery.textScalerOf(context);
      final full = DefaultTextStyle.of(context).style.merge(style);
      final width = [text, ...beside]
          .map((words) => lineWidth(context, words, full, scaler: scaler))
          .reduce(math.max);
      final fit = (box.maxWidth / width).clamp(smallest, 1.0);
      return Text(
        text,
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        textAlign: textAlign,
        textScaler: scaler,
        style: full.copyWith(fontSize: full.fontSize! * fit),
      );
    },
  );
}

/// Text that wraps as usual. With large text it gets a little smaller when its
/// longest word would otherwise be broken in two.
class WholeWords extends StatelessWidget {
  const WholeWords(
    this.text, {
    super.key,
    this.style,
    this.textAlign,
    this.maxLines,
    this.overflow,
  });

  final String text;
  final TextStyle? style;
  final TextAlign? textAlign;
  final int? maxLines;
  final TextOverflow? overflow;

  @override
  Widget build(BuildContext context) {
    Text words(TextStyle? style) => Text(
      text,
      style: style,
      textAlign: textAlign,
      maxLines: maxLines,
      overflow: overflow,
    );
    if (!context.largeText) return words(style);
    return LayoutBuilder(
      builder: (context, box) {
        final full = DefaultTextStyle.of(context).style.merge(style);
        final painter = TextPainter(
          text: TextSpan(text: text, style: full),
          textScaler: MediaQuery.textScalerOf(context),
          textDirection: Directionality.of(context),
        )..layout();
        final longest = painter.minIntrinsicWidth + 1;
        painter.dispose();
        if (longest <= box.maxWidth) return words(full);
        return words(
          full.copyWith(fontSize: full.fontSize! * box.maxWidth / longest),
        );
      },
    );
  }
}
