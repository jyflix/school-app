import 'dart:math' as math;

import 'package:flutter/services.dart';
import 'package:material_symbols_icons/symbols.dart';
import 'package:material_ui/material_ui.dart';

import '../motion/folding.dart';
import '../motion/motion.dart';
import '../motion/reveal.dart';
import '../theme/theme.dart';
import 'buttons.dart';
import 'feedback.dart';
import 'fit_text.dart';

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
  });

  final String title;

  /// A line or two under the large title.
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

  /// How softly the page fades out above Android's buttons.
  static const _haze = 14.0;

  static const _titleLines = 3;
  static const _subtitleLines = 4;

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
    final inset = MediaQuery.paddingOf(context);
    final scaler = MediaQuery.textScalerOf(context);
    final side = margin(context);
    final canPop = ModalRoute.canPopOf(context) ?? false;

    // The title may wrap, so measure it to know how tall the header is. It
    // shrinks when large text would break a word in two or need a fourth line.
    final width = math.max(80.0, MediaQuery.widthOf(context) - side * 2);
    var titleStyle = type.display;
    final painter = TextPainter(
      text: TextSpan(text: title, style: asShown(context, titleStyle)),
      textDirection: Directionality.of(context),
      textScaler: scaler,
      maxLines: _titleLines,
    )..layout();
    final longestWord = painter.minIntrinsicWidth;
    if (longestWord > width) {
      titleStyle = titleStyle.copyWith(
        fontSize: titleStyle.fontSize! * (width - 1) / longestWord,
      );
      painter.text = TextSpan(text: title, style: asShown(context, titleStyle));
    }
    painter.layout(maxWidth: width);
    while (painter.didExceedMaxLines && titleStyle.fontSize! > 18) {
      titleStyle = titleStyle.copyWith(fontSize: titleStyle.fontSize! - 1.5);
      painter
        ..text = TextSpan(text: title, style: asShown(context, titleStyle))
        ..layout(maxWidth: width);
    }
    final small = TextPainter(
      text: TextSpan(text: subtitle ?? '', style: asShown(context, type.small)),
      textDirection: Directionality.of(context),
      textScaler: scaler,
      maxLines: _subtitleLines,
    )..layout(maxWidth: width);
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
                              titleStyle: titleStyle,
                              subtitle: subtitle,
                              actions: actions,
                              inset: inset.top,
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
                                  crossAxisAlignment:
                                      CrossAxisAlignment.stretch,
                                  children: [
                                    for (final (i, c) in children.indexed)
                                      Reveal(order: i, child: c),
                                  ],
                                ),
                              ),
                            ),
                          ...slivers,
                          SliverToBoxAdapter(
                            // In step with what slides up at the bottom, or the
                            // end of the page would jump first.
                            child: AnimatedContainer(
                              duration: context.motion(Motion.base),
                              curve: Motion.move,
                              height:
                                  (bottom != null ? 24 : inset.bottom + 32) +
                                  (floating != null ? 76 : 0),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                  // Android's three buttons stay in sight over whatever scrolls
                  // behind them. A thin bar to swipe on needs no help.
                  if (bottom == null && inset.bottom > 40)
                    Positioned(
                      left: 0,
                      right: 0,
                      bottom: 0,
                      height: inset.bottom + _haze,
                      child: IgnorePointer(
                        child: DecoratedBox(
                          decoration: BoxDecoration(
                            gradient: LinearGradient(
                              begin: Alignment.topCenter,
                              end: Alignment.bottomCenter,
                              colors: [
                                p.canvas.withValues(alpha: 0),
                                p.canvas.withValues(alpha: .9),
                              ],
                              stops: [0, _haze / (inset.bottom + _haze)],
                            ),
                          ),
                        ),
                      ),
                    ),
                  PositionedDirectional(
                    start: side,
                    end: side - FloatingAction.ring,
                    bottom: 16 - FloatingAction.ring + inset.bottom,
                    child: ToastFloor(child: _Afloat(floating)),
                  ),
                ],
              ),
            ),
            // Slides up when there is something to do, and away after.
            ToastFloor(
              child: FoldingColumn(
                children: [
                  if (bottom != null)
                    DecoratedBox(
                      key: const ValueKey('bottom'),
                      decoration: BoxDecoration(
                        color: p.canvas,
                        border: Border(top: BorderSide(color: p.line)),
                      ),
                      child: Padding(
                        padding: EdgeInsets.fromLTRB(
                          side,
                          12,
                          side,
                          12 + inset.bottom,
                        ),
                        child: bottom,
                      ),
                    ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// The button that floats over the page, which drops out of the way when the
/// page has none for the moment.
class _Afloat extends StatelessWidget {
  const _Afloat(this.button);

  final Widget? button;

  @override
  Widget build(BuildContext context) => Align(
    alignment: AlignmentDirectional.centerEnd,
    heightFactor: 1,
    child: AnimatedSwitcher(
      duration: context.motion(Motion.base),
      switchOutCurve: Motion.enter.flipped,
      layoutBuilder: (current, previous) => Stack(
        alignment: AlignmentDirectional.bottomEnd,
        clipBehavior: Clip.none,
        children: [
          for (final b in [...previous, ?current])
            IgnorePointer(key: b.key, ignoring: b != current, child: b),
        ],
      ),
      transitionBuilder: (child, t) => FadeTransition(
        opacity: t,
        child: SlideTransition(
          position: t.drive(
            Tween(begin: const Offset(0, .6), end: Offset.zero),
          ),
          child: child,
        ),
      ),
      child: button == null
          ? const SizedBox.shrink()
          : Reveal(order: 6, from: const Offset(0, 60), child: button!),
    ),
  );
}

class _TitleDelegate extends SliverPersistentHeaderDelegate {
  const _TitleDelegate({
    required this.title,
    required this.titleStyle,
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
  final TextStyle titleStyle;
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
                        headingLevel: 1,
                        child: Text(
                          title,
                          style: titleStyle,
                          maxLines: PageFrame._titleLines,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                      if (subtitle != null) ...[
                        const SizedBox(height: 5),
                        Text(
                          subtitle!,
                          style: type.small,
                          maxLines: PageFrame._subtitleLines,
                        ),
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
                            child: FitText(
                              title,
                              smallest: .6,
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

/// The round-cornered action that floats over a tab. A ring in the page's own
/// colour keeps it apart from what scrolls underneath.
class FloatingAction extends StatelessWidget {
  const FloatingAction(
    this.label, {
    super.key,
    required this.icon,
    required this.onTap,
  });

  static const ring = 5.0;

  final String label;
  final IconData icon;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => DecoratedBox(
    decoration: BoxDecoration(
      color: context.colors.canvas,
      borderRadius: BorderRadius.circular(Corners.tile + ring),
    ),
    child: Padding(
      padding: const EdgeInsets.all(ring),
      child: AppButton(label, icon: icon, onPressed: onTap),
    ),
  );
}
