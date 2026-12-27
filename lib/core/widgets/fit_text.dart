import 'dart:math' as math;

import 'package:flutter/rendering.dart';
import 'package:material_ui/material_ui.dart';

/// [style] as [Text] shows it, for measuring: heavier on a phone that is set to
/// bold text.
TextStyle asShown(BuildContext context, TextStyle style) =>
    MediaQuery.boldTextOf(context)
    ? style.merge(const TextStyle(fontWeight: FontWeight.bold))
    : style;

/// How wide [text] is on one line, at the phone's text size unless [scaler] says
/// otherwise.
double lineWidth(
  BuildContext context,
  String text,
  TextStyle style, {
  TextScaler? scaler,
}) {
  final painter = TextPainter(
    text: TextSpan(text: text, style: asShown(context, style)),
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

/// A sentence or two in the middle of something, on lines of about the same
/// length, so that no word is left alone on the last one.
class EvenLines extends StatelessWidget {
  const EvenLines(this.text, {super.key, this.style});

  final String text;
  final TextStyle? style;

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, box) {
      final painter = TextPainter(
        text: TextSpan(
          text: text,
          style: asShown(
            context,
            DefaultTextStyle.of(context).style.merge(style),
          ),
        ),
        textScaler: MediaQuery.textScalerOf(context),
        textDirection: Directionality.of(context),
      )..layout(maxWidth: box.maxWidth);
      final height = painter.height;
      // The narrowest it can be without needing another line.
      var enough = box.maxWidth.isFinite ? box.maxWidth : painter.width;
      for (var narrow = enough / 2; enough - narrow > 2;) {
        final between = (narrow + enough) / 2;
        painter.layout(maxWidth: between);
        painter.height > height ? narrow = between : enough = between;
      }
      painter.dispose();
      return Center(
        heightFactor: 1,
        child: SizedBox(
          width: enough,
          child: Text(text, textAlign: TextAlign.center, style: style),
        ),
      );
    },
  );
}

/// Text that wraps as usual, and gets a little smaller where its longest word
/// would otherwise be broken in two.
class WholeWords extends StatelessWidget {
  const WholeWords(
    this.text, {
    super.key,
    this.style,
    this.textAlign,
    this.textScaler,
    this.maxLines,
    this.overflow,
    this.textWidthBasis,
  });

  final String text;
  final TextStyle? style;
  final TextAlign? textAlign;

  /// Replaces the phone's own text size.
  final TextScaler? textScaler;
  final int? maxLines;
  final TextOverflow? overflow;
  final TextWidthBasis? textWidthBasis;

  @override
  Widget build(BuildContext context) => _RoomForWords(
    child: Text(
      text,
      style: style,
      textAlign: textAlign,
      textScaler: textScaler,
      maxLines: maxLines,
      overflow: overflow,
      textWidthBasis: textWidthBasis,
    ),
  );
}

/// Gives text at least the width of its longest word, and draws it smaller when
/// there is less than that. Works out the size itself instead of with a
/// [LayoutBuilder], which cannot stand inside a row of equal heights.
class _RoomForWords extends SingleChildRenderObjectWidget {
  const _RoomForWords({required super.child});

  @override
  RenderObject createRenderObject(BuildContext context) =>
      _RenderRoomForWords();
}

class _RenderRoomForWords extends RenderProxyBox {
  double _scale = 1;

  /// How much smaller the text is drawn when it gets [width].
  double _scaleFor(double width) {
    final word = child!.getMinIntrinsicWidth(double.infinity);
    return word > width && width > 0 ? width / word : 1;
  }

  static BoxConstraints _inside(BoxConstraints box, double scale) => scale == 1
      ? box
      : BoxConstraints(
          minWidth: box.minWidth / scale,
          // A hair more, so that rounding does not break the word after all.
          maxWidth: box.maxWidth / scale + .01,
          maxHeight: box.maxHeight / scale,
        );

  @override
  void performLayout() {
    _scale = _scaleFor(constraints.maxWidth);
    child!.layout(_inside(constraints, _scale), parentUsesSize: true);
    size = constraints.constrain(child!.size * _scale);
  }

  @override
  Size computeDryLayout(BoxConstraints constraints) {
    final scale = _scaleFor(constraints.maxWidth);
    return constraints.constrain(
      child!.getDryLayout(_inside(constraints, scale)) * scale,
    );
  }

  @override
  double computeMinIntrinsicHeight(double width) {
    final scale = _scaleFor(width);
    return child!.getMinIntrinsicHeight(width / scale) * scale;
  }

  @override
  double computeMaxIntrinsicHeight(double width) {
    final scale = _scaleFor(width);
    return child!.getMaxIntrinsicHeight(width / scale) * scale;
  }

  @override
  double? computeDistanceToActualBaseline(TextBaseline baseline) =>
      switch (super.computeDistanceToActualBaseline(baseline)) {
        final distance? => distance * _scale,
        _ => null,
      };

  @override
  double? computeDryBaseline(
    BoxConstraints constraints,
    TextBaseline baseline,
  ) {
    final scale = _scaleFor(constraints.maxWidth);
    final distance = child!.getDryBaseline(
      _inside(constraints, scale),
      baseline,
    );
    return distance == null ? null : distance * scale;
  }

  Matrix4 get _shrink => Matrix4.diagonal3Values(_scale, _scale, 1);

  @override
  void applyPaintTransform(RenderBox child, Matrix4 transform) {
    if (_scale != 1) transform.multiply(_shrink);
  }

  @override
  bool hitTestChildren(BoxHitTestResult result, {required Offset position}) =>
      result.addWithPaintTransform(
        transform: _shrink,
        position: position,
        hitTest: (result, position) =>
            super.hitTestChildren(result, position: position),
      );

  @override
  void paint(PaintingContext context, Offset offset) {
    if (_scale == 1) {
      layer = null;
      return super.paint(context, offset);
    }
    layer = context.pushTransform(
      needsCompositing,
      offset,
      _shrink,
      super.paint,
      oldLayer: layer as TransformLayer?,
    );
  }
}
