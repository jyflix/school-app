import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../../core/core.dart';
import '../../data/data.dart';
import 'paper_look.dart';
import 'photo_print.dart';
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
    required this.onViewPhoto,
  });

  final TextEditingController controller;
  final FocusNode focus;
  final ValueChanged<String> onChanged;
  final WorkPhoto? photo;
  final VoidCallback onAddPhoto;

  /// Null while the page is on its way. Then only what is on the paper shows.
  final VoidCallback? onRemovePhoto;
  final VoidCallback? onViewPhoto;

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
      final pitch = SheetLayout.pitchAt(unit * zoom);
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
                      minLines: photo == null ? (room / pitch).floor() : 3,
                      maxLines: null,
                      keyboardType: TextInputType.multiline,
                      textCapitalization: TextCapitalization.sentences,
                      cursorColor: p.accent,
                      cursorWidth: 2,
                      cursorHeight: 21 * unit * zoom,
                      scrollPadding: const EdgeInsets.fromLTRB(20, 80, 20, 48),
                      decoration: InputDecoration(
                        // The button below ends the sentence, so without it
                        // there is another one.
                        hintText: photo == null
                            ? 'Write your work here, or'
                            : onRemovePhoto == null
                            ? null
                            : 'Write more here if you like',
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
                      top: pitch * 1.4,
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
                    alignment: Alignment.centerLeft,
                    child: SizedBox.fromSize(
                      size: SheetLayout.photoSize(photo) * unit,
                      child: _photo(photo, SheetLayout.photoEdge * unit),
                    ),
                  ),
                ),
            ],
          ),
        ),
      );
    },
  );

  Widget _photo(WorkPhoto photo, double edge) => Stack(
    fit: StackFit.expand,
    children: [
      PhotoPrint(photo, edge: edge),
      if (onRemovePhoto case final remove?)
        Positioned(
          top: PhotoButton.inset,
          right: PhotoButton.inset,
          child: PhotoButton(
            icon: Symbols.close_rounded,
            label: 'Remove the photo',
            onTap: remove,
          ),
        ),
      if (onViewPhoto case final view?)
        // Across from the other, as a low photo has no room for two on one side.
        Positioned(
          bottom: PhotoButton.inset,
          left: PhotoButton.inset,
          child: PhotoButton(
            icon: Symbols.zoom_in_rounded,
            label: 'Look closer at the photo',
            onTap: view,
          ),
        ),
    ],
  );
}
