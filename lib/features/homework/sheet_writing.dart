import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../../core/core.dart';
import 'paper_look.dart';
import 'photo.dart';
import 'sheet.dart';
import 'sheet_layout.dart';

/// The page while it is being written: the words sit on the ruled lines as they
/// are typed.
class SheetWriting extends StatelessWidget {
  const SheetWriting({
    super.key,
    required this.controller,
    required this.focus,
    required this.onChanged,
    required this.photo,
    required this.onAddPhoto,
    required this.onRemovePhoto,
  });

  final TextEditingController controller;
  final FocusNode focus;
  final ValueChanged<String> onChanged;
  final String? photo;
  final VoidCallback onAddPhoto;
  final VoidCallback onRemovePhoto;

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, box) {
      final p = context.colors;
      final look = PaperLook.of(context);
      final unit = Sheet.unit(box.maxWidth);
      // Nobody has drawn on this page yet, so it can follow the phone's text
      // size. Once handed in it takes the layout everyone shares.
      final zoom = MediaQuery.textScalerOf(context).scale(1).clamp(1.0, 1.6);
      final style = SheetLayout.writing(look.ink, unit * zoom);
      final top = SheetLayout.top * unit * zoom;
      final room = SheetLayout.least * unit - top - 20 * unit;
      return CustomPaint(
        painter: SheetPainter(look: look, zoom: zoom),
        child: Padding(
          padding: EdgeInsets.fromLTRB(
            SheetLayout.left * unit,
            top,
            // The caret keeps a little room to itself.
            math.max(0, SheetLayout.right * unit - 3),
            20 * unit,
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Stack(
                children: [
                  MediaQuery.withNoTextScaling(
                    child: TextField(
                      controller: controller,
                      focusNode: focus,
                      onChanged: onChanged,
                      style: style,
                      minLines: photo == null
                          ? (room / (SheetLayout.pitch * unit * zoom)).floor()
                          : 3,
                      maxLines: null,
                      keyboardType: TextInputType.multiline,
                      textCapitalization: TextCapitalization.sentences,
                      cursorColor: p.accent,
                      cursorWidth: 2,
                      cursorHeight: 21 * unit * zoom,
                      scrollPadding: const EdgeInsets.fromLTRB(20, 80, 20, 48),
                      decoration: InputDecoration(
                        hintText: 'Write your work here, or',
                        hintStyle: style.copyWith(color: look.faint),
                        isCollapsed: true,
                        filled: false,
                        contentPadding: EdgeInsets.zero,
                        border: InputBorder.none,
                        enabledBorder: InputBorder.none,
                        focusedBorder: InputBorder.none,
                      ),
                    ),
                  ),
                  // A blank page offers the other way to fill it.
                  if (photo == null)
                    Positioned(
                      top: SheetLayout.pitch * unit * zoom * 1.4,
                      child: ListenableBuilder(
                        listenable: controller,
                        builder: (context, _) => AnimatedSwitcher(
                          duration: context.motion(Motion.quick),
                          child: controller.text.trim().isNotEmpty
                              ? const SizedBox.shrink()
                              : AppButton(
                                  'Add a photo',
                                  small: true,
                                  kind: ButtonKind.soft,
                                  icon: Symbols.add_a_photo_rounded,
                                  onPressed: onAddPhoto,
                                ),
                        ),
                      ),
                    ),
                ],
              ),
              if (photo case final photo?)
                Padding(
                  padding: EdgeInsets.only(top: 16 * unit),
                  child: Align(
                    alignment: AlignmentDirectional.centerStart,
                    child: SizedBox(
                      width: SheetLayout.photoWidth * unit,
                      height: SheetLayout.photoHeight * unit,
                      child: PhotoPrint(photo, onRemove: onRemovePhoto),
                    ),
                  ),
                ),
            ],
          ),
        ),
      );
    },
  );
}
