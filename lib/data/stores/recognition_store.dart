import '../models/models.dart';
import 'attendance_store.dart';
import 'community_store.dart';
import 'directory_store.dart';
import 'exam_store.dart';
import 'homework_store.dart';
import 'inbox_store.dart';
import 'learning_store.dart';
import 'library_store.dart';
import 'store.dart';

/// A goal a student is working towards. Progress is worked out live from what
/// they have done elsewhere in the app, so badges can never drift from the data.
final class Award {
  const Award({
    required this.id,
    required this.name,
    required this.how,
    required this.goal,
    required this.current,
  });

  final String id;
  final String name;

  /// How to earn it, as an instruction.
  final String how;
  final int goal;
  final int current;

  bool get earned => current >= goal;
  double get progress => goal == 0 ? 0 : (current / goal).clamp(0, 1);
}

/// Merit points, the house race and badges.
class RecognitionStore extends SchoolStore {
  RecognitionStore(
    super.clock, {
    required this.directory,
    required this.inbox,
    required this.attendance,
    required this.homework,
    required this.exams,
    required this.learning,
    required this.library,
    required this.community,
    required List<Merit> merits,
    required this._housePoints,
  }) : _merits = [...merits];

  final DirectoryStore directory;
  final InboxStore inbox;
  final AttendanceStore attendance;
  final HomeworkStore homework;
  final ExamStore exams;
  final LearningStore learning;
  final LibraryStore library;
  final CommunityStore community;

  static const reasons = <String, int>{
    'Helped a classmate': 5,
    'Great question': 3,
    'Outstanding effort': 5,
    'Teamwork': 4,
    'Kindness': 5,
    'Creative thinking': 4,
    'Most improved': 6,
    'Needs a reminder': -2,
  };

  List<Merit> _merits;

  /// Points each house brought into this term.
  Map<House, int> _housePoints;

  /// Newest first.
  List<Merit> meritsFor(String studentId) =>
      _merits.where((m) => m.studentId == studentId).toList()
        ..sort((a, b) => b.at.compareTo(a.at));

  List<Merit> givenBy(String staffId) =>
      _merits.where((m) => m.givenBy == staffId).toList()
        ..sort((a, b) => b.at.compareTo(a.at));

  int pointsOf(String studentId) =>
      meritsFor(studentId).fold(0, (sum, m) => sum + m.points);

  int housePoints(House house) {
    var total = _housePoints[house] ?? 0;
    for (final m in _merits) {
      final s = directory.find(m.studentId);
      if (s is Student && s.house == house) total += m.points;
    }
    return total;
  }

  /// Houses from first place to last.
  List<({House house, int points})> get houseRace =>
      [for (final h in House.values) (house: h, points: housePoints(h))]
        ..sort((a, b) => b.points.compareTo(a.points));

  /// Students with the most merit points, best first.
  List<({Student student, int points})> leaders({
    String? classId,
    int take = 10,
  }) {
    final pool = classId == null
        ? directory.students
        : directory.studentsIn(classId);
    final all = [for (final s in pool) (student: s, points: pointsOf(s.id))]
      ..sort((a, b) => b.points.compareTo(a.points));
    return all.where((e) => e.points > 0).take(take).toList();
  }

  void award({
    required String studentId,
    required String givenBy,
    required int points,
    required String reason,
  }) {
    final m = Merit(
      id: newId('mer'),
      studentId: studentId,
      givenBy: givenBy,
      points: points,
      reason: reason,
      at: now,
    );
    commit(() => _merits = [m, ..._merits]);
    final s = directory.student(studentId);
    final from = directory.nameOf(givenBy);
    final up = points > 0;
    void tell(Iterable<String> people, String title, String body) =>
        inbox.notify(
          people,
          kind: AlertKind.merit,
          title: title,
          body: body,
          link: 'achievements:$studentId',
          about: m.id,
        );
    tell(
      [studentId],
      up ? '+$points for you' : 'A reminder for you',
      up
          ? '$reason, from $from.'
          : '$from took off ${points.abs()} merit '
                '${points == -1 ? 'point' : 'points'}.',
    );
    tell(
      s.guardianIds,
      up ? '+$points for ${s.firstName}' : 'A note about ${s.firstName}',
      '$reason, from $from.',
    );
  }

