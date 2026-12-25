import '../models/models.dart';
import 'inbox_store.dart';
import 'store.dart';

/// Who and what the school is made of: people, classes and subjects.
class DirectoryStore extends SchoolStore {
  DirectoryStore(
    super.clock, {
    required this.inbox,
    required this._info,
    required List<Person> people,
    required List<SchoolClass> classes,
  }) : _people = {for (final p in people) p.id: p},
       _classes = {for (final c in classes) c.id: c};

  static const subjects = <Subject>[
    Subject('math', 'Maths'),
    Subject('english', 'English'),
    Subject('science', 'Science'),
    Subject('history', 'History'),
    Subject('geography', 'Geography'),
    Subject('spanish', 'Spanish'),
    Subject('computing', 'Computing'),
    Subject('art', 'Art'),
    Subject('music', 'Music'),
    Subject('pe', 'PE'),
    Subject('reading', 'Reading'),
  ];

  /// Subjects that have exams and appear on report cards.
  static const examSubjects = [
    'math',
    'english',
    'science',
    'history',
    'geography',
    'spanish',
    'computing',
  ];

  final InboxStore inbox;

  SchoolInfo _info;
  Map<String, Person> _people;
  Map<String, SchoolClass> _classes;

  SchoolInfo get info => _info;
  List<SchoolClass> get classes => _classes.values.toList();
  List<Person> get people => _people.values.toList();

  Person? find(String? id) => id == null ? null : _people[id];

  Person person(String id) =>
      _people[id] ?? (throw StateError('No person with id $id'));
  Student student(String id) => person(id) as Student;
  Guardian guardian(String id) => person(id) as Guardian;
  Staff staff(String id) => person(id) as Staff;

  /// A name that is always safe to show, even for someone who has left.
  String nameOf(String? id) => find(id)?.displayName ?? 'Former member';

  SchoolClass classById(String id) =>
      _classes[id] ?? (throw StateError('No class with id $id'));

  static Subject subject(String id) => subjects.firstWhere(
    (s) => s.id == id,
    orElse: () => throw StateError('No subject with id $id'),
  );

  List<Student> get students => _of<Student>();
  List<Guardian> get guardians => _of<Guardian>();
  List<Staff> get staffMembers => _of<Staff>();
  List<Staff> get teachers =>
      staffMembers.where((s) => s.role == Role.teacher).toList();

  List<T> _of<T extends Person>() =>
      _people.values.whereType<T>().where((p) => p.active).toList();

  /// Active students of a class in roll order.
  List<Student> studentsIn(String classId) =>
      students.where((s) => s.classId == classId).toList()
        ..sort((a, b) => a.roll.compareTo(b.roll));

  List<Student> childrenOf(String guardianId) => [
    for (final id in guardian(guardianId).childIds)
      if (_people[id] case final Student child when child.active) child,
  ];

  /// Whose parent someone is: their children at the school or, once none of
  /// them is, those who have left it.
  List<Student> childrenOnRecord(String guardianId) {
    final here = childrenOf(guardianId);
    if (here.isNotEmpty) return here;
    return [
      for (final id in guardian(guardianId).childIds)
        if (_people[id] case final Student child) child,
    ];
  }

  List<Guardian> guardiansOf(String studentId) => [
    for (final id in student(studentId).guardianIds)
      if (_people[id] case final Guardian g when g.active) g,
  ];

  /// Whom to call about a student: the parents who belong to the school or, once
  /// none of them does, those who left along with their child.
  List<Guardian> contactsOf(String studentId) {
    final here = guardiansOf(studentId);
    if (here.isNotEmpty) return here;
    return [
      for (final id in student(studentId).guardianIds)
        if (_people[id] case final Guardian g) g,
    ];
  }

  /// The classes someone is the class teacher of. The class is the only place
  /// this is written down.
  List<SchoolClass> homeroomsOf(String staffId) => [
    for (final c in _classes.values)
      if (c.homeroomTeacherId == staffId) c,
  ];

