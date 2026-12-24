import 'dart:math' as math;

import 'package:flutter/services.dart';
import 'package:material_symbols_icons/symbols.dart';
import 'package:material_ui/material_ui.dart';

import '../motion/reveal.dart';
import '../theme/theme.dart';
import 'buttons.dart';

/// The frame around every page except Today.
///
/// A large title shrinks into the bar as the page scrolls. Give simple pages
/// [children], which are laid out in a column and follow each other in. Give
/// long lists [slivers] and wrap rows in [PageFrame.gutter].
class PageFrame extends StatelessWidget {
  const PageFrame({
    super.key,
    required this.title,
    this.subtitle,
    this.actions = const [],
    this.pinned,
    this.pinnedHeight = 60,
    this.children = const [],
    this.slivers = const [],
    this.bottom,
    this.floating,
    this.controller,
    this.isTab = false,
  });

  final String title;

  /// One line under the large title.
  final String? subtitle;
  final List<Widget> actions;

  /// Stays under the bar while the page scrolls, e.g. a search field.
  final Widget? pinned;
  final double pinnedHeight;

  final List<Widget> children;

  /// Shown after [children].
  final List<Widget> slivers;

  /// Stays at the bottom, above the keyboard. Usually one wide [AppButton].
  final Widget? bottom;

  /// A round action floating in the corner of a tab.
  final Widget? floating;
  final ScrollController? controller;

  /// Tab pages have no back button and leave room for the tab bar.
  final bool isTab;

  /// The side padding that centres content on wide screens.
  static double margin(BuildContext context) => math.max(
    Layout.margin,
    (MediaQuery.widthOf(context) - Layout.maxWidth) / 2,
  );

  /// Wraps a sliver in the page's side margins.
  static Widget gutter(BuildContext context, {required Widget sliver}) =>
      SliverPadding(
        padding: EdgeInsets.symmetric(horizontal: margin(context)),
        sliver: sliver,
      );

