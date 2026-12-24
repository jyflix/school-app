import '../hash.dart';
import '../models/models.dart';
import 'seed_people.dart';

DateTime _school(DateTime today, int days) {
  var d = dayOf(today);
  final step = days < 0 ? -1 : 1;
  for (var left = days.abs(); left > 0;) {
    d = addDays(d, step);
    if (isSchoolDay(d)) left--;
  }
  return d;
}

DateTime _at(DateTime day, int hour, [int minute = 0]) =>
    DateTime(day.year, day.month, day.day, hour, minute);

const _staffRoles = {
  Role.teacher,
  Role.admin,
  Role.accountant,
  Role.librarian,
  Role.driver,
  Role.frontDesk,
};

List<Notice> demoNotices(DateTime now, List<Person> people) {
  final everyone = [for (final p in people) p.id];

  /// A stable share of readers for a notice, so counts look lived-in. The demo
  /// accounts still find something new to read.
  Set<String> readers(
    String id,
    double share, {
    Set<String> except = const {},
  }) => {
    for (final p in everyone)
      if (stableUnit('read/$id/$p') < share && !except.contains(p)) p,
  };
  const demo = {
    Cast.maya,
    Cast.anita,
    Cast.okafor,
    Cast.cho,
    Cast.bell,
    Cast.duarte,
    Cast.nowak,
    Cast.mbeki,
  };
  final yesterday = _school(now, -1);
  return [
    Notice(
      id: 'nt-fair',
      title: 'Science fair sign-ups close this week',
      body:
          'Pairs or solo, any topic, any grade. Give your project title to '
          'your science teacher. Tables, power sockets and one volcano per '
          'person are provided.',
      authorId: Cast.cho,
      postedAt: _at(yesterday, 15, 10),
      topic: NoticeTopic.events,
      pinned: true,
      readBy: readers('fair', .55, except: demo),
    ),
    Notice(
      id: 'nt-goggles',
      title: 'Bring your goggles',
      body:
          'We are heating things tomorrow. No goggles, no Bunsen burner. Long '
          'hair tied back, please.',
      authorId: Cast.okafor,
      postedAt: _at(dayOf(now), 8, 5),
      topic: NoticeTopic.academics,
      audience: const Audience(
        roles: {Role.student, Role.parent},
        classIds: {'8B'},
      ),
      readBy: readers('goggles', .35, except: demo),
    ),
    Notice(
      id: 'nt-ptm',
      title: 'Parent-teacher meetings: booking is open',
      body:
          'Ten-minute slots with every teacher. Book from the Meetings page, '
          'and add a line about what you want to cover so we can prepare.',
      authorId: Cast.cho,
      postedAt: _at(_school(now, -2), 9),
      audience: const Audience(roles: {Role.parent, Role.teacher}),
      readBy: readers('ptm', .6, except: {Cast.anita}),
    ),
    Notice(
      id: 'nt-library',
      title: 'The library stays open until 4:30',
      body:
          'Come and read, revise or just be somewhere quiet. Tuesdays and '
          'Thursdays, all term. Snacks stay outside.',
      authorId: Cast.duarte,
      postedAt: _at(_school(now, -3), 12, 20),
      readBy: readers('library', .7),
    ),
    Notice(
      id: 'nt-staff',
      title: 'Staff meeting moves to 3:00',
      body:
          'We will be in the library this time. Agenda: exam timetable, '
          'science fair duties and the car park.',
      authorId: Cast.cho,
      postedAt: _at(yesterday, 11),
      audience: const Audience(roles: _staffRoles),
      readBy: readers('staff', .5, except: {Cast.okafor, Cast.bell}),
    ),
    Notice(
      id: 'nt-cross',
      title: 'Cross-country: three medals',
      body:
          'Well run, everyone. Special mention to the Grade 6 team, who '
          'finished holding hands and still came second.',
      authorId: Cast.brown,
      postedAt: _at(_school(now, -4), 15, 40),
      topic: NoticeTopic.sports,
      readBy: readers('cross', .75),
    ),
    Notice(
      id: 'nt-bus',
      title: 'North loop: Mill Lane stop has moved',
      body:
          'Roadworks until the end of the month. The bus now stops outside the '
          'bakery, 50 metres up the hill.',
      authorId: Cast.mbeki,
      postedAt: _at(_school(now, -5), 13),
      topic: NoticeTopic.transport,
      readBy: readers('bus', .6),
    ),
    Notice(
      id: 'nt-bottles',
      title: 'Bring a water bottle',
      body: 'The new fountains are in. Refill as often as you like.',
      authorId: Cast.cho,
      postedAt: _at(_school(now, -8), 10),
      readBy: readers('bottles', .85),
    ),
  ];
}

