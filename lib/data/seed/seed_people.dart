import 'dart:math';

import '../models/models.dart';

/// Ids of the people the demo accounts sign in as, and others the stories in
/// the demo data keep coming back to.
abstract final class Cast {
  static const maya = 'stu-maya';
  static const leo = 'stu-leo';
  static const anita = 'par-anita';
  static const okafor = 'tch-okafor';
  static const cho = 'adm-cho';
  static const bell = 'acc-bell';
  static const duarte = 'lib-duarte';
  static const nowak = 'drv-nowak';
  static const mbeki = 'desk-mbeki';

  static const alvarez = 'tch-alvarez';
  static const petrov = 'tch-petrov';
  static const haddad = 'tch-haddad';
  static const whitlock = 'tch-whitlock';
  static const diallo = 'tch-diallo';
  static const solberg = 'tch-solberg';
  static const costa = 'tch-costa';
  static const moreno = 'tch-moreno';
  static const zhang = 'tch-zhang';
  static const lindholm = 'tch-lindholm';
  static const reyes = 'tch-reyes';
  static const brown = 'tch-brown';
  static const siddiqui = 'drv-siddiqui';
  static const clarke = 'drv-clarke';

  /// One ready-made account per role.
  static const demoFor = <Role, String>{
    Role.student: maya,
    Role.parent: anita,
    Role.teacher: okafor,
    Role.admin: cho,
    Role.accountant: bell,
    Role.librarian: duarte,
    Role.driver: nowak,
    Role.frontDesk: mbeki,
  };
}

const demoSchoolInfo = SchoolInfo(
  name: 'Larkfield School',
  motto: 'Every day has a bright hour',
  address: '14 Larkfield Avenue',
  phone: '+1 202 555 0100',
  email: 'office@larkfield.example',
  currency: r'$',
  term: 'Term 2',
);

const _domain = 'larkfield.example';

String _mail(String name) =>
    '${name.toLowerCase().replaceAll(RegExp('[^a-z]+'), '.')}@$_domain';

/// 555-01xx numbers are reserved for fiction.
String _phone(Random r) =>
    '+1 ${201 + r.nextInt(700)} 555 01${r.nextInt(100).toString().padLeft(2, '0')}';

const demoClasses = <SchoolClass>[
  SchoolClass(
    id: '5A',
    grade: 5,
    section: 'A',
    room: 'Room 101',
    homeroomTeacherId: Cast.diallo,
  ),
  SchoolClass(
    id: '5B',
    grade: 5,
    section: 'B',
    room: 'Room 102',
    homeroomTeacherId: Cast.alvarez,
  ),
  SchoolClass(
    id: '6A',
    grade: 6,
    section: 'A',
    room: 'Room 103',
    homeroomTeacherId: Cast.haddad,
  ),
  SchoolClass(
    id: '6B',
    grade: 6,
    section: 'B',
    room: 'Room 104',
    homeroomTeacherId: Cast.costa,
  ),
  SchoolClass(
    id: '7A',
    grade: 7,
    section: 'A',
    room: 'Room 201',
    homeroomTeacherId: Cast.petrov,
  ),
  SchoolClass(
    id: '7B',
    grade: 7,
    section: 'B',
    room: 'Room 202',
    homeroomTeacherId: Cast.solberg,
  ),
  SchoolClass(
    id: '8A',
    grade: 8,
    section: 'A',
    room: 'Room 203',
    homeroomTeacherId: Cast.whitlock,
  ),
  SchoolClass(
    id: '8B',
    grade: 8,
    section: 'B',
    room: 'Room 204',
    homeroomTeacherId: Cast.okafor,
  ),
];

const _classSizes = {
  '5A': 18,
  '5B': 18,
  '6A': 20,
  '6B': 19,
  '7A': 20,
  '7B': 20,
  '8A': 21,
  '8B': 20,
};