  /// Who looks after a class: its class teacher. Once they have left, and until
  /// someone else is chosen, the principal stands in.
  Staff leadOf(String classId) {
    final teacher = staff(classById(classId).homeroomTeacherId);
    return teacher.active ? teacher : firstWithRole(Role.admin);
  }

  /// Who looks after a student's class.
  Staff homeroomTeacherOf(String studentId) =>
      leadOf(student(studentId).classId);

  /// The first active person holding a role, e.g. the accountant. While nobody
  /// has the job, the principal stands in.
  Staff firstWithRole(Role role) {
    final staff = staffMembers;
    return staff.where((s) => s.role == role).firstOrNull ??
        staff.firstWhere((s) => s.role == Role.admin);
  }

  /// Everyone an [Audience] reaches: roles are matched directly; class filters
  /// match students in those classes and the guardians of those students.
  List<Person> reach(Audience audience) {
    final everyone = _people.values.where((p) => p.active);
    if (audience.isEveryone) return everyone.toList();
    return everyone.where((p) => inAudience(p, audience)).toList();
  }

  bool inAudience(Person p, Audience a) {
    if (a.roles.isNotEmpty && !a.roles.contains(p.role)) return false;
    if (a.classIds.isEmpty) return true;
    return switch (p) {
      Student s => a.classIds.contains(s.classId),
      Guardian g => childrenOf(g.id).any((c) => a.classIds.contains(c.classId)),
      // Staff see class notices they were addressed by role in.
      Staff _ => a.roles.contains(p.role) || a.roles.isEmpty,
    };
  }

  /// Name search across everyone, best matches first.
  List<Person> search(String query) {
    final ranks = {
      for (final p in _people.values)
        if (p.active) p: ?match(p, query),
    };
    return ranks.keys.toList()..sort((a, b) {
      final byRank = ranks[a]!.compareTo(ranks[b]!);
      return byRank != 0 ? byRank : a.name.compareTo(b.name);
    });
  }

  /// How well a name fits what was typed, best first, or null when it does not.
  /// Staff go by "Mr Okafor" as well: few people know their first names.
  static int? match(Person person, String typed) {
    final words = typed.toLowerCase().split(RegExp(r'[\s.]+'))
      ..removeWhere((w) => w.isEmpty);
    if (words.isEmpty) return null;
    final q = words.join(' ');
    final name = person.name.toLowerCase();
    final known = person.displayName.toLowerCase();
    if (name.startsWith(q) || known.startsWith(q)) return 0;
    final parts = '$known $name'.split(' ');
    if (words.every((w) => parts.any((p) => p.startsWith(w)))) return 1;
    return name.contains(q) ? 2 : null;
  }

  // Actions ------------------------------------------------------------------

  void updateInfo(SchoolInfo info) => commit(() => _info = info);

  void updatePerson(Person person) =>
      commit(() => _people = {..._people, person.id: person});

  /// The parents who go when a student does, having no other child here.
  List<Guardian> parentsLeavingWith(Student student) => [
    for (final g in guardiansOf(student.id))
      if (childrenOf(g.id).every((c) => c.id == student.id)) g,
  ];

  /// Whether someone who has left can be marked as back. A parent belongs to the
  /// school through a child, so one of theirs has to be here.
  bool canComeBack(Person who) =>
      who is! Guardian || childrenOf(who.id).isNotEmpty;

  /// Marks someone as left today, or as back. Parents with no other child here
  /// go with a student, and come back with them.
  void setActive(String personId, {required bool active}) {
    final who = person(personId);
    if (who.active == active || active && !canComeBack(who)) return;
    final parents = switch (who) {
      Student s when active => [
        for (final id in s.guardianIds)
          // Not one who was gone before the student left.
          if (_people[id] case final Guardian g
              when !(g.leftOn?.isBefore(s.leftOn!) ?? true))
            g,
      ],
      Student s => parentsLeavingWith(s),
      _ => const <Guardian>[],
    };
    DateTime? leftOn() => active ? null : clock.today;
    commit(
      () => _people = {
        ..._people,
        for (final p in [who, ...parents])
          p.id: switch (p) {
            Student s => s.copyWith(leftOn: leftOn),
            Guardian g => g.copyWith(leftOn: leftOn),
            Staff s => s.copyWith(leftOn: leftOn),
          },
      },
    );
  }