List<SchoolEvent> demoEvents(DateTime now, List<Person> people) {
  Map<String, Rsvp> replies(String id, double share, {Set<Role>? roles}) => {
    for (final p in people)
      if ((roles == null || roles.contains(p.role)) &&
          p.id != Cast.maya &&
          p.id != Cast.anita &&
          stableUnit('rsvp/$id/${p.id}') < share)
        p.id: switch (stableHash('$id${p.id}') % 10) {
          < 7 => Rsvp.going,
          < 9 => Rsvp.maybe,
          _ => Rsvp.no,
        },
  };
  final photo = _school(now, 1);
  final football = _school(now, 3);
  final meetings = _school(now, 5);
  final fair = _school(now, 8);
  final trip = _school(now, 11);
  final concert = _school(now, 14);
  final closed = _school(now, 18);
  final art = _school(now, 6);
  final assembly = _school(now, -3);
  return [
    SchoolEvent(
      id: 'ev-assembly',
      title: 'Kindness assembly',
      about: 'Songs, thank-you notes and the monthly house scores.',
      kind: EventKind.arts,
      startsAt: _at(assembly, 8),
      endsAt: _at(assembly, 8, 40),
      place: 'Main hall',
      rsvps: replies('assembly', .5),
    ),
    SchoolEvent(
      id: 'ev-photo',
      title: 'Class photo day',
      about:
          'Full uniform and your best ordinary face. Siblings can ask for a '
          'photo together at break.',
      kind: EventKind.academic,
      startsAt: _at(photo, 9),
      endsAt: _at(photo, 13),
      place: 'Front steps',
      asksReply: false,
    ),
    SchoolEvent(
      id: 'ev-football',
      title: 'House football final',
      about:
          'Aurora play Comet for the cup. Bring something in your house '
          'colour and something to shout with.',
      kind: EventKind.sports,
      startsAt: _at(football, 15),
      endsAt: _at(football, 16, 30),
      place: 'Lower field',
      rsvps: replies('football', .4),
    ),
    SchoolEvent(
      id: 'ev-meetings',
      title: 'Parent-teacher meetings',
      about:
          'Ten minutes with each teacher. Book your slots ahead so nobody '
          'waits in a corridor.',
      kind: EventKind.meeting,
      startsAt: _at(meetings, 16),
      endsAt: _at(meetings, 18),
      place: 'Classrooms',
      audience: const Audience(
        roles: {Role.parent, Role.teacher, Role.admin, Role.frontDesk},
      ),
      rsvps: replies('meetings', .45, roles: {Role.parent}),
    ),
    SchoolEvent(
      id: 'ev-art',
      title: 'Art week',
      about: 'The corridors become a gallery. Every class adds one wall.',
      kind: EventKind.arts,
      startsAt: _at(art, 8),
      endsAt: _at(addDays(art, 4), 15),
      place: 'Whole school',
      allDay: true,
      asksReply: false,
    ),
    SchoolEvent(
      id: 'ev-fair',
      title: 'Science fair',
      about:
          'Forty tables of home-made experiments. Families are welcome from '
          '2:30, and voting for the people\u2019s choice closes at 4:00.',
      kind: EventKind.academic,
      startsAt: _at(fair, 13),
      endsAt: _at(fair, 16),
      place: 'Sports hall',
      rsvps: replies('fair', .5),
    ),
    SchoolEvent(
      id: 'ev-trip',
      title: 'Grade 8 museum trip',
      about:
          'A day at the science museum, with a planetarium show after lunch. '
          'Packed lunch and a signed consent form needed.',
      kind: EventKind.trip,
      startsAt: _at(trip, 8, 30),
      endsAt: _at(trip, 16),
      place: 'City Science Museum',
      audience: const Audience(classIds: {'8A', '8B'}),
      asksReply: false,
    ),
    SchoolEvent(
      id: 'ev-concert',
      title: 'School concert',
      about:
          'Choir, band and one very ambitious violin solo. Tickets are free, '
          'but let us know you are coming so we put out enough chairs.',
      kind: EventKind.arts,
      startsAt: _at(concert, 18),
      endsAt: _at(concert, 20),
      place: 'Main hall',
      rsvps: replies('concert', .35),
    ),
    SchoolEvent(
      id: 'ev-closed',
      title: 'Founders\u2019 day: school closed',
      about: 'No lessons and no buses. Back to normal the next school day.',
      kind: EventKind.holiday,
      startsAt: _at(closed, 0),
      endsAt: _at(closed, 23, 59),
      place: 'Larkfield School',
      allDay: true,
      asksReply: false,
    ),
  ];
}

