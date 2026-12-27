import 'package:cupertino_ui/cupertino_ui.dart'
    show CupertinoPageTransitionsBuilder;
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../../data/models/people.dart';
import '../motion/page_turn.dart';
import 'palette.dart';
import 'type.dart';

export 'looks.dart';
export 'palette.dart';
export 'type.dart';

/// Corner sizes. Bigger things get rounder corners.
abstract final class Corners {
  static const control = 14.0;
  static const tile = 16.0;
  static const panel = 22.0;
  static const sheet = 28.0;
}

/// The page's side margin and the widest a column of content gets.
abstract final class Layout {
  static const margin = 20.0;
  static const maxWidth = 640.0;
}

extension AppThemeContext on BuildContext {
  Palette get colors => Theme.of(this).extension<Palette>()!;
  AppType get type => Theme.of(this).extension<AppType>()!;
}

const _fadeForwards = FadeForwardsPageTransitionsBuilder(
  allowSnapshotting: false,
);

ThemeData buildTheme(Role role, Brightness brightness) =>
    themeFrom(Palette.of(role, brightness));

ThemeData themeFrom(Palette p) {
  final type = AppType.of(p);
  final scheme =
      ColorScheme.fromSeed(
        seedColor: p.accent,
        brightness: p.brightness,
      ).copyWith(
        primary: p.accent,
        onPrimary: p.onAccent,
        primaryContainer: p.wash,
        onPrimaryContainer: p.ink,
        secondary: p.accent,
        onSecondary: p.onAccent,
        surface: p.canvas,
        onSurface: p.ink,
        onSurfaceVariant: p.inkSoft,
        surfaceContainerLowest: p.canvas,
        surfaceContainerLow: p.raised,
        surfaceContainer: p.raised,
        surfaceContainerHigh: p.raised,
        surfaceContainerHighest: p.surface,
        surfaceTint: Colors.transparent,
        outline: p.inkFaint,
        outlineVariant: p.line,
        error: p.badText,
        onError: p.canvas,
      );
  OutlineInputBorder border(Color color, [double width = 1]) =>
      OutlineInputBorder(
        borderRadius: BorderRadius.circular(Corners.control),
        borderSide: BorderSide(color: color, width: width),
      );
  return ThemeData(
    brightness: p.brightness,
    colorScheme: scheme,
    scaffoldBackgroundColor: p.canvas,
    canvasColor: p.canvas,
    fontFamily: AppType.bodyFont,
    textTheme: type.material,
    extensions: [p, type],
    splashFactory: NoSplash.splashFactory,
    highlightColor: Colors.transparent,
    hoverColor: p.ink.withValues(alpha: .04),
    focusColor: p.accent.withValues(alpha: .12),
    // Android's own thumb takes its colour from the highlight, which is off.
    scrollbarTheme: ScrollbarThemeData(
      thumbColor: WidgetStatePropertyAll(p.ink.withValues(alpha: .28)),
      thickness: const WidgetStatePropertyAll(3),
      radius: const Radius.circular(3),
      crossAxisMargin: 2,
      mainAxisMargin: 4,
    ),
    dividerTheme: DividerThemeData(color: p.line, thickness: 1, space: 1),
    iconTheme: IconThemeData(
      color: p.ink,
      size: 24,
      weight: 500,
      opticalSize: 24,
    ),
    textSelectionTheme: TextSelectionThemeData(
      cursorColor: p.accent,
      selectionColor: p.accent.withValues(alpha: .24),
      selectionHandleColor: p.accent,
    ),
    inputDecorationTheme: InputDecorationThemeData(
      filled: true,
      fillColor: p.surface,
      hintStyle: type.body.copyWith(color: p.inkFaint),
      errorStyle: type.small.copyWith(color: p.badText),
      // What is wrong is said in full, however large the words are.
      errorMaxLines: 8,
      contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 15),
      border: border(p.line),
      enabledBorder: border(p.line),
      disabledBorder: border(Colors.transparent),
      focusedBorder: border(p.accent, 2),
      errorBorder: border(p.badText),
      focusedErrorBorder: border(p.badText, 2),
    ),
    bottomSheetTheme: BottomSheetThemeData(
      backgroundColor: p.raised,
      modalBarrierColor: Colors.black.withValues(alpha: p.isDark ? .6 : .42),
      elevation: 0,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(
          top: Radius.circular(Corners.sheet),
        ),
      ),
      clipBehavior: Clip.antiAlias,
    ),
    dialogTheme: DialogThemeData(
      backgroundColor: p.raised,
      elevation: 0,
      titleTextStyle: type.title,
      contentTextStyle: type.body,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(Corners.sheet),
      ),
    ),
    datePickerTheme: DatePickerThemeData(
      backgroundColor: p.raised,
      headerHeadlineStyle: type.display,
      headerHelpStyle: type.caption,
      dayStyle: type.label,
      weekdayStyle: type.caption,
      todayBorder: BorderSide(color: p.accent, width: 1.5),
    ),
    switchTheme: SwitchThemeData(
      trackOutlineColor: const WidgetStatePropertyAll(Colors.transparent),
      trackColor: WidgetStateProperty.resolveWith(
        (s) => s.contains(WidgetState.selected)
            ? p.accent
            : p.ink.withValues(alpha: p.isDark ? .28 : .2),
      ),
      thumbColor: WidgetStateProperty.resolveWith(
        (s) => s.contains(WidgetState.selected) ? p.onAccent : p.canvas,
      ),
      thumbIcon: const WidgetStatePropertyAll(Icon(null)),
    ),
    sliderTheme: SliderThemeData(
      trackHeight: 6,
      activeTrackColor: p.accent,
      inactiveTrackColor: p.wash,
      thumbColor: p.accent,
      overlayColor: p.accent.withValues(alpha: .12),
      valueIndicatorColor: p.ink,
      valueIndicatorTextStyle: type.label.copyWith(color: p.canvas),
    ),
    progressIndicatorTheme: ProgressIndicatorThemeData(
      color: p.accent,
      linearTrackColor: p.wash,
    ),
    tooltipTheme: TooltipThemeData(
      decoration: BoxDecoration(
        color: p.ink,
        borderRadius: BorderRadius.circular(10),
      ),
      textStyle: type.caption.copyWith(color: p.canvas),
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
    ),
    popupMenuTheme: PopupMenuThemeData(
      color: p.raised,
      elevation: 6,
      textStyle: type.label,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(Corners.tile),
        side: BorderSide(color: p.line),
      ),
    ),
    pageTransitionsTheme: const PageTransitionsTheme(
      builders: {
        TargetPlatform.android: PageTurn(
          PredictiveBackPageTransitionsBuilder(allowSnapshotting: false),
        ),
        TargetPlatform.iOS: PageTurn(CupertinoPageTransitionsBuilder()),
        TargetPlatform.macOS: PageTurn(CupertinoPageTransitionsBuilder()),
        TargetPlatform.windows: PageTurn(_fadeForwards),
        TargetPlatform.linux: PageTurn(_fadeForwards),
        TargetPlatform.fuchsia: PageTurn(_fadeForwards),
      },
    ),
  );
}

/// Status bar and navigation bar icons that stay readable over [background].
SystemUiOverlayStyle overlayFor(Brightness background) {
  final icons = background == Brightness.dark
      ? Brightness.light
      : Brightness.dark;
  return SystemUiOverlayStyle(
    statusBarColor: Colors.transparent,
    statusBarBrightness: background,
    statusBarIconBrightness: icons,
    systemNavigationBarColor: Colors.transparent,
    systemNavigationBarIconBrightness: icons,
    systemNavigationBarContrastEnforced: false,
  );
}
