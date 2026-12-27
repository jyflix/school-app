import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../../core/core.dart';
import '../../data/data.dart';
import 'crowd_plan.dart';

/// All that the first screen says.
abstract final class WelcomeWords {
  static const name = 'Sundial';
  static const question = 'Who are you?';
  static const hint = 'Pick one. You can switch later.';
  static const shortHint = 'Pick one.';
  static const go = 'Continue';
  static const note = 'A made-up school. Changes stay on this device.';

  static String goAs(Role role) => switch (role) {
    Role.student => '$go as a student',
    Role.parent => '$go as a parent',
    Role.teacher => '$go as a teacher',
    Role.admin => '$go as the principal',
    Role.accountant => '$go as an accountant',
    Role.librarian => '$go as a librarian',
    Role.driver => '$go as a bus driver',
    Role.frontDesk => '$go at the front desk',
  };
}

/// How some words are set, and how high the longest of them get.
typedef Lines = ({TextStyle style, double height});

/// Where everything on the first screen goes, on this phone and at this text
/// size. The people are as large as they can be with all the words around them.
class WelcomeFit {
  const WelcomeFit._({
    required this.plan,
    required this.groundSide,
    required this.name,
    required this.nameStyle,
    required this.ask,
    required this.askStyle,
    required this.headBottom,
    required this.ground,
    required this.drop,
    required this.foot,
    required this.blurb,
    required this.go,
    required this.goWidth,
    required this.shortGo,
    required this.hint,
    required this.hintWords,
    required this.note,
    required this.showBlurb,
    required this.scrolls,
    required this.height,
  });

  factory WelcomeFit.of(BuildContext context, Size size, List<Role> roles) {
    final type = context.type;
    // Not the padding, which goes when a keyboard comes up over the page.
    final inset = MediaQuery.viewPaddingOf(context);
    final scale = MediaQuery.textScalerOf(context).scale(16) / 16;
    final low = size.height < 500;

    // A tablet is read from further away. Words are half as large again there,
    // unless the text size of the device is larger than that already.
    final tablet = size.shortestSide >= 600 ? 1.5 : 1.0;
    final grand = math.max(1.0, tablet / scale);
    TextStyle white(TextStyle style) =>
        style.copyWith(color: Colors.white, fontSize: style.fontSize! * grand);

    final margin = math.max(inset.left, inset.right) + 24;
    final inner = math.min(size.width - margin * 2, _column);

    // The question is on one line, as large as that allows. In a low window it
    // leaves the room to the people.
    final hero = type.hero.copyWith(height: 1.1);
    TextStyle sized(double size) =>
        hero.copyWith(fontSize: size, letterSpacing: -size * .02);
    double wide(String words, TextStyle style) =>
        lineWidth(context, words, style, scaler: TextScaler.noScaling);
    final askSize = math.min(
      low
          ? 40.0 * math.min(math.max(1.0, scale), 1.2)
          : 56.0 * math.max(tablet, scale),
      100 * inner / wide(WelcomeWords.question, sized(100)),
    );
    final askStyle = sized(askSize);
    final askWidth = wide(WelcomeWords.question, askStyle);
    final nameSize = 27 * tablet;
    final nameStyle = sized(nameSize);
    final nameWidth = wide(WelcomeWords.name, nameStyle);
    // On a phone the question fills its line, and the name starts where it does.
    // On anything wider both are in the middle, over the people and the button.
    final centred = size.width >= 600;
    final askLeft = centred ? (size.width - askWidth) / 2 : margin;
    var nameLeft = centred ? (size.width - nameWidth) / 2 : margin;
    var nameTop = inset.top + (low ? 8 : 16);
    var askTop = nameTop + nameSize + (low ? 3 : 12);
    if (low && askLeft - margin > nameWidth + 16) {
      // There is no height to spare, but there is a corner for the name.
      askTop = nameTop;
      nameLeft = margin;
      nameTop += (askSize - nameSize) * _baseline;
    }
    final headBottom = askTop + askSize * 1.1 + (low ? 0 : 6);

    // The ground: what the role is for, the way on, and the small print.
    final blurb = _lines(
      context,
      [for (final role in roles) role.blurb],
      white(type.body).copyWith(height: 1.35),
      inner,
    );
    final goWidth = math.min(inner, _button * tablet);
    final goStyle = white(
      type.label.copyWith(fontSize: 17.5, fontWeight: FontWeight.w700),
    );
    var go = _lines(
      context,
      [for (final role in roles) WelcomeWords.goAs(role)],
      goStyle,
      goWidth - 32,
    );
    // Who that is, is over it in white. So rather one large word on one line.
    final shortGo = go.height > goStyle.fontSize! * scale * 1.7;
    if (shortGo) {
      go = _lines(context, [WelcomeWords.go], goStyle, goWidth - 32);
    }
    final button = math.max(56 * tablet, go.height + 28 * tablet);
    final note = _lines(
      context,
      [WelcomeWords.note],
      white(type.caption).copyWith(fontWeight: FontWeight.w400),
      inner,
    );
    final foot = math.max(12.0, inset.bottom + (low ? 4 : 10));
    final bare = edge + button + 12 + foot;
    final lean = edge + button + gap + note.height + foot;
    final full = lean + blurb.height + gap;

    WelcomeFit place(
      CrowdFit crowd, {
      required double on,
      double spare = 0,
      bool showBlurb = false,
    }) {
      final plan = CrowdPlan(
        crowd,
        width: size.width,
        // More sky first, and then a little more hill everywhere.
        top: headBottom + spare * .5,
        air: crowd.rows == 1 || crowd.beside
            ? 0.0
            : spare * .2 / (crowd.rows - 1),
      );
      final ground = on + spare * (crowd.rows == 1 ? .5 : .3);
      // The small print has no place on the bare ground. It comes under the last
      // of the people.
      final scrolls = on == bare;

      // Until somebody is picked the hint has the place of what comes then.
      final hintStyle = white(type.body.copyWith(fontSize: 17));
      final long = _lines(context, [WelcomeWords.hint], hintStyle, inner);
      final fits = long.height <= button + (showBlurb ? blurb.height + gap : 0);
      return WelcomeFit._(
        plan: plan,
        groundSide: (size.width - inner) / 2,
        name: Offset(nameLeft, nameTop),
        nameStyle: nameStyle,
        ask: Offset(askLeft, askTop),
        askStyle: askStyle,
        headBottom: headBottom,
        ground: ground,
        drop: scrolls
            ? 0
            : math.min(
                44,
                ground -
                    edge -
                    (fits ? long.height : go.height) -
                    gap * 2 -
                    note.height -
                    foot,
              ),
        foot: foot,
        blurb: blurb,
        go: (style: go.style, height: button),
        goWidth: goWidth,
        shortGo: shortGo,
        hint: fits
            ? long.style
            : _lines(context, [WelcomeWords.shortHint], hintStyle, inner).style,
        hintWords: fits ? WelcomeWords.hint : WelcomeWords.shortHint,
        note: note,
        showBlurb: showBlurb,
        scrolls: scrolls,
        height: scrolls ? plan.height + 10 + note.height + 26 : size.height,
      );
    }

    final names = [for (final role in roles) role.label];
    final nameOnHill = white(type.row.copyWith(fontSize: 15.5));
    final options = CrowdFit.options(
      context,
      names: names,
      style: nameOnHill,
      width: math.min(size.width - 2 * (margin - 17), _crowd),
      smallest: .8,
    );
    // Names shrink a little before people do.
    const nameShare = .84;
    // What goes first when there is little room: what the role is for, then the
    // size of the names, then the small print, which has to be scrolled to.
    for (final (on, showBlurb, least, share) in [
      (full, true, .84, nameShare),
      (lean, false, .7, nameShare),
      (lean, false, .7, .8),
    ]) {
      final room = size.height - headBottom - on;
      final crowds = [
        for (final crowd in options)
          if (crowd.nameShare >= share) crowd.within(room),
      ];
      final largest = crowds.fold(0.0, (most, c) => math.max(most, c.unit));
      if (largest < least) continue;
      // And rather full rows than people who are a little larger.
      final crowd = crowds.firstWhere(
        (c) => c.unit >= math.max(least, largest * .8),
      );
      return place(
        crowd,
        on: on,
        spare: room - crowd.height,
        showBlurb: showBlurb,
      );
    }
    // Words are so large, or the window so low, that names go beside people.
    CrowdFit? crowd;
    for (final on in [lean, bare]) {
      final room = size.height - headBottom - on;
      crowd = CrowdFit.stripes(
        context,
        names: names,
        style: nameOnHill,
        width: inner,
        room: room,
      );
      final spare = room - crowd.height;
      if (spare > -1 && (on == bare || crowd.unit >= .6)) {
        return place(crowd, on: on, spare: math.max(0, spare));
      }
    }
    return place(crowd!, on: bare);
  }