List<Poll> demoPolls(DateTime now, List<Person> people) {
  Map<String, int> votes(
    String id,
    int options,
    bool Function(Person) who,
    double share,
  ) => {
    for (final p in people)
      if (who(p) && stableUnit('vote/$id/${p.id}') < share)
        p.id: stableHash('$id=${p.id}') % (options + 1) % options,
  };
  return [
    Poll(
      id: 'pl-club',
      question: 'Which new club should we start next term?',
      options: const ['Film making', 'Climbing', 'Cooking', 'Board games'],
      authorId: Cast.cho,
      closesAt: _at(_school(now, 4), 15),
      audience: const Audience(roles: {Role.student}),
      votes: votes('club', 4, (p) => p is Student && p.id != Cast.maya, .5),
    ),
    Poll(
      id: 'pl-lunch',
      question: 'When suits you best for parent evenings?',
      options: const ['Straight after school', '5 to 7 pm', 'Saturday morning'],
      authorId: Cast.cho,
      closesAt: _at(_school(now, 6), 18),
      audience: const Audience(roles: {Role.parent}),
      votes: votes(
        'evening',
        3,
        (p) => p is Guardian && p.id != Cast.anita,
        .4,
      ),
    ),
    Poll(
      id: 'pl-staff',
      question: 'What should the staff room get first?',
      options: const [
        'A better coffee machine',
        'New chairs',
        'A quiet corner',
      ],
      authorId: Cast.mbeki,
      closesAt: _at(_school(now, 2), 16),
      audience: const Audience(roles: _staffRoles),
      votes: votes(
        'staff',
        3,
        (p) => p is Staff && p.id != Cast.okafor && p.id != Cast.cho,
        .7,
      ),
    ),
    Poll(
      id: 'pl-colour',
      question: 'What colour should the new lockers be?',
      options: const ['Sky blue', 'Sunflower', 'Leaf green'],
      authorId: Cast.cho,
      closesAt: _at(_school(now, -6), 15),
      votes: votes('colour', 3, (p) => p is Student, .75),
    ),
  ];
}

List<Club> demoClubs(List<Student> students) {
  Set<String> members(String id, int count, {Set<String> plus = const {}}) {
    final pool = [
      for (final s in students)
        if (s.id != Cast.maya && s.id != Cast.leo) s.id,
    ]..sort((a, b) => stableHash('$id/$a').compareTo(stableHash('$id/$b')));
    return {...plus, ...pool.take(count)};
  }

  return [
    Club(
      id: 'cl-garden',
      emblem: 'garden',
      name: 'Eco garden',
      about:
          'Grow food, build bug hotels and work out what the slugs are up to.',
      leadId: Cast.okafor,
      weekday: DateTime.wednesday,
      time: 14 * 60 + 50,
      place: 'Garden, behind Lab 2',
      capacity: 18,
      memberIds: members('garden', 13, plus: {Cast.maya}),
    ),
    Club(
      id: 'cl-robot',
      emblem: 'robot',
      name: 'Robotics',
      about: 'Build it, code it, watch it drive into a wall, fix it.',
      leadId: Cast.zhang,
      weekday: DateTime.tuesday,
      time: 14 * 60 + 50,
      place: 'Computer room',
      capacity: 16,
      memberIds: members('robot', 14),
    ),
    Club(
      id: 'cl-choir',
      emblem: 'music',
      name: 'Choir',
      about: 'No audition. If you can hum, you can join.',
      leadId: Cast.reyes,
      weekday: DateTime.monday,
      time: 14 * 60 + 50,
      place: 'Music room',
      capacity: 40,
      memberIds: members('choir', 27),
    ),
    Club(
      id: 'cl-chess',
      emblem: 'chess',
      name: 'Chess',
      about: 'Beginners welcome. Mr Petrov only beats you kindly.',
      leadId: Cast.petrov,
      weekday: DateTime.thursday,
      time: 12 * 60,
      place: 'Room 201',
      capacity: 20,
      memberIds: members('chess', 11),
    ),
    Club(
      id: 'cl-football',
      emblem: 'football',
      name: 'Football',
      about: 'Mixed training for every level, whatever the weather.',
      leadId: Cast.brown,
      weekday: DateTime.friday,
      time: 14 * 60 + 50,
      place: 'Lower field',
      capacity: 30,
      memberIds: members('football', 24, plus: {Cast.leo}),
    ),
    Club(
      id: 'cl-drama',
      emblem: 'drama',
      name: 'Drama',
      about: 'This term: a murder mystery where the audience picks the ending.',
      leadId: Cast.whitlock,
      weekday: DateTime.tuesday,
      time: 14 * 60 + 50,
      place: 'Main hall',
      capacity: 22,
      memberIds: members('drama', 22),
    ),
    Club(
      id: 'cl-art',
      emblem: 'art',
      name: 'Open studio',
      about: 'Paint, clay and printing. Bring an idea or borrow one.',
      leadId: Cast.lindholm,
      weekday: DateTime.thursday,
      time: 14 * 60 + 50,
      place: 'Art studio',
      capacity: 16,
      memberIds: members('art', 9),
    ),
    Club(
      id: 'cl-debate',
      emblem: 'debate',
      name: 'Debate',
      about: 'Learn to argue both sides, then swap.',
      leadId: Cast.solberg,
      weekday: DateTime.wednesday,
      time: 12 * 60,
      place: 'Room 202',
      capacity: 18,
      memberIds: members('debate', 12),
    ),
  ];
}

