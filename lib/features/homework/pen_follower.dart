import 'dart:math' as math;

import 'package:flutter/rendering.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/core.dart';

/// Moves a page along with the pen that is writing on it. It lets go as soon
/// as someone scrolls for themselves.
class PenFollower {
  PenFollower(this._scrollable) : _left = _scrollable.position.pixels;

  final ScrollableState _scrollable;

  /// Where the page was when this last had a hand in it.
  double _left;
  bool _holds = true;

  /// What it was last asked to show.
  Rect? _last;

  /// Brings the first of [areas] that fits into view, and moves the page no
  /// further than that takes. They are parts of [sheet].
  void show(RenderObject sheet, List<Rect> areas) {
    final page = _scrollable.position;
    final still = !page.isScrollingNotifier.value;
    if (page.userScrollDirection != ScrollDirection.idle ||
        still && (page.pixels - _left).abs() > 1) {
      _holds = false;
    }
    final view = RenderAbstractViewport.maybeOf(sheet);
    if (!_holds || view == null || areas.last == _last) return;
    _last = areas.last;
    for (final area in areas) {
      // The page may rest anywhere between these two and show all of it.
      final least = view.getOffsetToReveal(sheet, 1, rect: area).offset;
      final most = view.getOffsetToReveal(sheet, 0, rect: area).offset;
      if (least > most && area != areas.last) continue;
      final to = math.min(math.max(page.pixels, least), most);
      _left = to.clamp(page.minScrollExtent, page.maxScrollExtent);
      if ((_left - page.pixels).abs() > 1) {
        page.animateTo(_left, duration: Motion.slow, curve: Motion.move);
      }
      return;
    }
  }
}
