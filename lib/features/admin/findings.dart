import '../../core/core.dart';
import '../../data/data.dart';
import 'week_owner.dart';

/// The answer to a question about the school: a word or two, how good that is,
/// and a sentence that backs it up. All of it is worked out from the data, so
/// the words always match the picture.
typedef Finding = ({String answer, Tone tone, String detail});

typedef Week = ({DateTime monday, double rate});
typedef ClassResult = ({String classId, double average, String weakest});
typedef FeeMonth = ({DateTime month, int billed, int paid});
typedef TeachingLoad = ({Staff teacher, int lessons});

/// Share of students in school for each week with a register, oldest first.
List<Week> weeksInSchool(AttendanceStore attendance, {int take = 12}) {
  final weeks = <DateTime, ({int came, int all})>{};
  for (final day in attendance.schoolDays()) {
    final marks = attendance.onDate(day);
    if (marks.days == 0) continue;
    final monday = schoolWeek(day).first;
    final so = weeks[monday] ?? (came: 0, all: 0);
    weeks[monday] = (
      came: so.came + marks.present + marks.late,
      all: so.all + marks.days,
    );
  }
  return _last([
    for (final MapEntry(key: monday, value: w) in weeks.entries)
      (monday: monday, rate: w.came / w.all),
  ], take);
}

Finding attendanceFinding(List<Week> weeks, DateTime today) {
  if (weeks.isEmpty) {
    return _tooEarly('No registers have been taken this term.');
  }
  final last = weeks.last;
  final now = (last.rate * 100).round();
  final current = sameDay(last.monday, schoolWeek(today).first);
  final when = current ? 'have been in this week' : 'were in last week';
  final before = weeks.length > 1
      ? (weeks[weeks.length - 2].rate * 100).round()
      : now;
  final than = current ? 'last week' : 'the week before';
  return (
    answer: now >= 95
        ? 'Yes'
        : now >= 90
        ? 'Mostly'
        : 'Too few',
    tone: now >= 95
        ? Tone.good
        : now >= 90
        ? Tone.warn
        : Tone.bad,
    detail:
        '$now% $when${weeks.length < 2
            ? ''
            : now == before
            ? ', the same as $than'
            : now > before
            ? ', up from $before% $than'
            : ', down from $before% $than'}.',
  );
}

/// Class averages for one exam, lowest first, with each class's weakest
/// subject.
List<ClassResult> classResults(ExamStore exams, String examId) => [
  for (final c in exams.directory.classes)
    if (exams.classOverall(c.id, examId) case final average when average > 0)
      (
        classId: c.id,
        average: average,
        weakest: subjectResults(exams, examId, c.id).first.name,
      ),
]..sort((a, b) => a.average.compareTo(b.average));

/// How one class did in each subject, lowest first.
List<({String name, double average})> subjectResults(
  ExamStore exams,
  String examId,
  String classId,
) => [
  for (final paper in exams.papers(examId: examId, classId: classId))
    if (exams.marksFor(paper.id).isNotEmpty)
      (
        name: DirectoryStore.subject(paper.subjectId).name,
        average: exams.average(paper.id) / paper.maxMarks * 100,
      ),
]..sort((a, b) => a.average.compareTo(b.average));

Finding classFinding(List<ClassResult> classes) {
  if (classes.isEmpty) return _tooEarly('No results have been published yet.');
  final low = classes.first, high = classes.last;
  final school =
      classes.fold(0.0, (sum, c) => sum + c.average) / classes.length;
  // Struggling means failing, or well behind everyone else.
  final behind = [
    for (final c in classes)
      if (c.average < 60 || school - c.average >= 8) c,
  ];
  if (behind.isNotEmpty) {
    return (
      answer: Fmt.list([for (final c in behind) c.classId]),
      tone: Tone.warn,
      detail:
          'The school averages ${school.round()}%, and ${low.classId} is at '
          '${low.average.round()}%.',
    );
  }
  final gap = (high.average - low.average).round();
  return (
    answer: 'None',
    tone: Tone.good,
    detail: gap == 0
        ? 'Every class is at about ${low.average.round()}%.'
        : '${low.classId} is lowest, only ${Fmt.count(gap, 'point')} below '
              '${high.classId}.',
  );
}

/// The overall average of each grade in each published exam.
Map<int, List<double?>> gradeResults(ExamStore exams, List<Exam> published) {
  final grades = {for (final c in exams.directory.classes) c.grade}.toList()
    ..sort();
  double? of(int grade, Exam exam) {
    final scores = [
      for (final c in exams.directory.classes)
        if (c.grade == grade)
          if (exams.classOverall(c.id, exam.id) case final v when v > 0) v,
    ];
    return scores.isEmpty
        ? null
        : scores.reduce((a, b) => a + b) / scores.length;
  }

  return {
    for (final g in grades) g: [for (final e in published) of(g, e)],
  };
}