/// One line per class, five days of seven lessons. Solved offline so that no
/// teacher is ever in two places at once; `test/data/timetable_test.dart`
/// checks it stays that way.
const _week = {
  '5A': 'HSCLMGE HSRCMPE AGSEPMU MERSUGL MHPESAL',
  '5B': 'SEGMPLU EMSGAHL MUPSREC SLPHAME ESCRGHM',
  '6A': 'UHMPSEL GHAMESC RPGLMSE EMAPHSU SGLCEMR',
  '6B': 'GMLCEPS RGEHUMS LSMUECP RGHEMAS HAMSLPE',
  '7A': 'SGHALME UEHLSMP EMCGSUA SPEMLHR ECRGPSM',
  '7B': 'LMERASH LRMPGSE SAUEGMH LSMUEPC MEHPCGS',
  '8A': 'EPRMUAS ELPSHGM MCRHASE MCGLSEP ULGESMH',
  '8B': 'RCSEGHM MCSEPLU HLSMEPG GHSARME APSLMEU',
};

const _subjectFor = {
  'M': 'math',
  'E': 'english',
  'S': 'science',
  'H': 'history',
  'G': 'geography',
  'L': 'spanish',
  'C': 'computing',
  'A': 'art',
  'U': 'music',
  'P': 'pe',
  'R': 'reading',
};

String _teacherFor(String code, int grade) => switch (code) {
  'M' => grade <= 6 ? Cast.alvarez : Cast.petrov,
  'E' => grade <= 6 ? Cast.haddad : Cast.whitlock,
  'S' => grade <= 6 ? Cast.diallo : Cast.okafor,
  'H' => Cast.solberg,
  'G' => Cast.costa,
  'L' => Cast.moreno,
  'C' => Cast.zhang,
  'A' => Cast.lindholm,
  'U' => Cast.reyes,
  'P' => Cast.brown,
  _ => Cast.duarte,
};

String _roomFor(String code, SchoolClass c) => switch (code) {
  'S' => c.grade <= 6 ? 'Lab 1' : 'Lab 2',
  'C' => 'Computer room',
  'A' => 'Art studio',
  'U' => 'Music room',
  'P' => 'Sports hall',
  'R' => 'Library',
  _ => c.room,
};

List<Lesson> demoLessons() => [
  for (final c in demoClasses)
    for (final (day, codes) in _week[c.id]!.split(' ').indexed)
      for (final (slot, code) in codes.split('').indexed)
        Lesson(
          classId: c.id,
          weekday: day + 1,
          slot: slot + 1,
          subjectId: _subjectFor[code]!,
          teacherId: _teacherFor(code, c.grade),
          room: _roomFor(code, c),
        ),
];