  @override
  Widget build(BuildContext context) {
    final p = context.colors;
    final type = context.type;
    final media = MediaQuery.of(context);
    final side = margin(context);
    final canPop = !isTab && Navigator.canPop(context);

    // The title may wrap, so measure it to know how tall the header is.
    final painter = TextPainter(
      text: TextSpan(text: title, style: type.display),
      textDirection: Directionality.of(context),
      textScaler: media.textScaler,
      maxLines: 3,
    )..layout(maxWidth: math.max(80, media.size.width - side * 2));
    final small = TextPainter(
      text: TextSpan(text: subtitle ?? '', style: type.small),
      textDirection: Directionality.of(context),
      textScaler: media.textScaler,
      maxLines: 2,
    )..layout(maxWidth: math.max(80, media.size.width - side * 2));
    final titleHeight =
        painter.height + (subtitle == null ? 0 : small.height + 5) + 14;
    painter.dispose();
    small.dispose();

    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: overlayFor(p.brightness),
      child: Scaffold(
        backgroundColor: p.canvas,
        body: Column(
          children: [
            Expanded(
              child: Stack(
                children: [
                  Positioned.fill(
                    child: Scrollbar(
                      controller: controller,
                      child: CustomScrollView(
                        controller: controller,
                        keyboardDismissBehavior:
                            ScrollViewKeyboardDismissBehavior.onDrag,
                        slivers: [
                          SliverPersistentHeader(
                            pinned: true,
                            delegate: _TitleDelegate(
                              title: title,
                              subtitle: subtitle,
                              actions: actions,
                              inset: media.padding.top,
                              titleHeight: titleHeight,
                              side: side,
                              canPop: canPop,
                              pinned: pinned,
                              pinnedHeight: pinned == null ? 0 : pinnedHeight,
                            ),
                          ),
                          if (children.isNotEmpty)
                            SliverPadding(
                              padding: EdgeInsets.symmetric(horizontal: side),
                              sliver: SliverToBoxAdapter(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.stretch,
                                  children: [
                                    for (final (i, c) in children.indexed)
                                      Reveal(order: i, child: c),
                                  ],
                                ),
                              ),
                            ),
                          ...slivers,
                          SliverToBoxAdapter(
                            child: SizedBox(
                              height:
                                  (bottom != null
                                      ? 24
                                      : media.padding.bottom + 32) +
                                  (floating != null ? 76 : 0),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                  if (floating != null)
                    PositionedDirectional(
                      end: side,
                      bottom: 16 + (isTab ? 0 : media.padding.bottom),
                      child: Reveal(
                        order: 6,
                        from: const Offset(0, 60),
                        child: floating!,
                      ),
                    ),
                ],
              ),
            ),
            if (bottom != null)
              DecoratedBox(
                decoration: BoxDecoration(
                  color: p.canvas,
                  border: Border(top: BorderSide(color: p.line)),
                ),
                child: Padding(
                  padding: EdgeInsets.fromLTRB(
                    side,
                    12,
                    side,
                    12 +
                        (media.viewInsets.bottom > 0 || isTab
                            ? 0
                            : media.padding.bottom),
                  ),
                  child: bottom,
                ),
              ),
          ],
        ),
      ),
    );
  }
}

class _TitleDelegate extends SliverPersistentHeaderDelegate {
  const _TitleDelegate({
    required this.title,
    required this.subtitle,
    required this.actions,
    required this.inset,
    required this.titleHeight,
    required this.side,
    required this.canPop,
    required this.pinned,
    required this.pinnedHeight,
  });

  final String title;
  final String? subtitle;
  final List<Widget> actions;
  final double inset;
  final double titleHeight;
  final double side;
  final bool canPop;
  final Widget? pinned;
  final double pinnedHeight;

  static const _bar = 56.0;

  @override
  double get minExtent => inset + _bar + pinnedHeight;

  @override
  double get maxExtent => minExtent + titleHeight;

  @override
  Widget build(BuildContext context, double shrinkOffset, bool overlaps) {
    final p = context.colors;
    final type = context.type;
    final s = (shrinkOffset / titleHeight).clamp(0.0, 1.0);
    final small = ((s - .6) / .4).clamp(0.0, 1.0);
    final large = (1 - s * 1.5).clamp(0.0, 1.0);
    return DecoratedBox(
      decoration: BoxDecoration(
        color: p.canvas,
        border: Border(
          bottom: BorderSide(
            color: p.line.withValues(alpha: p.line.a * (s == 1 ? 1 : 0)),
          ),
        ),
      ),
      child: Stack(
        clipBehavior: Clip.hardEdge,
        children: [
          Positioned(
            left: side,
            right: side,
            bottom: pinnedHeight + 14,
            height: titleHeight - 14,
            child: ExcludeSemantics(
              excluding: large == 0,
              child: Opacity(
                opacity: large,
                child: OverflowBox(
                  alignment: AlignmentDirectional.topStart,
                  maxHeight: double.infinity,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Semantics(
                        header: true,
                        child: Text(title, style: type.display, maxLines: 3),
                      ),
                      if (subtitle != null) ...[
                        const SizedBox(height: 5),
                        Text(subtitle!, style: type.small, maxLines: 2),
                      ],
                    ],
                  ),
                ),
              ),
            ),
          ),
          Positioned(
            left: 0,
            right: 0,
            top: 0,
            height: inset + _bar,
            child: ColoredBox(
              color: p.canvas,
              child: Padding(
                padding: EdgeInsetsDirectional.fromSTEB(
                  canPop ? math.max(6, side - 14) : side,
                  inset,
                  math.max(8, side - 12),
                  0,
                ),
                child: Row(
                  children: [
                    if (canPop)
                      RoundButton(
                        icon: Symbols.arrow_back_rounded,
                        label: 'Back',
                        onTap: () => Navigator.maybePop(context),
                      ),
                    if (canPop) const SizedBox(width: 6),
                    Expanded(
                      child: ExcludeSemantics(
                        excluding: small == 0,
                        child: Opacity(
                          opacity: small,
                          child: Transform.translate(
                            offset: Offset(0, 8 * (1 - small)),
                            child: Text(
                              title,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: type.heading.copyWith(fontSize: 19),
                            ),
                          ),
                        ),
                      ),
                    ),
                    ...actions,
                  ],
                ),
              ),
            ),
          ),
          if (pinned != null)
            Positioned(
              left: 0,
              right: 0,
              bottom: 0,
              height: pinnedHeight,
              child: Padding(
                padding: EdgeInsets.fromLTRB(side, 0, side, 10),
                child: Center(child: pinned),
              ),
            ),
        ],
      ),
    );
  }

  @override
  bool shouldRebuild(_TitleDelegate old) => true;
}

/// The round-cornered action that floats over a tab.
class FloatingAction extends StatelessWidget {
  const FloatingAction(
    this.label, {
    super.key,
    required this.icon,
    required this.onTap,
  });

  final String label;
  final IconData icon;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => DecoratedBox(
    decoration: BoxDecoration(
      borderRadius: BorderRadius.circular(18),
      boxShadow: [
        BoxShadow(
          color: Colors.black.withValues(alpha: .18),
          blurRadius: 18,
          offset: const Offset(0, 6),
        ),
      ],
    ),
    child: AppButton(label, icon: icon, onPressed: onTap),
  );
}