  /// Moves a student to another class, where they get the next roll number, and
  /// tells them, their family and whoever looks after the class. That takes the
  /// place of the news of their last move, which is returned for [undoMove].
  List<AppAlert> moveToClass(String studentId, String classId, {String? by}) {
    final s = student(studentId);
    if (s.classId == classId) return const [];
    updatePerson(
      s.copyWith(classId: classId, roll: _nextRoll(classId), movedOn: now),
    );
    final lead = leadOf(classId);
    final earlier = inbox.about(_move(studentId));
    inbox
      ..withdraw(_move(studentId))
      ..notify(
        [studentId],
        kind: AlertKind.notice,
        title: 'You are in $classId now',
        body: '${lead.displayName} looks after the class.',
        link: 'timetable',
        about: _move(studentId),
      )
      ..notify(
        s.guardianIds,
        kind: AlertKind.notice,
        title: '${s.firstName} is in $classId now',
        body: '${lead.displayName} looks after the class.',
        link: 'child:$studentId',
        about: _move(studentId),
      );
    _tellLead(studentId, 'They come from ${s.classId}.', by: by);
    return earlier;
  }

  /// The number after the highest in a class. Those who have left the school
  /// keep theirs, since they may come back.
  int _nextRoll(String classId) => _people.values
      .whereType<Student>()
      .where((s) => s.classId == classId)
      .fold(1, (next, s) => s.roll < next ? next : s.roll + 1);

  /// Tells whoever looks after a student's class that they are joining it,
  /// unless it was them who put the student there.
  void _tellLead(String studentId, String body, {String? by}) {
    final s = student(studentId);
    final lead = leadOf(s.classId).id;
    inbox.notify(
      [if (lead != by) lead],
      kind: AlertKind.notice,
      title: '${s.name} is joining ${s.classId}',
      body: body,
      link: 'studentProfile:$studentId',
      about: _move(studentId),
    );
  }

  /// Puts a student back as they were [before] a move, as if it had not
  /// happened. [news] is what the move took the place of.
  void undoMove(Student before, [List<AppAlert> news = const []]) {
    updatePerson(before);
    inbox
      ..withdraw(_move(before.id))
      ..putBack(news);
  }

  static String _move(String studentId) => 'move/$studentId';

  /// The house with the fewest students or, among equals, the one with the
  /// fewest in the class.
  House _smallestHouse(String classId) {
    int size(Iterable<Student> of, House house) =>
        of.where((s) => s.house == house).length;
    final everyone = students;
    final roster = studentsIn(classId);
    return House.values.reduce((best, house) {
      final gap = size(everyone, house) - size(everyone, best);
      if (gap != 0) return gap < 0 ? house : best;
      return size(roster, house) < size(roster, best) ? house : best;
    });
  }

  /// Enrols a new student, creating or linking the guardian, and tells them, the
  /// family and whoever looks after the class.
  Student enrol({
    required String name,
    required String classId,
    required String guardianName,
    required String guardianPhone,
    House? house,
    String? by,
  }) {
    final studentId = newId('stu');
    final existing = guardians
        .where((g) => g.phone == guardianPhone && g.name == guardianName)
        .firstOrNull;
    final guardian = existing == null
        ? Guardian(
            id: newId('par'),
            name: guardianName,
            email: _mail(guardianName),
            phone: guardianPhone,
            childIds: [studentId],
          )
        : existing.copyWith(childIds: [...existing.childIds, studentId]);
    final student = Student(
      id: studentId,
      name: name,
      // A parent and child may share a name too.
      email: _mail(name, except: guardian.email),
      phone: guardianPhone,
      classId: classId,
      roll: _nextRoll(classId),
      house: house ?? _smallestHouse(classId),
      guardianIds: [guardian.id],
      born: DateTime(now.year - classById(classId).grade - 5, 6, 15),
      bloodGroup: 'Not recorded',
      joinedOn: dayOf(now),
    );
    commit(
      () => _people = {..._people, guardian.id: guardian, student.id: student},
    );
    final welcome = 'Welcome to ${_info.name}';
    final lead = '${leadOf(classId).displayName} looks after the class.';
    inbox
      ..notify(
        [studentId],
        kind: AlertKind.notice,
        title: welcome,
        body: 'You are in $classId. $lead',
        link: 'timetable',
      )
      ..notify(
        [guardian.id],
        kind: AlertKind.notice,
        // A family with a child here already knows the school.
        title: existing == null
            ? welcome
            : '${student.firstName} is in $classId now',
        body: existing == null
            ? '${student.firstName} is in $classId. $lead'
            : lead,
        link: 'child:$studentId',
      );
    _tellLead(studentId, 'They are new to the school.', by: by);
    return student;
  }