List<Staff> _staff(Random r, DateTime today) {
  Staff make(
    String id,
    Role role,
    String honorific,
    String name,
    String title,
    int pay,
    int years, {
    List<String> subjects = const [],
    String? homeroom,
  }) => Staff(
    id: id,
    role: role,
    name: name,
    email: _mail(name),
    phone: _phone(r),
    honorific: honorific,
    title: title,
    joined: DateTime(today.year - years, 8, 21),
    monthlyPay: pay * 100,
    subjectIds: subjects,
    homeroomId: homeroom,
  );

  const t = Role.teacher;
  return [
    make(Cast.cho, Role.admin, 'Dr', 'Helen Cho', 'Principal', 7400, 11),
    make(
      Cast.okafor,
      t,
      'Mr',
      'Samuel Okafor',
      'Science teacher',
      4350,
      7,
      subjects: ['science'],
      homeroom: '8B',
    ),
    make(
      Cast.diallo,
      t,
      'Ms',
      'Amara Diallo',
      'Science teacher',
      3980,
      4,
      subjects: ['science'],
      homeroom: '5A',
    ),
    make(
      Cast.alvarez,
      t,
      'Ms',
      'Ruth Alvarez',
      'Maths teacher',
      4210,
      9,
      subjects: ['math'],
      homeroom: '5B',
    ),
    make(
      Cast.petrov,
      t,
      'Mr',
      'Viktor Petrov',
      'Maths teacher',
      4480,
      12,
      subjects: ['math'],
      homeroom: '7A',
    ),
    make(
      Cast.haddad,
      t,
      'Ms',
      'Nora Haddad',
      'English teacher',
      3900,
      3,
      subjects: ['english'],
      homeroom: '6A',
    ),
    make(
      Cast.whitlock,
      t,
      'Mr',
      'James Whitlock',
      'English teacher',
      4300,
      8,
      subjects: ['english'],
      homeroom: '8A',
    ),
    make(
      Cast.solberg,
      t,
      'Ms',
      'Ingrid Solberg',
      'History teacher',
      4120,
      6,
      subjects: ['history'],
      homeroom: '7B',
    ),
    make(
      Cast.costa,
      t,
      'Mr',
      'Rafael Costa',
      'Geography teacher',
      4050,
      5,
      subjects: ['geography'],
      homeroom: '6B',
    ),
    make(
      Cast.moreno,
      t,
      'Ms',
      'Lucia Moreno',
      'Spanish teacher',
      3950,
      4,
      subjects: ['spanish'],
    ),
    make(
      Cast.zhang,
      t,
      'Mr',
      'Wei Zhang',
      'Computing teacher',
      4260,
      5,
      subjects: ['computing'],
    ),
    make(
      Cast.lindholm,
      t,
      'Ms',
      'Freya Lindholm',
      'Art teacher',
      3820,
      2,
      subjects: ['art'],
    ),
    make(
      Cast.reyes,
      t,
      'Mr',
      'Dominic Reyes',
      'Music teacher',
      3860,
      3,
      subjects: ['music'],
    ),
    make(
      Cast.brown,
      t,
      'Ms',
      'Keisha Brown',
      'PE teacher',
      3940,
      6,
      subjects: ['pe'],
    ),
    make(
      Cast.duarte,
      Role.librarian,
      'Ms',
      'Ines Duarte',
      'Librarian',
      3700,
      10,
      subjects: ['reading'],
    ),
    make(
      Cast.bell,
      Role.accountant,
      'Mr',
      'Marcus Bell',
      'Accountant',
      4100,
      6,
    ),
    make(
      Cast.mbeki,
      Role.frontDesk,
      'Ms',
      'Grace Mbeki',
      'Front desk',
      3300,
      8,
    ),
    make(Cast.nowak, Role.driver, 'Mr', 'Tomasz Nowak', 'Bus driver', 3150, 9),
    make(
      Cast.siddiqui,
      Role.driver,
      'Ms',
      'Farah Siddiqui',
      'Bus driver',
      3100,
      4,
    ),
    make(Cast.clarke, Role.driver, 'Mr', 'Owen Clarke', 'Bus driver', 3050, 2),
  ];
}

const _given = [
  'Aaliyah',
  'Aarav',
  'Ada',
  'Adrian',
  'Aiko',
  'Alma',
  'Amir',
  'Ananya',
  'Andre',
  'Anouk',
  'Ari',
  'Astrid',
  'Ayaan',
  'Bashir',
  'Beatriz',
  'Bram',
  'Caleb',
  'Camila',
  'Carlos',
  'Chloe',
  'Cyrus',
  'Dalia',
  'Daniyar',
  'Daria',
  'Diego',
  'Eilidh',
  'Elias',
  'Elif',
  'Emeka',
  'Emilia',
  'Esme',
  'Ezra',
  'Farid',
  'Fatima',
  'Felix',
  'Femi',
  'Freya',
  'Gael',
  'Giulia',
  'Hana',
  'Hassan',
  'Hiro',
  'Ida',
  'Imani',
  'Isaac',
  'Ishaan',
  'Ivy',
  'Jada',
  'Jasper',
  'Jin',
  'Jonas',
  'Juno',
  'Kai',
  'Karim',
  'Kavya',
  'Keira',
  'Kenji',
  'Kofi',
  'Lara',
  'Layla',
  'Leila',
  'Lena',
  'Lin',
  'Lucas',
  'Luna',
  'Maeve',
  'Malik',
  'Marco',
  'Mateo',
  'Mei',
  'Mila',
  'Minh',
  'Musa',
  'Nadia',
  'Naomi',
  'Nia',
  'Niko',
  'Nina',
  'Noah',
  'Olek',
  'Oona',
  'Oscar',
  'Otis',
  'Pavel',
  'Petra',
  'Priya',
  'Quinn',
  'Rania',
  'Ravi',
  'Remy',
  'Rosa',
  'Ruben',
  'Saoirse',
  'Selma',
  'Seo',
  'Soren',
  'Suki',
  'Tariq',
  'Tessa',
  'Theo',
  'Tomas',
  'Uma',
  'Vera',
  'Viggo',
  'Wren',
  'Yara',
  'Yusuf',
  'Zainab',
  'Zane',
  'Zoe',
];

