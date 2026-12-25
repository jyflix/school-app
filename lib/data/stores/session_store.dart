import '../models/models.dart';
import 'directory_store.dart';
import 'store.dart';

enum Appearance { system, light, dark }

/// Who is signed in on this device, and how they like the app to behave.
class SessionStore extends SchoolStore {
  SessionStore(super.clock, {required this.directory});

  final DirectoryStore directory;

  /// Every demo account shares this password. A real build replaces
  /// [signIn] with a call to the school's identity provider.
  static const demoPassword = 'sundial';

  String? _personId;
  String? _childId;
  Appearance _appearance = Appearance.system;
  bool _reduceMotion = false;
  bool _haptics = true;
  bool _changedDemo = false;
  bool _knowsSun = false;

  /// Whether someone is signed in who still belongs to the school.
  bool get isSignedIn => directory.find(_personId)?.active ?? false;

  /// The signed-in person. Only read this below the sign-in screen, and never in
  /// a `select`, which runs once more while they are signing out.
  Person get me => directory.person(_personId!);
  Role get role => me.role;

  Appearance get appearance => _appearance;
  bool get reduceMotion => _reduceMotion;
  bool get haptics => _haptics;

  /// True once anyone has changed demo data on this device.
  bool get changedDemo => _changedDemo;

  /// True once someone has dragged the sun, so the hint can stop.
  bool get knowsSun => _knowsSun;

  /// The student whose data the current screen should show: a student sees
  /// themselves, a parent sees the child they picked.
  Student get focusStudent => switch (me) {
    Student s => directory.student(s.id),
    Guardian g => _childOf(g),
    Staff _ => directory.students.first,
  };

  Student _childOf(Guardian g) {
    final children = directory.childrenOnRecord(g.id);
    return children.where((c) => c.id == _childId).firstOrNull ??
        children.first;
  }

  /// Finds the account for an email and password, or says what is wrong.
  ({Person? person, String? problem}) check(String email, String password) {
    final match = directory.people
        .where(
          (p) =>
              p.active && p.email.toLowerCase() == email.trim().toLowerCase(),
        )
        .firstOrNull;
    if (match == null) {
      return (person: null, problem: 'No account uses that email');
    }
    if (password != demoPassword) {
      return (person: null, problem: 'That password is not right');
    }
    return (person: match, problem: null);
  }

  /// Signs in. Returns what went wrong, or null.
  String? signIn(String email, String password) {
    final result = check(email, password);
    if (result.person case final person?) signInAs(person.id);
    return result.problem;
  }

  void signInAs(String personId) => commit(() {
    _personId = personId;
    _childId = null;
  });

  void signOut() => commit(() => _personId = null);

  void pickChild(String childId) => commit(() => _childId = childId);

  void setAppearance(Appearance value) => commit(() => _appearance = value);
  void setReduceMotion({required bool on}) => commit(() => _reduceMotion = on);
  void setHaptics({required bool on}) => commit(() => _haptics = on);

  void setRealTime({required bool on}) => commit(() => clock.useRealTime = on);

  void learnSun() => commit(() => _knowsSun = true);

  void noteChange() => _changedDemo = true;

  @override
  String get key => 'session';

  @override
  Json toJson() => {
    'personId': _personId,
    'childId': _childId,
    'appearance': _appearance.name,
    'reduceMotion': _reduceMotion,
    'haptics': _haptics,
    'realTime': clock.useRealTime,
    'changedDemo': _changedDemo,
    'knowsSun': _knowsSun,
  };

  @override
  void restore(Json json) => commit(() {
    _personId = json.strOr('personId');
    _childId = json.strOr('childId');
    _appearance = Appearance.values.byName(json.str('appearance'));
    _reduceMotion = json.flag('reduceMotion');
    _haptics = json.flag('haptics');
    _changedDemo = json.flag('changedDemo');
    _knowsSun = json.flag('knowsSun');
    clock.useRealTime = json.flag('realTime');
  });
}
