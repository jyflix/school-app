import 'package:material_ui/material_ui.dart';

import '../../core/core.dart';
import '../../data/data.dart';
import 'paper_look.dart';
import 'photo.dart';
import 'photo_view.dart';
import 'sheet.dart';
import 'sheet_layout.dart';

/// A photo stuck onto a page with a strip of tape, as large as its room allows.
/// The white around it is [edge] wide.
class PhotoPrint extends StatelessWidget {
  const PhotoPrint(this.photo, {super.key, required this.edge});

  final WorkPhoto photo;
  final double edge;

  @override
  Widget build(BuildContext context) {
    final look = PaperLook.of(context);
    return PhotoReader(
      photo,
      builder: (context, image, shape) => Padding(
        padding: EdgeInsets.all(edge),
        child: Center(
          child: AspectRatio(
            aspectRatio: shape ?? 4 / 3,
            child: Stack(
              clipBehavior: Clip.none,
              fit: StackFit.expand,
              children: [
                Positioned(
                  left: -edge,
                  top: -edge,
                  right: -edge,
                  bottom: -edge,
                  child: DecoratedBox(
                    decoration: BoxDecoration(
                      color: Colors.white,
                      border: Border.all(color: look.edge),
                    ),
                  ),
                ),
                if (shape != null)
                  Image(
                    image: image,
                    fit: BoxFit.fill,
                    gaplessPlayback: true,
                    semanticLabel: 'Photo of the work',
                  ),
                Positioned(
                  top: -edge - 9,
                  left: 0,
                  right: 0,
                  child: Center(
                    child: Transform.rotate(
                      angle: -.04,
                      child: Container(
                        width: 62,
                        height: 18,
                        color: look.deep.withValues(alpha: .78),
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// A round button that shows up on any photo.
class PhotoButton extends StatelessWidget {
  const PhotoButton({
    super.key,
    required this.icon,
    required this.label,
    required this.onTap,
  });

  final IconData icon;
  final String label;
  final VoidCallback onTap;

  static const size = 44.0;

  /// From the edge of the photo.
  static const inset = 9.0;

  @override
  Widget build(BuildContext context) => RoundButton(
    icon: icon,
    label: label,
    color: Colors.white,
    background: const Color(0xFF14171F),
    size: size,
    iconSize: 22,
    onTap: onTap,
  );
}

/// The button that opens the photo on a page large, with the red pen on it.
///
/// It goes over the page in a [Stack], not on it: a page under the red pen
/// keeps every touch to itself.
class LookCloser extends StatelessWidget {
  const LookCloser(
    this.layout, {
    super.key,
    required this.name,
    this.strokes = const [],
    this.head = 0,
  });

  final SheetLayout layout;

  /// Whose work it is.
  final String name;
  final List<PenStroke> strokes;

  /// What lies above the ruled part, in the page's own units.
  final double head;

  @override
  Widget build(BuildContext context) => Positioned.fill(
    child: LayoutBuilder(
      builder: (context, box) {
        final unit = Sheet.unit(box.maxWidth);
        final room = layout.photoRoom;
        return Stack(
          children: [
            Positioned(
              left: room.right * unit - PhotoButton.inset - PhotoButton.size,
              top:
                  (head + room.bottom) * unit -
                  PhotoButton.inset -
                  PhotoButton.size,
              child: PhotoButton(
                icon: Symbols.zoom_in_rounded,
                label: 'Look closer at the photo',
                onTap: () => viewPhoto(
                  context,
                  layout.photo!,
                  name: name,
                  strokes: strokes,
                  room: room,
                ),
              ),
            ),
          ],
        );
      },
    ),
  );
}