List<LostItem> demoLost(DateTime now) => [
  LostItem(
    id: 'lost-1',
    name: 'Blue water bottle',
    place: 'Lower field',
    details: 'Dented near the bottom, with a planet sticker.',
    foundOn: _at(_school(now, -1), 15, 20),
  ),
  LostItem(
    id: 'lost-2',
    name: 'Grey hoodie, size M',
    place: 'Music room',
    details: 'No name inside.',
    foundOn: _at(_school(now, -2), 14),
  ),
  LostItem(
    id: 'lost-3',
    name: 'Scientific calculator',
    place: 'Room 203',
    details: 'Initials scratched on the back.',
    foundOn: _at(_school(now, -2), 9, 50),
  ),
  LostItem(
    id: 'lost-4',
    name: 'One red glove',
    place: 'Bus, North loop',
    details: 'Left hand. The right one must be lonely.',
    foundOn: _at(_school(now, -4), 7, 55),
  ),
  LostItem(
    id: 'lost-5',
    name: 'Silver house key',
    place: 'Library',
    details: 'On a green ribbon.',
    foundOn: _at(_school(now, -6), 12, 40),
    status: LostStatus.claimed,
    claimedBy: Cast.whitlock,
  ),
];

List<ChatThread> demoChats(DateTime now, List<Student> students) {
  final today = dayOf(now);
  var serial = 0;
  ChatMessage m(String from, int days, int hour, int minute, String text) {
    serial++;
    return ChatMessage(
      id: 'msg-$serial',
      senderId: from,
      text: text,
      sentAt: addDays(today, days).add(Duration(hours: hour, minutes: minute)),
    );
  }

  String mate(int index) => students
      .where((s) => s.classId == '8B' && s.id != Cast.maya)
      .elementAt(index)
      .id;
  final longAgo = addDays(today, -1);

  /// Everyone has read up to yesterday, plus whoever is listed up to now.
  Map<String, DateTime> read(
    List<String> members, {
    List<String> all = const [],
  }) => {for (final id in members) id: all.contains(id) ? now : longAgo};

  final science = [Cast.okafor, Cast.maya, for (var i = 0; i < 8; i++) mate(i)];
  final study = [Cast.maya, mate(1), mate(4)];
  const grade8 = [
    Cast.okafor,
    Cast.whitlock,
    Cast.petrov,
    Cast.solberg,
    Cast.moreno,
  ];
  const office = [Cast.cho, Cast.bell, Cast.mbeki, Cast.duarte];

  return [
    ChatThread(
      id: 'ch-anita-okafor',
      memberIds: const [Cast.anita, Cast.okafor],
      messages: [
        m(
          Cast.anita,
          -3,
          18,
          20,
          'Hello Mr Okafor, how is Maya getting on since the mid-terms?',
        ),
        m(
          Cast.okafor,
          -3,
          19,
          2,
          'Really well. Her food web was one of the best in the class.',
        ),
        m(
          Cast.okafor,
          -3,
          19,
          3,
          'She could speak up more. Her ideas are better than she thinks.',
        ),
        m(Cast.anita, -3, 19, 15, 'That is lovely to hear. I will nudge her.'),
        m(
          Cast.anita,
          0,
          7,
          48,
          'Is she allowed to bring plants from home for the science fair?',
        ),
      ],
      readAt: read(const [Cast.anita, Cast.okafor], all: const [Cast.anita]),
    ),
    ChatThread(
      id: 'ch-anita-diallo',
      memberIds: const [Cast.anita, Cast.diallo],
      messages: [
        m(
          Cast.diallo,
          -1,
          15,
          5,
          'Leo measured his bean three times today. It is now officially a class pet.',
        ),
        m(Cast.anita, -1, 17, 30, 'He has named it Kevin.'),
        m(Cast.diallo, 0, 8, 2, 'Kevin has a name badge as of this morning.'),
      ],
      readAt: read(const [Cast.anita, Cast.diallo], all: const [Cast.diallo]),
    ),
    ChatThread(
      id: 'ch-8b-science',
      title: '8B Science',
      memberIds: science,
      messages: [
        m(
          Cast.okafor,
          -1,
          15,
          30,
          'Lab write-ups are due tomorrow at the first bell. Half a page is fine.',
        ),
        m(mate(2), -1, 16, 12, 'Do we have to draw the beaker?'),
        m(
          Cast.okafor,
          -1,
          16,
          20,
          'A sketch helps. It does not have to be good.',
        ),
        m(mate(5), -1, 16, 21, 'Mine looks like a hat'),
        m(Cast.maya, -1, 16, 25, 'A scientific hat'),
        m(
          Cast.okafor,
          0,
          8,
          6,
          'Goggles tomorrow, please. We are heating copper sulfate.',
        ),
      ],
      readAt: read(science, all: const [Cast.okafor]),
    ),
    ChatThread(
      id: 'ch-maya-study',
      title: 'Study group',
      memberIds: study,
      messages: [
        m(mate(1), -1, 17, 40, 'Library after school on Thursday?'),
        m(Cast.maya, -1, 17, 44, 'Yes! I will book the big table'),
        m(mate(4), 0, 7, 58, 'I finally get ratios. Bring snacks (outside)'),
      ],
      readAt: read(study, all: [mate(4)]),
    ),
    ChatThread(
      id: 'ch-maya-okafor',
      memberIds: const [Cast.maya, Cast.okafor],
      messages: [
        m(
          Cast.maya,
          -2,
          15,
          12,
          'Can I test two kinds of light for the science fair?',
        ),
        m(
          Cast.okafor,
          -2,
          15,
          40,
          'Great idea. Change one thing at a time and keep the distance the same.',
        ),
      ],
      readAt: read(
        const [Cast.maya, Cast.okafor],
        all: const [Cast.maya, Cast.okafor],
      ),
    ),
    ChatThread(
      id: 'ch-cho-okafor',
      memberIds: const [Cast.cho, Cast.okafor],
      messages: [
        m(
          Cast.cho,
          -1,
          14,
          10,
          'How many tables do you need for the science fair?',
        ),
        m(
          Cast.okafor,
          -1,
          14,
          35,
          'Forty, and as many extension leads as we own.',
        ),
        m(
          Cast.cho,
          0,
          9,
          55,
          'Done. Could you also cover the opening speech? Two minutes.',
        ),
      ],
      readAt: read(const [Cast.cho, Cast.okafor], all: const [Cast.cho]),
    ),
    ChatThread(
      id: 'ch-grade8',
      title: 'Grade 8 teachers',
      memberIds: grade8,
      messages: [
        m(
          Cast.whitlock,
          -1,
          12,
          5,
          'Can we stagger homework next week? Three due on the same day again.',
        ),
        m(Cast.solberg, -1, 12, 9, 'I can move mine to Friday.'),
        m(Cast.petrov, -1, 12, 30, 'Maths will be light. I promise.'),
      ],
      readAt: read(grade8, all: grade8),
    ),
    ChatThread(
      id: 'ch-office',
      title: 'Front office',
      memberIds: office,
      messages: [
        m(Cast.mbeki, -1, 10, 20, 'The printer is asking for magenta again.'),
        m(Cast.bell, -1, 10, 31, 'Ordered. It arrives tomorrow morning.'),
        m(Cast.mbeki, 0, 9, 12, 'Magenta has arrived. Peace is restored.'),
      ],
      readAt: read(office, all: const [Cast.mbeki]),
    ),
    ChatThread(
      id: 'ch-cho-bell',
      memberIds: const [Cast.cho, Cast.bell],
      messages: [
        m(Cast.cho, -1, 16, 0, 'Where are we with instalment 4?'),
        m(
          Cast.bell,
          -1,
          16,
          18,
          'A little over half are in. I will send reminders before the due date.',
        ),
      ],
      readAt: read(
        const [Cast.cho, Cast.bell],
        all: const [Cast.cho, Cast.bell],
      ),
    ),
    ChatThread(
      id: 'ch-nowak-mbeki',
      memberIds: const [Cast.nowak, Cast.mbeki],
      messages: [
        m(
          Cast.nowak,
          -1,
          14,
          20,
          'The side gate sticks. Can someone look at it before the afternoon run?',
        ),
        m(Cast.mbeki, -1, 14, 26, 'On it. I have logged a request.'),
        m(Cast.mbeki, 0, 9, 40, 'Fixed! Give it a push and it glides.'),
      ],
      readAt: read(const [Cast.nowak, Cast.mbeki], all: const [Cast.mbeki]),
    ),
    ChatThread(
      id: 'ch-anita-nowak',
      memberIds: const [Cast.anita, Cast.nowak],
      messages: [
        m(Cast.anita, -4, 7, 10, 'Leo left a red glove on the bus, I think.'),
        m(Cast.nowak, -4, 8, 15, 'Found it. It is at the front desk now.'),
      ],
      readAt: read(
        const [Cast.anita, Cast.nowak],
        all: const [Cast.anita, Cast.nowak],
      ),
    ),
    ChatThread(
      id: 'ch-duarte-whitlock',
      memberIds: const [Cast.duarte, Cast.whitlock],
      messages: [
        m(
          Cast.whitlock,
          -2,
          11,
          50,
          'Do we have a class set of A Christmas Carol?',
        ),
        m(
          Cast.duarte,
          -2,
          12,
          15,
          'Twelve copies, and four are out. I can chase them.',
        ),
        m(Cast.whitlock, 0, 8, 30, 'That would be wonderful, thank you.'),
      ],
      readAt: read(
        const [Cast.duarte, Cast.whitlock],
        all: const [Cast.whitlock],
      ),
    ),
  ];
}