Finding resultsFinding(Map<int, List<double?>> grades, List<Exam> published) {
  if (published.length < 2) {
    return _tooEarly('It takes two published exams to compare.');
  }
  final change = <int, double>{
    for (final MapEntry(key: grade, value: scores) in grades.entries)
      if ((scores.first, scores.last) case (final a?, final b?)) grade: b - a,
  };
  if (change.isEmpty) return _tooEarly('No grade has sat two exams yet.');
  String names(Iterable<int> of) => of.length == 1
      ? 'Grade ${of.single}'
      : 'Grades ${Fmt.list([for (final g in of) '$g'])}';
  // Less than half a point is noise.
  final up = change.keys.where((g) => change[g]! >= .5);
  final down = change.keys.where((g) => change[g]! <= -.5);
  final since = 'since the ${published.first.name.toLowerCase()}';
  if (up.length == change.length) {
    final best = change.keys.reduce((a, b) => change[a]! >= change[b]! ? a : b);
    return (
      answer: 'Yes',
      tone: Tone.good,
      detail:
          'Every grade is up $since, Grade $best the most, by '
          '${change[best]!.toStringAsFixed(1)} points.',
    );
  }
  if (down.length == change.length) {
    return (
      answer: 'No',
      tone: Tone.bad,
      detail: 'Every grade is down $since.',
    );
  }
  if (up.isEmpty && down.isEmpty) {
    return (
      answer: 'About the same',
      tone: Tone.plain,
      detail: 'No grade has moved by half a point $since.',
    );
  }
  String moved(Iterable<int> of, String way) =>
      '${names(of)} ${of.length == 1 ? 'is' : 'are'} $way';
  return (
    answer: 'In part',
    tone: Tone.warn,
    detail:
        '${[if (up.isNotEmpty) moved(up, 'up'), if (down.isNotEmpty) moved(down, 'down')].join(' and ')} $since.',
  );
}

/// What was billed in each month, and how much of that has been paid since.
List<FeeMonth> feesByMonth(FinanceStore finance, {int take = 6}) {
  final months = <DateTime, ({int billed, int paid})>{};
  for (final i in finance.invoices()) {
    final month = DateTime(i.issuedOn.year, i.issuedOn.month);
    final so = months[month] ?? (billed: 0, paid: 0);
    months[month] = (
      billed: so.billed + i.total,
      paid: so.paid + i.total - i.balance,
    );
  }
  return _last(
    [
      for (final MapEntry(key: month, value: m) in months.entries)
        (month: month, billed: m.billed, paid: m.paid),
    ]..sort((a, b) => a.month.compareTo(b.month)),
    take,
  );
}

/// Fees billed since [termStart], as the fees page and the money report count
/// them.
Finding feesFinding(FinanceStore finance, DateTime termStart, Fmt fmt) {
  final (:billed, :paid) = finance.billedSince(termStart);
  if (billed == 0) return _tooEarly('Nothing has been billed this term.');
  final owed = billed - paid;
  if (owed == 0) {
    return (
      answer: 'Yes',
      tone: Tone.good,
      detail: 'Everything that was billed this term has been paid.',
    );
  }
  final share = paid / billed;
  final late = finance.overdue.length;
  return (
    answer: share >= .95
        ? 'Yes'
        : share >= .75
        ? 'Mostly'
        : 'Slowly',
    tone: share >= .95
        ? Tone.good
        : share >= .75
        ? Tone.warn
        : Tone.bad,
    detail:
        '${Fmt.percent(share)} of what was billed this term is paid. '
        '${fmt.money(owed)} is still to come, and '
        '${late == 0 ? 'no bill is' : Fmt.count(late, 'bill is', 'bills are')} '
        'overdue.',
  );
}

/// Lessons a week for everyone who teaches, busiest first.
List<TeachingLoad> teachingWeek(
  DirectoryStore directory,
  TimetableStore timetable,
) =>
    [
      for (final t in teachersWithLessons(directory, timetable))
        (teacher: t, lessons: lessonsAWeek(timetable, t.id)),
    ]..sort((a, b) {
      final most = b.lessons - a.lessons;
      return most != 0
          ? most
          : a.teacher.lastName.compareTo(b.teacher.lastName);
    });

Finding teachingFinding(List<TeachingLoad> week) {
  if (week.isEmpty) return _tooEarly('Nobody has lessons in the timetable.');
  const slots = TimetableStore.slots * 5;
  final most = week.first.lessons, least = week.last.lessons;
  if (most == least) {
    return (
      answer: Fmt.count(most, 'lesson'),
      tone: Tone.plain,
      detail: 'Everyone teaches the same number out of $slots a week.',
    );
  }
  final busiest = [
    for (final w in week)
      if (w.lessons == most) w.teacher.displayName,
  ];
  return (
    answer: '$least to $most lessons',
    tone: Tone.plain,
    detail:
        '${busiest.length > 2 ? '${busiest.first} and ${busiest.length - 1} others teach' : '${Fmt.list(busiest)} ${busiest.length == 1 ? 'teaches' : 'teach'}'} '
        'the most, out of $slots a week.',
  );
}

Finding _tooEarly(String detail) =>
    (answer: 'Too early to say', tone: Tone.plain, detail: detail);

List<T> _last<T>(List<T> all, int take) =>
    all.sublist(all.length > take ? all.length - take : 0);