  Staff hire({
    required String name,
    required Role role,
    required String title,
    required String phone,
    int monthlyPay = 320000,
    List<String> subjectIds = const [],
  }) {
    final member = Staff(
      id: newId('stf'),
      role: role,
      name: name,
      email: _mail(name),
      phone: phone,
      honorific: '',
      title: title,
      joined: clock.today,
      monthlyPay: monthlyPay,
      subjectIds: subjectIds,
    );
    updatePerson(member);
    return member;
  }

  /// Gives a class a new class teacher, and tells the teachers and families.
  /// When it goes back to whoever had it this morning, only those who had read
  /// of a change hear that there is none.
  void setHomeroom(String classId, String teacherId) {
    final was = classById(classId);
    if (was.homeroomTeacherId == teacherId) return;
    final next = was.handTo(teacherId, clock.today);
    commit(() => _classes = {..._classes, classId: next});

    final about = 'lead/$classId';
    final slip = teacherId == next.ledBefore;
    final again = teacherId == was.ledBefore;
    final old = staff(was.homeroomTeacherId);
    final unaware = inbox.unreadBy(about);
    final aware = inbox.withdraw(about, from: slip ? null : unaware);
    final told = slip
        ? aware
        : {
            teacherId,
            next.ledBefore!,
            if (!unaware.contains(old.id)) old.id,
            for (final s in studentsIn(classId)) ...[s.id, ...s.guardianIds],
          };
    final lead = leadOf(classId);
    inbox
      ..notify(
        told.where((id) => id == lead.id),
        kind: AlertKind.notice,
        title:
            'You are the class teacher of $classId ${again ? 'again' : 'now'}',
        body: 'Its register and time off requests come to you.',
        link: 'classes:$classId',
        about: about,
      )
      ..notify(
        told.where((id) => id != lead.id && person(id).active),
        kind: AlertKind.notice,
        title: again
            ? '${lead.displayName} looks after $classId again'
            : '$classId has a new class teacher',
        body: again
            ? '${old.displayName} no longer does.'
            : '${lead.displayName} looks after the class from today.',
        link: 'directory:${lead.id}',
        about: about,
      );
  }

  /// A sign-in address made from a name, with a number when someone, here or
  /// left, already has it. Two people with one address would share an account.
  String _mail(String name, {String? except}) {
    final slug = name.toLowerCase().replaceAll(RegExp('[^a-z]+'), '.');
    final domain = _info.email.split('@').last;
    final taken = {
      ?except?.toLowerCase(),
      for (final p in _people.values) p.email.toLowerCase(),
    };
    var mail = '$slug@$domain';
    for (var n = 2; taken.contains(mail.toLowerCase()); n++) {
      mail = '$slug$n@$domain';
    }
    return mail;
  }

  @override
  String get key => 'directory';

  @override
  Json toJson() => {
    'info': _info.toJson(),
    'people': [for (final p in _people.values) p.toJson()],
    'classes': [for (final c in _classes.values) c.toJson()],
  };

  @override
  void restore(Json json) => commit(() {
    _info = SchoolInfo.fromJson(json.object('info'));
    _people = {for (final p in json.list('people', Person.fromJson)) p.id: p};
    _classes = {
      for (final c in json.list('classes', SchoolClass.fromJson)) c.id: c,
    };
  });
}
