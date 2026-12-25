import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:school_app/app/feature.dart';
import 'package:school_app/data/data.dart';

import '../support/harness.dart';
import '../support/page_steps.dart';

void main() {
  setUpAll(loadAppFonts);

  List<String> news(School s, String id) => [
    for (final a in s.inbox.forPerson(id)) a.title,
  ];

  testWidgets('a class teacher chosen by mistake is changed back at once', (
    tester,
  ) async {
    final s = demoSchool();
    final before = news(s, Cast.anita);
    await openPage(
      tester,
      s,
      Feature.school,
      as: Cast.cho,
      arg: 'classes',
      size: Screens.phone,
    );
    await press(tester, find.text('8B').first);
    await press(tester, find.text('Mr Zhang').last);
    expect(s.directory.leadOf('8B').id, Cast.zhang);
    expect(news(s, Cast.anita).first, '8B has a new class teacher');
    await shot(tester, 'class-teacher-toast');
    await press(tester, find.text('Undo'));
    expect(s.directory.leadOf('8B').id, Cast.okafor);
    expect(news(s, Cast.anita), before);
    expect(tester.takeException(), isNull);
  });

  testWidgets('a student added in People is expected by class and family', (
    tester,
  ) async {
    final s = demoSchool();
    final anita = s.directory.guardian(Cast.anita);
    await openPage(tester, s, Feature.people, as: Cast.cho);
    await press(tester, find.text('Add someone'));
    final fields = find.byType(TextField);
    await tester.enterText(fields.at(0), 'Nina Fernandes');
    await tester.enterText(fields.at(1), anita.name);
    await tester.enterText(fields.at(2), anita.phone);
    await settle(tester);
    await press(tester, find.text('Choose'));
    await press(tester, find.text('Grade 8B').last);
    await press(tester, button('Add student'), 2000);
    expect(news(s, Cast.okafor).first, 'Nina Fernandes is joining 8B');
    expect(news(s, Cast.anita).first, 'Nina is in 8B now');
    expect(tester.takeException(), isNull);
  });
}