  /// Takes a merit away again, and the news of it.
  void undoAward(String meritId) {
    commit(() => _merits = _merits.where((m) => m.id != meritId).toList());
    inbox.withdraw(meritId);
  }

  /// Every badge with a student's progress. Earned badges first.
  List<Award> badgesFor(String studentId) {
    final handedIn = homework
        .forStudent(studentId)
        .map((h) => (h, homework.submission(h.id, studentId)))
        .where((e) => e.$2?.submittedAt != null)
        .toList();
    final onTime = handedIn
        .where((e) => !e.$2!.submittedAt!.isAfter(e.$1.dueOn))
        .length;
    final fullMarks = handedIn
        .where((e) => e.$2!.state == SubmissionState.returned)
        .where((e) => (e.$2!.score ?? 0) >= e.$1.points)
        .length;
    final attempts = learning.attemptsBy(studentId);
    final perfect = attempts
        .where((a) => a.correct == learning.quiz(a.quizId).questions.length)
        .length;
    final bestSubject = exams.published
        .expand((e) => exams.report(studentId, e.id))
        .fold(0.0, (top, l) => l.percent > top ? l.percent : top);
    final kind = meritsFor(studentId)
        .where(
          (m) => m.reason == 'Kindness' || m.reason == 'Helped a classmate',
        )
        .length;
    final badges = [
      Award(
        id: 'sunrise',
        name: 'Early light',
        how: 'Be on time 10 school days in a row',
        goal: 10,
        current: attendance.streak(studentId),
      ),
      Award(
        id: 'steady',
        name: 'Steady hand',
        how: 'Hand in 5 pieces of homework on time',
        goal: 5,
        current: onTime,
      ),
      Award(
        id: 'fullmarks',
        name: 'Full marks',
        how: 'Get everything right on one homework',
        goal: 1,
        current: fullMarks,
      ),
      Award(
        id: 'quiz',
        name: 'Quick mind',
        how: 'Finish 3 quizzes',
        goal: 3,
        // Trying one again is good practice, but not another quiz.
        current: {for (final a in attempts) a.quizId}.length,
      ),
      Award(
        id: 'perfect',
        name: 'Clean sweep',
        how: 'Answer every question in a quiz correctly',
        goal: 1,
        current: perfect,
      ),
      Award(
        id: 'focus',
        name: 'Deep work',
        how: 'Focus for 2 hours in total',
        goal: 120,
        current: learning.focusMinutes(studentId),
      ),
      Award(
        id: 'reader',
        name: 'Page turner',
        how: 'Borrow 5 library books',
        goal: 5,
        current: library.loansOf(studentId).length,
      ),
      Award(
        id: 'kind',
        name: 'Good neighbour',
        how: 'Be thanked for kindness 3 times',
        goal: 3,
        current: kind,
      ),
      Award(
        id: 'club',
        name: 'Joiner',
        how: 'Join 2 clubs',
        goal: 2,
        current: community.clubsOf(studentId).length,
      ),
      Award(
        id: 'curious',
        name: 'Curious',
        how: 'Ask a teacher 3 questions',
        goal: 3,
        current: learning.doubts(studentId: studentId).length,
      ),
      Award(
        id: 'highnoon',
        name: 'High noon',
        how: 'Score 90% or more in an exam',
        goal: 90,
        current: bestSubject.floor(),
      ),
      Award(
        id: 'hundred',
        name: 'Bright spark',
        how: 'Collect 50 merit points',
        goal: 50,
        current: pointsOf(studentId).clamp(0, 1 << 30),
      ),
    ];
    return badges..sort((a, b) {
      if (a.earned != b.earned) return a.earned ? -1 : 1;
      return b.progress.compareTo(a.progress);
    });
  }

  @override
  String get key => 'recognition';

  @override
  Json toJson() => {
    'merits': [for (final m in _merits) m.toJson()],
    'housePoints': {for (final e in _housePoints.entries) e.key.name: e.value},
  };

  @override
  void restore(Json json) => commit(() {
    _merits = json.list('merits', Merit.fromJson);
    _housePoints = {
      for (final e in json.object('housePoints').entries)
        House.values.byName(e.key): (e.value! as num).toInt(),
    };
  });
}