const _family = [
  'Abbott',
  'Adeyemi',
  'Aguilar',
  'Ahmed',
  'Akande',
  'Andersen',
  'Araujo',
  'Bakker',
  'Banerjee',
  'Barros',
  'Bauer',
  'Bianchi',
  'Boateng',
  'Bose',
  'Brandt',
  'Cabrera',
  'Campbell',
  'Carvalho',
  'Chanda',
  'Chen',
  'Cohen',
  'Connolly',
  'Cruz',
  'Dang',
  'Das',
  'Davies',
  'Delgado',
  'Dogan',
  'Dubois',
  'Eriksen',
  'Farouk',
  'Ferrari',
  'Fischer',
  'Flores',
  'Fofana',
  'Gallagher',
  'Garcia',
  'Ghosh',
  'Gupta',
  'Hansen',
  'Hassan',
  'Hoang',
  'Horvath',
  'Hughes',
  'Ibrahim',
  'Ito',
  'Iyer',
  'Jansen',
  'Jimenez',
  'Kamara',
  'Kapoor',
  'Kaya',
  'Khalil',
  'Kim',
  'Kowalski',
  'Kumar',
  'Laurent',
  'Lee',
  'Lindgren',
  'Lopez',
  'Mahmoud',
  'Mbatha',
  'Mehta',
  'Mendoza',
  'Meyer',
  'Mishra',
  'Morales',
  'Murphy',
  'Nair',
  'Nakamura',
  'Ndlovu',
  'Nguyen',
  'Novak',
  'Okonkwo',
  'Oliveira',
  'Osei',
  'Park',
  'Patel',
  'Pereira',
  'Pham',
  'Popov',
  'Qureshi',
  'Rahman',
  'Ramos',
  'Rao',
  'Rossi',
  'Sato',
  'Schmidt',
  'Shah',
  'Silva',
  'Singh',
  'Soto',
  'Suzuki',
  'Svensson',
  'Tan',
  'Torres',
  'Traore',
  'Tran',
  'Usman',
  'Varga',
  'Wagner',
  'Walker',
  'Wong',
  'Yamada',
  'Yilmaz',
  'Zhou',
];

const _grownUps = [
  'Adam',
  'Aisha',
  'Alex',
  'Amina',
  'Anna',
  'Arjun',
  'Ben',
  'Carla',
  'Chidi',
  'Clara',
  'David',
  'Deepa',
  'Elena',
  'Emre',
  'Fiona',
  'George',
  'Hanna',
  'Ibrahim',
  'Irene',
  'Jamal',
  'Joanna',
  'Karin',
  'Kwame',
  'Laila',
  'Lars',
  'Leticia',
  'Manuel',
  'Maria',
  'Mark',
  'Meera',
  'Mina',
  'Nadine',
  'Omar',
  'Paula',
  'Peter',
  'Rahul',
  'Rita',
  'Salma',
  'Sandra',
  'Sanjay',
  'Simone',
  'Sofia',
  'Stefan',
  'Tara',
  'Thomas',
  'Uche',
  'Vanessa',
  'Victor',
  'Yuki',
  'Yusra',
];

const _blood = ['O+', 'A+', 'B+', 'AB+', 'O-', 'A-', 'B-'];

/// Which route and stop each bus rider uses, dealt out in order.
const _busStops = [
  ('north', ['n1', 'n2', 'n3', 'n4', 'n5']),
  ('east', ['e1', 'e2', 'e3', 'e4']),
  ('harbour', ['h1', 'h2', 'h3', 'h4', 'h5']),
];

