import 'package:flutter_test/flutter_test.dart';
import 'package:school_app/data/data.dart';

import '../support/school.dart';

void main() {
  late School s;
  setUp(() => s = demoSchool());

  /// Enrols Nina in 8B, as the page People does.
  Student inPeople({
    String parent = 'Ada Holloway',
    String phone = '+1 202 555 0177',
    String by = Cast.cho,
  }) => s.directory.enrol(
    name: 'Nina Holloway',
    classId: '8B',
    guardianName: parent,
    guardianPhone: phone,
    by: by,
  );

  /// The same from the list of applicants.
  Student inAdmissions({
    String parent = 'Ada Holloway',
    String phone = '+1 202 555 0177',
    String by = Cast.cho,
  }) {
    s.admissions.add(
      name: 'Nina Holloway',
      grade: 8,
      guardianName: parent,
      phone: phone,
    );
    final id = s.admissions.applicants.first.id;
    return s.admissions.enrol(id, '8B', by: by)!;
  }

  for (final (way, enrol) in [
    ('People', inPeople),
    ('Admissions', inAdmissions),
  ]) {
    group('someone enrolled in $way', () {
      /// What everyone has heard about them since.
      List<(String, String)> news(Student nina) => [
        for (final p in s.directory.people)
          for (final a in s.inbox.forPerson(p.id))
            if (a.kind == AlertKind.notice && a.at == s.clock.now)
              (p.id == nina.id ? 'Nina' : p.id, a.title),
      ];

      test('is news to them, their family and the class teacher, once', () {
        final nina = enrol();
        final parent = s.directory.guardiansOf(nina.id).single;
        expect(
          news(nina),
          unorderedEquals([
            ('Nina', 'Welcome to Larkfield School'),
            (parent.id, 'Welcome to Larkfield School'),
            (Cast.okafor, 'Nina Holloway is joining 8B'),
          ]),
        );
        expect(s.inbox.forPerson(parent.id).first.link, 'child:${nina.id}');
      });

      test('with a sister here is not welcomed as a new family', () {
        final anita = s.directory.guardian(Cast.anita);
        final nina = enrol(parent: anita.name, phone: anita.phone);
        expect(nina.guardianIds, [Cast.anita]);
        expect(news(nina), contains((Cast.anita, 'Nina is in 8B now')));
      });

      test('in a class with no teacher is news to who stands in', () {
        s.directory.setActive(Cast.okafor, active: false);
        final nina = enrol(by: Cast.mbeki);
        expect(news(nina), contains((Cast.cho, 'Nina Holloway is joining 8B')));
      });

      test('is no news to whoever enrolled them', () {
        s.directory.setActive(Cast.okafor, active: false);
        final nina = enrol();
        expect([for (final (who, _) in news(nina)) who], hasLength(2));
      });
    });
  }

  test('who moves on to another class is no news to the first one', () {
    final nina = inPeople();
    s.directory.moveToClass(nina.id, '8A');
    expect([
      for (final a in s.inbox.forPerson(Cast.okafor)) a.title,
    ], isNot(contains('Nina Holloway is joining 8B')));
  });
}
