import 'dart:math' as math;

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/nav.dart';
import '../../core/core.dart';
import '../../data/data.dart';
import 'photo.dart';
import 'sheet_layout.dart';

/// Opens a photo of someone's work on its own, to look at closely. [strokes]
/// are the red pen on its page, and [room] is where the photo is stuck there.
void viewPhoto(
  BuildContext context,
  WorkPhoto photo, {
  required String name,
  List<PenStroke> strokes = const [],
  Rect room = Rect.zero,
}) => context.push<void>(
  _PhotoView(photo, name: name, strokes: strokes, room: room),
  name: 'photo',
);

class _PhotoView extends StatefulWidget {
  const _PhotoView(
    this.photo, {
    required this.name,
    required this.strokes,
    required this.room,
  });

  final WorkPhoto photo;
  final String name;
  final List<PenStroke> strokes;
  final Rect room;

  @override
  State<_PhotoView> createState() => _PhotoViewState();
}

class _PhotoViewState extends State<_PhotoView>
    with SingleTickerProviderStateMixin {
  final _view = TransformationController();
  late final AnimationController _move = AnimationController(
    vsync: this,
    duration: Motion.base,
  )..addListener(() => _view.value = _path.transform(_move.value));
  var _path = Matrix4Tween(begin: Matrix4.identity(), end: Matrix4.identity());

  /// The part of the screen the photo can be seen in.
  Size _window = Size.zero;
  Offset _tapped = Offset.zero;

  static const _closest = 5.0;

  double get _scale => _view.value.getMaxScaleOnAxis();
  bool get _zoomed => _scale > 1.01;

  @override
  void dispose() {
    _move.dispose();
    _view.dispose();
    super.dispose();
  }

  /// Comes closer or steps back, keeping whatever is [at] this spot there.
  void _zoom(double scale, Offset at) {
    final next = scale.clamp(1.0, _closest);
    final under = _view.toScene(at);
    // The photo always fills the window it is seen through.
    double shift(double at, double under, double size) =>
        (at - under * next).clamp(size * (1 - next), 0.0);
    final to = Matrix4.translationValues(
      shift(at.dx, under.dx, _window.width),
      shift(at.dy, under.dy, _window.height),
      0,
    )..multiply(Matrix4.diagonal3Values(next, next, 1));
    if (context.calm) return setState(() => _view.value = to);
    _path = Matrix4Tween(begin: _view.value.clone(), end: to);
    _move.forward(from: 0);
  }

  @override
  Widget build(BuildContext context) {
    final p = context.colors;
    final type = context.type;
    final side = PageFrame.margin(context);
    final padding = MediaQuery.paddingOf(context);
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: overlayFor(p.brightness),
      child: Scaffold(
        backgroundColor: p.canvas,
        body: Column(
          children: [
            Padding(
              padding: EdgeInsetsDirectional.fromSTEB(
                math.max(6, side - 14),
                padding.top + 5,
                side,
                5,
              ),
              child: Row(
                spacing: 6,
                children: [
                  RoundButton(
                    icon: Symbols.close_rounded,
                    label: 'Close',
                    onTap: () => Navigator.maybePop(context),
                  ),
                  Expanded(child: Text(widget.name, style: type.heading)),
                ],
              ),
            ),
            Expanded(
              child: LayoutBuilder(
                builder: (context, box) {
                  _window = box.biggest;
                  return GestureDetector(
                    onDoubleTapDown: (d) => _tapped = d.localPosition,
                    onDoubleTap: () => _zoom(_zoomed ? 1 : 2.5, _tapped),
                    child: InteractiveViewer(
                      transformationController: _view,
                      minScale: 1,
                      maxScale: _closest,
                      onInteractionStart: (_) => _move.stop(),
                      child: _photo(context),
                    ),
                  );
                },
              ),
            ),
            Padding(
              padding: EdgeInsets.fromLTRB(side, 10, side, padding.bottom + 10),
              child: ListenableBuilder(
                listenable: _view,
                builder: (context, hint) => Row(
                  spacing: 10,
                  children: [
                    RoundButton(
                      icon: Symbols.remove_rounded,
                      label: 'Zoom out',
                      background: p.surface,
                      onTap: _zoomed ? () => _step(1 / 1.7) : null,
                    ),
                    Expanded(child: hint!),
                    RoundButton(
                      icon: Symbols.add_rounded,
                      label: 'Zoom in',
                      background: p.surface,
                      onTap: _scale < _closest - .01 ? () => _step(1.7) : null,
                    ),
                  ],
                ),
                child: Text(
                  'Pinch or tap twice to zoom',
                  style: type.caption,
                  textAlign: TextAlign.center,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  void _step(double by) => _zoom(_scale * by, _window.center(Offset.zero));

  Widget _photo(BuildContext context) => PhotoReader(
    widget.photo,
    builder: (context, image, shape) => shape == null
        ? const SizedBox.shrink()
        : Center(
            child: AspectRatio(
              aspectRatio: shape,
              child: CustomPaint(
                foregroundPainter: _InkOnPhoto(
                  widget.strokes,
                  picture: SheetLayout.pictureIn(widget.room, shape),
                  color: context.colors.pen,
                ),
                child: Image(
                  image: image,
                  fit: BoxFit.fill,
                  semanticLabel: 'Photo of the work',
                ),
              ),
            ),
          ),
  );
}

/// The strokes of a page, as far as they are on the photo.
class _InkOnPhoto extends CustomPainter {
  const _InkOnPhoto(this.strokes, {required this.picture, required this.color});

  final List<PenStroke> strokes;

  /// Where the photo is on the page.
  final Rect picture;
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    if (strokes.isEmpty) return;
    canvas
      ..clipRect(Offset.zero & size)
      ..scale(size.width / picture.width)
      ..translate(-picture.left, -picture.top);
    PenPainter(
      strokes,
      color: color,
    ).paint(canvas, const Size(SheetLayout.width, 0));
  }

  @override
  bool shouldRepaint(_InkOnPhoto old) =>
      old.strokes != strokes || old.picture != picture || old.color != color;
}
