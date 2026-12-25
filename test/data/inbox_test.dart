import 'package:flutter_test/flutter_test.dart';
import 'package:school_app/data/data.dart';

import '../support/school.dart';

void main() {
  void tell(School s, Iterable<String> to, String title, {String? about}) => s
      .inbox
      .notify(to, kind: AlertKind.notice, title: title, body: '', about: about);

  List<String> titles(School s, String id) => [
    for (final a in s.inbox.forPerson(id)) a.title,
  ];

  test('notices to everyone do not push out what one person was told', () {
    final s = demoSchool();
    final everyone = s.directory.people.map((p) => p.id);
    tell(s, [Cast.okafor], 'For one person');
    s.transport.sos('north', Cast.demoFor[Role.driver]!, 'Broken down');
    for (var i = 0; i < 8; i++) {
      tell(s, everyone, 'Notice $i');
    }
    expect(titles(s, Cast.okafor), contains('For one person'));
    expect(
      s.inbox
          .forPerson(Cast.demoFor[Role.frontDesk]!)
          .where((a) => a.kind == AlertKind.urgent),
      isNotEmpty,
    );
  });

  test('each person keeps the newest, and any call for help not yet read', () {
    final s = demoSchool();
    s.inbox.notify([Cast.cho], kind: AlertKind.urgent, title: 'Help', body: '');
    for (var i = 0; i < 90; i++) {
      tell(s, [Cast.cho], 'Notice $i');
    }
    final kept = titles(s, Cast.cho);
    expect(kept.length, 41);
    expect(kept, containsAll(['Help', 'Notice 89', 'Notice 50']));
    expect(kept, isNot(contains('Notice 49')));
  });

  test('news about something that was taken back is taken back too', () {
    final s = demoSchool();
    tell(s, [Cast.maya, Cast.anita], '+5', about: 'award-1');
    tell(s, [Cast.maya], '+3', about: 'award-2');
    s.inbox.withdraw('award-1');
    expect(titles(s, Cast.maya), isNot(contains('+5')));
    expect(titles(s, Cast.anita), isNot(contains('+5')));
    expect(titles(s, Cast.maya), contains('+3'));
  });

  test('undoing a removal twice brings it back once', () {
    final s = demoSchool();
    final before = s.inbox.forPerson(Cast.okafor);
    s.inbox.dismiss(before.first.id);
    s.inbox
      ..undoDismiss(before.first)
      ..undoDismiss(before.first);
    expect(s.inbox.forPerson(Cast.okafor), hasLength(before.length));
  });

  test('someone who cleared the news still hears that it no longer holds', () {
    final s = demoSchool();
    tell(s, [Cast.maya, Cast.leo, Cast.anita], '+5', about: 'award-1');
    s.inbox
      ..markAllRead(Cast.maya)
      ..clearRead(Cast.maya)
      ..dismiss(s.inbox.forPerson(Cast.leo).first.id);
    expect(titles(s, Cast.maya), isEmpty);
    expect(titles(s, Cast.leo), isNot(contains('+5')));
    expect(s.inbox.withdraw('award-1'), {Cast.maya, Cast.leo});
  });

  test('news that was taken back does not return with an undo', () {
    final s = demoSchool();
    tell(s, [Cast.maya], '+5', about: 'award-1');
    final gone = s.inbox.forPerson(Cast.maya).first;
    s.inbox
      ..dismiss(gone.id)
      ..withdraw('award-1')
      ..undoDismiss(gone);
    expect(titles(s, Cast.maya), isNot(contains('+5')));
  });
}
