import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:school_app/data/data.dart';

import '../support/school.dart';

void main() {
  late School s;
  setUp(() => s = demoSchool());

  /// What someone is told about who looks after 8B, newest first.
  List<String> news(String id) => [
    for (final a in s.inbox.forPerson(id))
      if (a.about?.startsWith('lead/') ?? false) a.title,
  ];

  void hand(String teacherId) => s.directory.setHomeroom('8B', teacherId);

  group('a class teacher changed by mistake', () {
    test('and changed back before anyone reads of it leaves no news', () {
      hand(Cast.zhang);
      expect(news(Cast.anita), hasLength(1));
      hand(Cast.okafor);
      expect([for (final p in s.directory.people) ...news(p.id)], isEmpty);
    });

    test('and changed back reaches those who had read of it, once', () {
      hand(Cast.zhang);
      for (final id in [Cast.anita, Cast.zhang, Cast.okafor]) {
        s.inbox.markAllRead(id);
      }
      hand(Cast.okafor);
      expect(news(Cast.anita), ['Mr Okafor looks after 8B again']);
      expect(news(Cast.zhang), ['Mr Okafor looks after 8B again']);
      expect(news(Cast.okafor), ['You are the class teacher of 8B again']);
      expect(news(Cast.maya), isEmpty);
    });

    test('is still a slip after the app was closed', () {
      hand(Cast.zhang);
      final saved = jsonDecode(jsonEncode(s.directory.toJson()));
      s.directory.restore(saved as Json);
      hand(Cast.okafor);
      expect(news(Cast.anita), isEmpty);
    });

    test('in place of one who left puts the principal back in charge', () {
      s.directory.setActive(Cast.okafor, active: false);
      hand(Cast.zhang);
      s.inbox.markAllRead(Cast.anita);
      hand(Cast.okafor);
      expect(s.directory.leadOf('8B').id, Cast.cho);
      expect(news(Cast.anita), ['Dr Cho looks after 8B again']);
      expect(news(Cast.okafor), isEmpty);
    });
  });

  group('a class teacher changed twice in a day', () {
    test('is news once, also to the one who had the class', () {
      hand(Cast.zhang);
      hand(Cast.moreno);
      for (final id in [Cast.anita, Cast.maya, Cast.okafor]) {
        final about = s.inbox.forPerson(id).where((a) => a.about == 'lead/8B');
        expect(about.single.title, '8B has a new class teacher');
        expect(about.single.body, contains('Ms Moreno'));
      }
      expect(news(Cast.moreno), ['You are the class teacher of 8B now']);
      expect(news(Cast.zhang), isEmpty);
    });

    test('is news to the one in between, if they knew', () {
      hand(Cast.zhang);
      s.inbox.markAllRead(Cast.zhang);
      hand(Cast.moreno);
      expect(news(Cast.zhang).first, '8B has a new class teacher');
      hand(Cast.okafor);
      expect(news(Cast.zhang), ['Mr Okafor looks after 8B again']);
      expect(news(Cast.moreno), isEmpty);
    });
  });

  test('a class teacher who comes back another day is news to everyone', () {
    final (school, pass) = tickingSchool();
    s = school;
    hand(Cast.zhang);
    s.inbox.markAllRead(Cast.maya);
    pass(const Duration(days: 9));
    hand(Cast.okafor);
    expect(news(Cast.anita), ['Mr Okafor looks after 8B again']);
    expect(news(Cast.maya).first, 'Mr Okafor looks after 8B again');
    expect(news(Cast.zhang), ['Mr Okafor looks after 8B again']);
    expect(news(Cast.okafor), ['You are the class teacher of 8B again']);
  });
}
