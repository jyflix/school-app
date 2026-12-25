import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import 'package:school_app/app/app.dart';
import 'package:school_app/app/nav.dart';
import 'package:school_app/app/on_time.dart';
import 'package:school_app/app/pages.dart';
import 'package:school_app/core/core.dart';
import 'package:school_app/data/data.dart';

export 'school.dart';
export 'shots.dart';

/// Phones and tablets the app is checked on, in logical pixels.
abstract final class Screens {
  static const phone = Size(390, 844);
  static const small = Size(320, 568);
  static const large = Size(430, 932);
  static const tablet = Size(834, 1194);
}

/// Sizes the test screen, with a notch at the top and a home bar below.
void useScreen(
  WidgetTester tester,
  Size size, {
  double top = 47,
  double bottom = 34,
}) {
  tester.view
    ..devicePixelRatio = 1
    ..physicalSize = size
    ..padding = FakeViewPadding(top: top, bottom: bottom)
    ..viewPadding = FakeViewPadding(top: top, bottom: bottom);
  addTearDown(tester.view.reset);
}

/// Shows one page as [role]'s demo account, without the rest of the app.
Future<void> pumpPage(
  WidgetTester tester,
  School school,
  Widget page, {
  Role role = Role.student,
  Brightness brightness = Brightness.light,
  double textScale = 1,
  bool calm = false,
}) async {
  if (calm) {
    // What Android's "Remove animations" does to every controller.
    tester.platformDispatcher.accessibilityFeaturesTestValue =
        const FakeAccessibilityFeatures(disableAnimations: true);
    addTearDown(tester.platformDispatcher.clearAccessibilityFeaturesTestValue);
  }
  if (!school.session.isSignedIn) {
    school.session.signInAs(Cast.demoFor[role]!);
  }
  school.session.learnSun();
  await tester.pumpWidget(
    MultiProvider(
      providers: [
        ...school.providers,
        Provider.value(value: appPages),
        Provider.value(value: AppControls(resetDemo: () async {})),
        ChangeNotifierProvider(create: (_) => CurrentTab()),
      ],
      child: NewDay(
        child: MaterialApp(
          debugShowCheckedModeBanner: false,
          theme: buildTheme(school.session.role, brightness),
          builder: (context, child) => MediaQuery(
            data: MediaQuery.of(context).copyWith(
              textScaler: TextScaler.linear(textScale),
              disableAnimations: calm,
            ),
            child: DefaultTextStyle(
              style: context.type.body,
              child: TapGuard(child: ToastHost(child: child!)),
            ),
          ),
          home: page,
        ),
      ),
    ),
  );
}

/// Lets entrance animations finish. Pages have endless loops, so
/// `pumpAndSettle` would never return.
Future<void> settle(WidgetTester tester, [int ms = 2200]) async {
  await tester.pump();
  for (var i = 0; i < ms; i += 100) {
    await tester.pump(const Duration(milliseconds: 100));
  }
}

/// Finds a [RoundButton] by its label. (`find.byTooltip` looks for the tooltip
/// that used to live in the Flutter SDK, not the one in `material_ui`.)
Finder roundButton(String label) => find.byWidgetPredicate(
  (w) => w is RoundButton && w.label == label,
  description: 'round button "$label"',
);

/// Picks a day in the calendar sheet that is open.
Future<void> chooseDay(WidgetTester tester, DateTime day) async {
  final grid = find.byType(MonthGrid).last;
  for (var tries = 0; tries < 24; tries++) {
    final month = tester.widget<MonthGrid>(grid).month;
    final by = (day.year - month.year) * 12 + day.month - month.month;
    if (by == 0) break;
    final arrow = roundButton(by > 0 ? 'Next month' : 'Previous month');
    await tester.tap(arrow.last);
    await settle(tester, 700);
  }
  await tester.tap(
    find.descendant(of: grid, matching: find.text('${day.day}')),
  );
  await settle(tester, 900);
}

/// Picks a time in the sheet that is open, by tapping the sky where the sun
/// stands at that [minute] of the day.
Future<void> chooseTime(WidgetTester tester, int minute) async {
  final sky = tester.getRect(find.byType(TimeSky));
  await tester.tapAt(
    sky.topLeft + Offset(TimeSky.xOf(minute, sky.width), sky.height * .4),
  );
  await settle(tester, 500);
  await tester.tap(find.textContaining(RegExp(r'^Choose \d')).last);
  await settle(tester, 900);
}
