import 'package:material_ui/material_ui.dart';

import '../../core/core.dart';
import 'paper_look.dart';
import 'photo.dart';
import 'sheet_layout.dart';

/// A sheet of school paper: a name and a date along the top, then the page.
class Sheet extends StatelessWidget {
  const Sheet({
    super.key,
    required this.name,
    required this.child,
    this.date = '',
    this.foot,
  });

  final String name;
  final String date;

  /// The ruled part.
  final Widget child;

  /// Under a thicker line at the bottom, where a teacher writes the marks.
  final Widget? foot;

  /// Wider than this and it stops looking like something you could hold.
  static const maxWidth = 480.0;

  /// The size of everything on the paper, when it is this wide.
  static double unit(double width) => width / SheetLayout.width;

  @override
  Widget build(BuildContext context) {
    final look = PaperLook.of(context);
    return SheetWidth(
      child: DecoratedBox(
        decoration: BoxDecoration(
          color: look.face,
          borderRadius: BorderRadius.circular(3),
        ),
        position: DecorationPosition.background,
        child: DecoratedBox(
          position: DecorationPosition.foreground,
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(3),
            border: Border.all(color: look.edge),
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              SheetHead(name: name, date: date),
              child,
              ?foot,
            ],
          ),
        ),
      ),
    );
  }
}

/// The strip with a name on the left and a date on the right.
class SheetHead extends StatelessWidget {
  const SheetHead({super.key, required this.name, required this.date});

  final String name;
  final String date;

  @override
  Widget build(BuildContext context) {
    final look = PaperLook.of(context);
    return LayoutBuilder(
      builder: (context, box) {
        final unit = Sheet.unit(box.maxWidth);
        TextStyle style(double size, FontWeight weight) => SheetLayout.writing(
          look.ink,
        ).copyWith(fontSize: size * unit, height: 1.2, fontWeight: weight);
        return Container(
          height: SheetLayout.head * unit,
          padding: EdgeInsets.only(
            left: SheetLayout.left * unit,
            right: SheetLayout.right * unit,
          ),
          decoration: BoxDecoration(
            border: Border(bottom: BorderSide(color: look.margin, width: 1.2)),
          ),
          child: Row(
            spacing: 12 * unit,
            children: [
              Expanded(
                child: FitText(
                  name,
                  textScaler: TextScaler.noScaling,
                  style: style(15.5, FontWeight.w600),
                ),
              ),
              Text(
                date,
                textScaler: TextScaler.noScaling,
                style: style(13.5, FontWeight.w400).copyWith(color: look.faint),
              ),
            ],
          ),
        );
      },
    );
  }
}

/// Finished writing on ruled paper, with the photo that came with it.
class SheetPage extends StatelessWidget {
  const SheetPage(this.layout, {super.key, this.photo, this.who = ''});

  final SheetLayout layout;

  /// The photo as it is stored.
  final String? photo;

  /// Whose words these are, for screen readers.
  final String who;

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, box) {
      final unit = Sheet.unit(box.maxWidth);
      return SizedBox(
        height: layout.height * unit,
        child: Stack(
          children: [
            Positioned.fill(
              child: Semantics(
                label: layout.text.trim().isEmpty
                    ? '$who sent a photo'
                    : '$who wrote: ${layout.text}',
                child: CustomPaint(
                  painter: SheetPainter(
                    look: PaperLook.of(context),
                    layout: layout,
                  ),
                ),
              ),
            ),
            if (photo case final photo?)
              Positioned(
                left: SheetLayout.left * unit,
                top: layout.photoTop * unit,
                width: SheetLayout.photoWidth * unit,
                height: SheetLayout.photoHeight * unit,
                child: PhotoPrint(photo),
              ),
          ],
        ),
      );
    },
  );
}

/// Keeps whatever holds a sheet no wider than the sheet itself.
class SheetWidth extends StatelessWidget {
  const SheetWidth({super.key, required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) => Center(
    heightFactor: 1,
    child: ConstrainedBox(
      constraints: const BoxConstraints(maxWidth: Sheet.maxWidth),
      child: child,
    ),
  );
}

/// Something to do with a sheet, in line with its left edge.
class UnderSheet extends StatelessWidget {
  const UnderSheet({super.key, required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) => SheetWidth(
    child: Padding(
      padding: const EdgeInsets.only(top: 14),
      child: Align(
        alignment: AlignmentDirectional.centerStart,
        heightFactor: 1,
        child: child,
      ),
    ),
  );
}

/// An empty ruled page with a few words resting on it.
class BlankPage extends StatelessWidget {
  const BlankPage({super.key, required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) => CustomPaint(
    painter: SheetPainter(look: PaperLook.of(context)),
    child: Padding(
      padding: const EdgeInsets.fromLTRB(44, 56, 28, 64),
      child: Center(
        heightFactor: 1,
        // Its own patch of paper, so the lines do not run through the words.
        child: ColoredBox(
          color: PaperLook.of(context).face,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
            child: child,
          ),
        ),
      ),
    ),
  );
}

/// The student's words again at the phone's own text size. The page keeps one
/// layout for everyone, which is small for someone who reads large text.
class WordsLarge extends StatelessWidget {
  const WordsLarge(this.text, {super.key});

  final String text;

  @override
  Widget build(BuildContext context) =>
      !context.largeText || text.trim().isEmpty
      ? const SizedBox.shrink()
      : Section(
          title: 'In large text',
          child: Text(text, style: context.type.body),
        );
}
