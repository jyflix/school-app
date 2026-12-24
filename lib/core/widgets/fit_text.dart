import 'package:material_ui/material_ui.dart';

/// One line of text that gets a little smaller to fit, and is only cut short
/// when that is not enough.
class FitText extends StatelessWidget {
  const FitText(
    this.text, {
    super.key,
    required this.style,
    this.smallest = .7,
    this.textScaler,
  });

  final String text;
  final TextStyle style;

  /// How far the text may shrink, as a share of its size.
  final double smallest;

  /// Replaces the phone's own text size.
  final TextScaler? textScaler;

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, box) {
      final scaler = textScaler ?? MediaQuery.textScalerOf(context);
      final painter = TextPainter(
        text: TextSpan(
          text: text,
          style: DefaultTextStyle.of(context).style.merge(style),
        ),
        textScaler: scaler,
        textDirection: Directionality.of(context),
        maxLines: 1,
      )..layout();
      final fit = (box.maxWidth / (painter.width + 1)).clamp(smallest, 1.0);
      painter.dispose();
      return Text(
        text,
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        textScaler: scaler,
        style: style.copyWith(fontSize: style.fontSize! * fit),
      );
    },
  );
}