List<Person> demoPeople(DateTime today) {
  final r = Random(20);
  final people = <Person>[..._staff(r, today)];
  final used = <String>{for (final p in people) p.name};

  String fresh(List<String> first, String last) {
    for (var i = 0; i < 400; i++) {
      final name = '${first[r.nextInt(first.length)]} $last';
      if (used.add(name)) return name;
    }
    throw StateError('Ran out of names for $last');
  }

  people.add(
    Guardian(
      id: Cast.anita,
      name: 'Anita Fernandes',
      email: _mail('Anita Fernandes'),
      phone: '+1 202 555 0142',
      childIds: const [Cast.maya, Cast.leo],
      relation: 'Mother',
    ),
  );
  used.addAll(const ['Anita Fernandes', 'Maya Fernandes', 'Leo Fernandes']);

  // Guardians with one child so far, so later students can join as siblings.
  final families = <({String id, String last, int grade})>[];
  final childIds = <String, List<String>>{};
  final guardians = <Guardian>[];
  final students = <Student>[];
  var serial = 0;
  var rider = 0;

  for (final c in demoClasses) {
    final special = switch (c.id) {
      '8B' => (id: Cast.maya, name: 'Maya Fernandes', roll: 7),
      '5A' => (id: Cast.leo, name: 'Leo Fernandes', roll: 6),
      _ => null,
    };
    for (var roll = 1; roll <= _classSizes[c.id]!; roll++) {
      final born = DateTime(
        today.year - c.grade - 5 - (r.nextInt(3) == 0 ? 1 : 0),
        1 + r.nextInt(12),
        1 + r.nextInt(28),
      );
      if (special != null && special.roll == roll) {
        final isLeo = special.id == Cast.leo;
        students.add(
          Student(
            id: special.id,
            name: special.name,
            email: _mail(special.name),
            phone: '+1 202 555 0142',
            classId: c.id,
            roll: roll,
            house: isLeo ? House.comet : House.aurora,
            guardianIds: const [Cast.anita],
            born: isLeo
                ? DateTime(today.year - 10, 9, 3)
                : DateTime(today.year - 13, 4, 18),
            bloodGroup: 'B+',
            allergies: isLeo ? const ['Peanuts'] : const [],
            routeId: 'north',
            stopId: 'n4',
          ),
        );
        continue;
      }
      serial++;
      final id = 'stu-${serial.toString().padLeft(3, '0')}';
      final sibling = families.isNotEmpty && r.nextInt(100) < 14
          ? families.where((f) => f.grade < c.grade).firstOrNull
          : null;
      final String last;
      final String guardianId;
      if (sibling != null) {
        families.remove(sibling);
        last = sibling.last;
        guardianId = sibling.id;
        childIds[guardianId]!.add(id);
      } else {
        last = _family[(serial * 37 + 11) % _family.length];
        guardianId = 'par-${serial.toString().padLeft(3, '0')}';
        final name = fresh(_grownUps, last);
        childIds[guardianId] = [id];
        guardians.add(
          Guardian(
            id: guardianId,
            name: name,
            email: _mail(name),
            phone: _phone(r),
            childIds: const [],
          ),
        );
        families.add((id: guardianId, last: last, grade: c.grade));
      }
      final name = fresh(_given, last);
      final rides = r.nextInt(100) < 32;
      final (route, stops) = _busStops[rider % _busStops.length];
      final stop = stops[(rider ~/ _busStops.length) % stops.length];
      if (rides) rider++;
      final allergy = r.nextInt(100);
      students.add(
        Student(
          id: id,
          name: name,
          email: _mail(name),
          phone: _phone(r),
          classId: c.id,
          roll: roll,
          house: House.values[(serial + roll) % House.values.length],
          guardianIds: [guardianId],
          born: born,
          bloodGroup: _blood[r.nextInt(_blood.length)],
          allergies: switch (allergy) {
            < 3 => const ['Peanuts'],
            < 6 => const ['Dairy'],
            < 8 => const ['Gluten'],
            < 9 => const ['Eggs'],
            _ => const [],
          },
          routeId: rides ? route : null,
          stopId: rides ? stop : null,
        ),
      );
    }
  }

  return [
    ...people,
    for (final g in guardians) g.copyWith(childIds: childIds[g.id]),
    ...students,
  ];
}