  /// Sets [all] in [style], on one line as long as they need not shrink much for
  /// it. If they do, they keep their size and go on to a second line.
  static Lines _lines(
    BuildContext context,
    List<String> all,
    TextStyle style,
    double width,
  ) {
    const smallest = .82;
    final longest = all
        .map((words) => lineWidth(context, words, style))
        .reduce(math.max);
    final share = math.min(1.0, width / longest);
    final own = share < smallest
        ? style
        : style.copyWith(fontSize: style.fontSize! * share);
    final painter = TextPainter(
      textScaler: MediaQuery.textScalerOf(context),
      textAlign: TextAlign.center,
      textDirection: Directionality.of(context),
    );
    var height = 0.0;
    for (final words in all) {
      painter
        ..text = TextSpan(text: words, style: asShown(context, own))
        ..layout(maxWidth: width);
      height = math.max(height, painter.height);
    }
    painter.dispose();
    return (style: own, height: height);
  }

  /// On a wide screen words are no wider than a column, the button on a phone
  /// no wider than two thumbs, and people keep together.
  static const _column = 720.0;
  static const _button = 420.0;
  static const _crowd = 1120.0;

  /// How far down a line of the name's typeface its letters stand, as a share of
  /// their size.
  static const _baseline = .86;

  /// From the top of the ground to the first words on it.
  static const edge = 20.0;
  static const gap = 14.0;

  final CrowdPlan plan;

  /// Of the words on the ground, on either side.
  final double groundSide;

  /// Where the app's own name goes to make room for the question, and where the
  /// question is.
  final Offset name;
  final TextStyle nameStyle;
  final Offset ask;
  final TextStyle askStyle;
  final double headBottom;

  /// How high the ground is, with [foot] free of words at the bottom. Until
  /// somebody is picked it lies lower, by [drop].
  final double ground;
  final double drop;
  final double foot;
  final Lines blurb;

  /// The button, with a little room round its words, and whether these leave out
  /// where it leads.
  final Lines go;
  final double goWidth;
  final bool shortGo;

  final TextStyle hint;
  final String hintWords;
  final Lines note;
  final bool showBlurb;
  final bool scrolls;

  /// Of the question and all the people. They go on under the ground, unless
  /// they [scrolls] over it.
  final double height;
}