List<Merit> demoMerits(
  DateTime now,
  List<Student> students,
  List<Staff> staff,
) {
  const reasons = [
    ('Helped a classmate', 5),
    ('Great question', 3),
    ('Outstanding effort', 5),
    ('Teamwork', 4),
    ('Kindness', 5),
    ('Creative thinking', 4),
    ('Most improved', 6),
  ];
  Merit maya(int days, String by, String reason, int points) => Merit(
    id: 'mer-maya-$days',
    studentId: Cast.maya,
    givenBy: by,
    points: points,
    reason: reason,
    at: _at(_school(now, -days), 13, 20),
  );
  final teachers = staff.where((s) => s.role == Role.teacher).toList();
  return [
    maya(1, Cast.okafor, 'Great question', 3),
    maya(3, Cast.moreno, 'Most improved', 6),
    maya(6, Cast.zhang, 'Creative thinking', 4),
    maya(9, Cast.whitlock, 'Kindness', 5),
    maya(13, Cast.okafor, 'Outstanding effort', 5),
    maya(17, Cast.brown, 'Teamwork', 4),
    maya(22, Cast.duarte, 'Helped a classmate', 5),
    maya(27, Cast.petrov, 'Outstanding effort', 5),
    maya(33, Cast.costa, 'Teamwork', 4),
    for (final s in students)
      if (s.id != Cast.maya)
        for (var i = 0; i < 3; i++)
          if (stableUnit('merit/${s.id}/$i') < .34)
            Merit(
              id: 'mer-${s.id}-$i',
              studentId: s.id,
              givenBy: teachers[stableHash('${s.id}$i') % teachers.length].id,
              points: reasons[stableHash('$i-${s.id}') % reasons.length].$2,
              reason: reasons[stableHash('$i-${s.id}') % reasons.length].$1,
              at: _at(
                _school(now, -(1 + stableHash('${s.id}-day-$i') % 30)),
                9 + stableHash('h${s.id}$i') % 5,
                stableHash('m${s.id}$i') % 60,
              ),
            ),
  ];
}

const demoHousePoints = {
  House.aurora: 212,
  House.comet: 224,
  House.zenith: 187,
  House.solstice: 205,
};
