import 'json.dart';

enum Role {
  student,
  parent,
  teacher,
  admin,
  accountant,
  librarian,
  driver,
  frontDesk;

  bool get isStaff => this != student && this != parent;
}

/// The four houses. Named, like the app, after things in the sky.
enum House {
  aurora('Aurora'),
  comet('Comet'),
  zenith('Zenith'),
  solstice('Solstice');

  const House(this.label);
  final String label;
}

sealed class Person {
  const Person({
    required this.id,
    required this.role,
    required this.name,
    required this.email,
    required this.phone,
    this.leftOn,
  });

  final String id;
  final Role role;
  final String name;
  final String email;
  final String phone;

  /// When they left the school, or null while they belong to it.
  final DateTime? leftOn;

  bool get active => leftOn == null;

  String get firstName => name.split(' ').first;
  String get lastName => name.split(' ').last;

  /// How other people in the app see this person ("Mr Okafor", "Maya Fernandes").
  String get displayName => name;

  String get initials {
    final parts = name.split(' ').where((p) => p.isNotEmpty).toList();
    if (parts.isEmpty) return '?';
    if (parts.length == 1) return parts.first.substring(0, 1).toUpperCase();
    return (parts.first.substring(0, 1) + parts.last.substring(0, 1))
        .toUpperCase();
  }

  Json toJson();

  static Person fromJson(Json j) => switch (j.str('type')) {
    'student' => Student.fromJson(j),
    'guardian' => Guardian.fromJson(j),
    _ => Staff.fromJson(j),
  };
}

final class Student extends Person {
  const Student({
    required super.id,
    required super.name,
    required super.email,
    required super.phone,
    required this.classId,
    required this.roll,
    required this.house,
    required this.guardianIds,
    required this.born,
    required this.bloodGroup,
    this.allergies = const [],
    this.routeId,
    this.stopId,
    this.joinedOn,
    this.movedOn,
    super.leftOn,
  }) : super(role: Role.student);

  final String classId;
  final int roll;
  final House house;
  final List<String> guardianIds;
  final DateTime born;
  final String bloodGroup;
  final List<String> allergies;

  /// Bus route and stop, when the student rides the school bus.
  final String? routeId;
  final String? stopId;

  /// Set for a student who joined after the term had begun.
  final DateTime? joinedOn;

  /// When they last changed class.
  final DateTime? movedOn;

  /// When they came to the class they are in now, unless that was before the
  /// term.
  DateTime? get inClassSince => movedOn ?? joinedOn;

  Student copyWith({
    String? name,
    String? email,
    String? phone,
    String? classId,
    int? roll,
    House? house,
    List<String>? guardianIds,
    List<String>? allergies,
    DateTime? movedOn,
    DateTime? Function()? leftOn,
  }) => Student(
    id: id,
    name: name ?? this.name,
    email: email ?? this.email,
    phone: phone ?? this.phone,
    classId: classId ?? this.classId,
    roll: roll ?? this.roll,
    house: house ?? this.house,
    guardianIds: guardianIds ?? this.guardianIds,
    born: born,
    bloodGroup: bloodGroup,
    allergies: allergies ?? this.allergies,
    routeId: routeId,
    stopId: stopId,
    joinedOn: joinedOn,
    movedOn: movedOn ?? this.movedOn,
    leftOn: leftOn == null ? this.leftOn : leftOn(),
  );

  @override
  Json toJson() => {
    'type': 'student',
    'id': id,
    'name': name,
    'email': email,
    'phone': phone,
    'classId': classId,
    'roll': roll,
    'house': house.name,
    'guardianIds': guardianIds,
    'born': born.toIso8601String(),
    'bloodGroup': bloodGroup,
    'allergies': allergies,
    'routeId': routeId,
    'stopId': stopId,
    'joinedOn': joinedOn?.toIso8601String(),
    'movedOn': movedOn?.toIso8601String(),
    'leftOn': leftOn?.toIso8601String(),
  };

  factory Student.fromJson(Json j) => Student(
    id: j.str('id'),
    name: j.str('name'),
    email: j.str('email'),
    phone: j.str('phone'),
    classId: j.str('classId'),
    roll: j.integer('roll'),
    house: House.values.byName(j.str('house')),
    guardianIds: j.strings('guardianIds'),
    born: j.date('born'),
    bloodGroup: j.str('bloodGroup'),
    allergies: j.strings('allergies'),
    routeId: j.strOr('routeId'),
    stopId: j.strOr('stopId'),
    joinedOn: j.dateOr('joinedOn'),
    movedOn: j.dateOr('movedOn'),
    leftOn: j.dateOr('leftOn'),
  );
}

