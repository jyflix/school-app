import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import 'package:school_app/app/app.dart';
import 'package:school_app/app/nav.dart';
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
            child: ToastHost(child: child!),
          ),
        ),
        home: page,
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