final class Guardian extends Person {
  const Guardian({
    required super.id,
    required super.name,
    required super.email,
    required super.phone,
    required this.childIds,
    this.relation = 'Parent',
    super.leftOn,
  }) : super(role: Role.parent);

  final List<String> childIds;
  final String relation;

  Guardian copyWith({
    String? name,
    String? email,
    String? phone,
    List<String>? childIds,
    DateTime? Function()? leftOn,
  }) => Guardian(
    id: id,
    name: name ?? this.name,
    email: email ?? this.email,
    phone: phone ?? this.phone,
    childIds: childIds ?? this.childIds,
    relation: relation,
    leftOn: leftOn == null ? this.leftOn : leftOn(),
  );

  @override
  Json toJson() => {
    'type': 'guardian',
    'id': id,
    'name': name,
    'email': email,
    'phone': phone,
    'childIds': childIds,
    'relation': relation,
    'leftOn': leftOn?.toIso8601String(),
  };

  factory Guardian.fromJson(Json j) => Guardian(
    id: j.str('id'),
    name: j.str('name'),
    email: j.str('email'),
    phone: j.str('phone'),
    childIds: j.strings('childIds'),
    relation: j.str('relation'),
    leftOn: j.dateOr('leftOn'),
  );
}

final class Staff extends Person {
  const Staff({
    required super.id,
    required super.role,
    required super.name,
    required super.email,
    required super.phone,
    required this.honorific,
    required this.title,
    required this.joined,
    required this.monthlyPay,
    this.subjectIds = const [],
    super.leftOn,
  });

  /// "Mr", "Ms", "Dr" and so on; empty when the person prefers none.
  final String honorific;

  /// Job title, e.g. "Science teacher".
  final String title;
  final DateTime joined;

  /// Gross monthly pay in minor units (cents).
  final int monthlyPay;
  final List<String> subjectIds;

  @override
  String get displayName => honorific.isEmpty ? name : '$honorific $lastName';

  Staff copyWith({
    String? name,
    String? email,
    String? phone,
    String? title,
    List<String>? subjectIds,
    int? monthlyPay,
    DateTime? Function()? leftOn,
  }) => Staff(
    id: id,
    role: role,
    name: name ?? this.name,
    email: email ?? this.email,
    phone: phone ?? this.phone,
    honorific: honorific,
    title: title ?? this.title,
    joined: joined,
    monthlyPay: monthlyPay ?? this.monthlyPay,
    subjectIds: subjectIds ?? this.subjectIds,
    leftOn: leftOn == null ? this.leftOn : leftOn(),
  );

  @override
  Json toJson() => {
    'type': 'staff',
    'id': id,
    'role': role.name,
    'name': name,
    'email': email,
    'phone': phone,
    'honorific': honorific,
    'title': title,
    'joined': joined.toIso8601String(),
    'monthlyPay': monthlyPay,
    'subjectIds': subjectIds,
    'leftOn': leftOn?.toIso8601String(),
  };

  factory Staff.fromJson(Json j) => Staff(
    id: j.str('id'),
    role: Role.values.byName(j.str('role')),
    name: j.str('name'),
    email: j.str('email'),
    phone: j.str('phone'),
    honorific: j.str('honorific'),
    title: j.str('title'),
    joined: j.date('joined'),
    monthlyPay: j.integer('monthlyPay'),
    subjectIds: j.strings('subjectIds'),
    leftOn: j.dateOr('leftOn'),
  );
}

/// School-wide facts an administrator can edit.
final class SchoolInfo {
  const SchoolInfo({
    required this.name,
    required this.motto,
    required this.address,
    required this.phone,
    required this.email,
    required this.currency,
    required this.term,
  });

  final String name;
  final String motto;
  final String address;
  final String phone;
  final String email;

  /// Currency symbol shown before amounts.
  final String currency;
  final String term;

  SchoolInfo copyWith({
    String? name,
    String? motto,
    String? address,
    String? phone,
    String? email,
    String? currency,
    String? term,
  }) => SchoolInfo(
    name: name ?? this.name,
    motto: motto ?? this.motto,
    address: address ?? this.address,
    phone: phone ?? this.phone,
    email: email ?? this.email,
    currency: currency ?? this.currency,
    term: term ?? this.term,
  );

  Json toJson() => {
    'name': name,
    'motto': motto,
    'address': address,
    'phone': phone,
    'email': email,
    'currency': currency,
    'term': term,
  };

  factory SchoolInfo.fromJson(Json j) => SchoolInfo(
    name: j.str('name'),
    motto: j.str('motto'),
    address: j.str('address'),
    phone: j.str('phone'),
    email: j.str('email'),
    currency: j.str('currency'),
    term: j.str('term'),
  );
}
