import 'json.dart';

final class SchoolClass {
  const SchoolClass({
    required this.id,
    required this.grade,
    required this.section,
    required this.room,
    required this.homeroomTeacherId,
    this.ledBefore,
    this.ledSince,
  });

  /// Short id that doubles as the label, e.g. `8B`.
  final String id;
  final int grade;
  final String section;
  final String room;
  final String homeroomTeacherId;

  /// Who had the class before, and the day it went to someone else.
  final String? ledBefore;
  final DateTime? ledSince;

  String get label => 'Grade $grade$section';

  /// Changes made on one day count as one: [ledBefore] stays whoever had the
  /// class that morning.
  SchoolClass handTo(String teacherId, DateTime day) => SchoolClass(
    id: id,
    grade: grade,
    section: section,
    room: room,
    homeroomTeacherId: teacherId,
    ledBefore: ledSince == day ? ledBefore : homeroomTeacherId,
    ledSince: day,
  );

  Json toJson() => {
    'id': id,
    'grade': grade,
    'section': section,
    'room': room,
    'homeroomTeacherId': homeroomTeacherId,
    'ledBefore': ledBefore,
    'ledSince': ledSince?.toIso8601String(),
  };

  factory SchoolClass.fromJson(Json j) => SchoolClass(
    id: j.str('id'),
    grade: j.integer('grade'),
    section: j.str('section'),
    room: j.str('room'),
    homeroomTeacherId: j.str('homeroomTeacherId'),
    ledBefore: j.strOr('ledBefore'),
    ledSince: j.dateOr('ledSince'),
  );
}

/// A subject. Its colour and icon live in the theme (`SubjectStyle.of(id)`).
final class Subject {
  const Subject(this.id, this.name);
  final String id;
  final String name;
}

enum PeriodKind { assembly, lesson, recess, lunch }

/// One block of the bell schedule. Times are minutes after midnight.
final class Period {
  const Period({
    required this.label,
    required this.kind,
    required this.start,
    required this.end,
    this.slot,
  });

  final String label;
  final PeriodKind kind;
  final int start;
  final int end;

  /// 1-based lesson number; null for assembly and breaks.
  final int? slot;

  int get minutes => end - start;
  bool contains(int minuteOfDay) => minuteOfDay >= start && minuteOfDay < end;
}

/// One weekly timetable entry.
final class Lesson {
  const Lesson({
    required this.classId,
    required this.weekday,
    required this.slot,
    required this.subjectId,
    required this.teacherId,
    required this.room,
  });

  final String classId;

  /// `DateTime.monday` to `DateTime.friday`.
  final int weekday;

  /// 1-based lesson slot in the bell schedule.
  final int slot;
  final String subjectId;
  final String teacherId;
  final String room;

  String get key => '$classId-$weekday-$slot';

  Lesson copyWith({String? subjectId, String? teacherId, String? room}) =>
      Lesson(
        classId: classId,
        weekday: weekday,
        slot: slot,
        subjectId: subjectId ?? this.subjectId,
        teacherId: teacherId ?? this.teacherId,
        room: room ?? this.room,
      );

  Json toJson() => {
    'classId': classId,
    'weekday': weekday,
    'slot': slot,
    'subjectId': subjectId,
    'teacherId': teacherId,
    'room': room,
  };

  factory Lesson.fromJson(Json j) => Lesson(
    classId: j.str('classId'),
    weekday: j.integer('weekday'),
    slot: j.integer('slot'),
    subjectId: j.str('subjectId'),
    teacherId: j.str('teacherId'),
    room: j.str('room'),
  );
}

/// A lesson that needs, or has, a stand-in teacher on one date.
final class Cover {
  const Cover({
    required this.id,
    required this.date,
    required this.classId,
    required this.slot,
    required this.absentTeacherId,
    this.coverTeacherId,
    this.returnsTo,
    this.batch,
    this.note = '',
  });

  final String id;
  final DateTime date;
  final String classId;
  final int slot;
  final String absentTeacherId;
  final String? coverTeacherId;

  /// Who had it until they turned out to be away or busy then. It is theirs
  /// again if they can take it after all, as long as nobody else has it.
  final String? returnsTo;

  /// What it was given away in. Lessons given at once share the news of it.
  final String? batch;
  final String note;

  bool get isAssigned => coverTeacherId != null;

  Cover assign(String? teacherId, {String? batch}) =>
      _with(teacherId, batch, teacherId == returnsTo ? null : returnsTo);

  /// Takes it from a stand-in who cannot take it after all.
  Cover release() => _with(null, null, coverTeacherId);

  Cover _with(String? coverTeacherId, String? batch, String? returnsTo) =>
      Cover(
        id: id,
        date: date,
        classId: classId,
        slot: slot,
        absentTeacherId: absentTeacherId,
        coverTeacherId: coverTeacherId,
        returnsTo: returnsTo,
        batch: batch,
        note: note,
      );

  Json toJson() => {
    'id': id,
    'date': date.toIso8601String(),
    'classId': classId,
    'slot': slot,
    'absentTeacherId': absentTeacherId,
    'coverTeacherId': coverTeacherId,
    'returnsTo': returnsTo,
    'batch': batch,
    'note': note,
  };

  factory Cover.fromJson(Json j) => Cover(
    id: j.str('id'),
    date: j.date('date'),
    classId: j.str('classId'),
    slot: j.integer('slot'),
    absentTeacherId: j.str('absentTeacherId'),
    coverTeacherId: j.strOr('coverTeacherId'),
    returnsTo: j.strOr('returnsTo'),
    batch: j.strOr('batch'),
    note: j.str('note'),
  );
}

enum AttendanceMark { present, late, absent, excused }

/// One class register for one day.
final class Register {
  const Register({
    required this.classId,
    required this.date,
    required this.marks,
    required this.takenBy,
    required this.takenAt,
  });

  final String classId;
  final DateTime date;

  /// Student id to mark.
  final Map<String, AttendanceMark> marks;
  final String takenBy;
  final DateTime takenAt;

  int count(AttendanceMark mark) => marks.values.where((m) => m == mark).length;

  Register withMarks(Map<String, AttendanceMark> marks) => Register(
    classId: classId,
    date: date,
    marks: Map.unmodifiable(marks),
    takenBy: takenBy,
    takenAt: takenAt,
  );

  Json toJson() => {
    'classId': classId,
    'date': date.toIso8601String(),
    'marks': {for (final e in marks.entries) e.key: e.value.name},
    'takenBy': takenBy,
    'takenAt': takenAt.toIso8601String(),
  };

  factory Register.fromJson(Json j) => Register(
    classId: j.str('classId'),
    date: j.date('date'),
    marks: {
      for (final e in j.object('marks').entries)
        e.key: AttendanceMark.values.byName(e.value! as String),
    },
    takenBy: j.str('takenBy'),
    takenAt: j.date('takenAt'),
  );
}

final class Homework {
  const Homework({
    required this.id,
    required this.classId,
    required this.subjectId,
    required this.teacherId,
    required this.title,
    required this.brief,
    required this.setOn,
    required this.dueOn,
    this.points = 20,
    this.minutes = 30,
  });

  final String id;
  final String classId;
  final String subjectId;

  /// Who set it. They may have left since: `HomeworkStore.teacherOf` says who
  /// has it now.
  final String teacherId;
  final String title;
  final String brief;
  final DateTime setOn;
  final DateTime dueOn;

  /// Maximum score.
  final int points;

  /// Rough effort, shown to students planning their evening.
  final int minutes;

  Homework copyWith({
    String? title,
    String? brief,
    DateTime? dueOn,
    int? points,
    int? minutes,
  }) => Homework(
    id: id,
    classId: classId,
    subjectId: subjectId,
    teacherId: teacherId,
    title: title ?? this.title,
    brief: brief ?? this.brief,
    setOn: setOn,
    dueOn: dueOn ?? this.dueOn,
    points: points ?? this.points,
    minutes: minutes ?? this.minutes,
  );

  Json toJson() => {
    'id': id,
    'classId': classId,
    'subjectId': subjectId,
    'teacherId': teacherId,
    'title': title,
    'brief': brief,
    'setOn': setOn.toIso8601String(),
    'dueOn': dueOn.toIso8601String(),
    'points': points,
    'minutes': minutes,
  };

  factory Homework.fromJson(Json j) => Homework(
    id: j.str('id'),
    classId: j.str('classId'),
    subjectId: j.str('subjectId'),
    teacherId: j.str('teacherId'),
    title: j.str('title'),
    brief: j.str('brief'),
    setOn: j.date('setOn'),
    dueOn: j.date('dueOn'),
    points: j.integer('points'),
    minutes: j.integer('minutes'),
  );
}

/// One red-pen stroke. Points are x, y pairs as fractions of the page width,
/// so a stroke drawn on a tablet lands in the same place on a phone.
final class PenStroke {
  const PenStroke(this.points);
  final List<double> points;

  int get length => points.length ~/ 2;

  Json toJson() => {
    'p': [for (final v in points) double.parse(v.toStringAsFixed(4))],
  };

  factory PenStroke.fromJson(Json j) => PenStroke([
    for (final v in (j['p'] as List<Object?>?) ?? const [])
      (v! as num).toDouble(),
  ]);
}

/// A photo of work done on paper.
final class WorkPhoto {
  const WorkPhoto(this.data, {this.shape});

  /// The picture, as base64-encoded JPEG or PNG bytes.
  final String data;

  /// Width over height, which decides how large it lies on the page. Null for a
  /// photo that was kept before this was.
  final double? shape;
}

enum SubmissionState { draft, submitted, returned }

final class Submission {
  const Submission({
    required this.homeworkId,
    required this.studentId,
    required this.text,
    required this.state,
    this.submittedAt,
    this.returnedAt,
    this.score,
    this.comment = '',
    this.strokes = const [],
    this.markedBy,
    this.photo,
  });

  final String homeworkId;
  final String studentId;
  final String text;
  final SubmissionState state;
  final DateTime? submittedAt;
  final DateTime? returnedAt;
  final double? score;

  /// The teacher's written comment.
  final String comment;

  /// Red-pen marks drawn over the page, replayed for the student.
  final List<PenStroke> strokes;

  /// Who marked it. Null when that was whoever set the homework.
  final String? markedBy;

  final WorkPhoto? photo;

  String get id => '$homeworkId/$studentId';

  /// Whether it came in after the homework was due.
  bool isLate(Homework homework) =>
      submittedAt?.isAfter(homework.dueOn) ?? false;

  Submission copyWith({
    String? text,
    SubmissionState? state,
    DateTime? submittedAt,
    DateTime? returnedAt,
    double? score,
    String? comment,
    List<PenStroke>? strokes,
    String? markedBy,
    WorkPhoto? photo,
    bool clearPhoto = false,
  }) => Submission(
    homeworkId: homeworkId,
    studentId: studentId,
    text: text ?? this.text,
    state: state ?? this.state,
    submittedAt: submittedAt ?? this.submittedAt,
    returnedAt: returnedAt ?? this.returnedAt,
    score: score ?? this.score,
    comment: comment ?? this.comment,
    strokes: strokes ?? this.strokes,
    markedBy: markedBy ?? this.markedBy,
    photo: clearPhoto ? null : photo ?? this.photo,
  );

  Json toJson() => {
    'homeworkId': homeworkId,
    'studentId': studentId,
    'text': text,
    'state': state.name,
    'submittedAt': submittedAt?.toIso8601String(),
    'returnedAt': returnedAt?.toIso8601String(),
    'score': score,
    'comment': comment,
    'strokes': [for (final s in strokes) s.toJson()],
    'markedBy': markedBy,
    'photo': photo?.data,
    'photoShape': photo?.shape,
  };

  factory Submission.fromJson(Json j) => Submission(
    homeworkId: j.str('homeworkId'),
    studentId: j.str('studentId'),
    text: j.str('text'),
    state: SubmissionState.values.byName(j.str('state')),
    submittedAt: j.dateOr('submittedAt'),
    returnedAt: j.dateOr('returnedAt'),
    score: j.realOr('score'),
    comment: j.str('comment'),
    strokes: j.list('strokes', PenStroke.fromJson),
    markedBy: j.strOr('markedBy'),
    photo: switch (j.strOr('photo')) {
      final data? => WorkPhoto(data, shape: j.realOr('photoShape')),
      _ => null,
    },
  );
}

/// A named exam sitting, such as "Term 1 exams".
final class Exam {
  const Exam({
    required this.id,
    required this.name,
    required this.startsOn,
    required this.endsOn,
    this.published = false,
  });

  final String id;
  final String name;
  final DateTime startsOn;
  final DateTime endsOn;

  /// True once results are visible to students and parents.
  final bool published;

  Exam copyWith({DateTime? startsOn, DateTime? endsOn, bool? published}) =>
      Exam(
        id: id,
        name: name,
        startsOn: startsOn ?? this.startsOn,
        endsOn: endsOn ?? this.endsOn,
        published: published ?? this.published,
      );

  Json toJson() => {
    'id': id,
    'name': name,
    'startsOn': startsOn.toIso8601String(),
    'endsOn': endsOn.toIso8601String(),
    'published': published,
  };

  factory Exam.fromJson(Json j) => Exam(
    id: j.str('id'),
    name: j.str('name'),
    startsOn: j.date('startsOn'),
    endsOn: j.date('endsOn'),
    published: j.flag('published'),
  );
}

/// One paper of an exam for one class.
final class ExamPaper {
  const ExamPaper({
    required this.id,
    required this.examId,
    required this.classId,
    required this.subjectId,
    required this.startsAt,
    required this.minutes,
    required this.room,
    required this.topics,
    this.maxMarks = 100,
  });

  final String id;
  final String examId;
  final String classId;
  final String subjectId;
  final DateTime startsAt;
  final int minutes;
  final String room;
  final List<String> topics;
  final int maxMarks;

  /// The same paper at another time.
  ExamPaper at(DateTime startsAt, {required int minutes}) => ExamPaper(
    id: id,
    examId: examId,
    classId: classId,
    subjectId: subjectId,
    startsAt: startsAt,
    minutes: minutes,
    room: room,
    topics: topics,
    maxMarks: maxMarks,
  );

  Json toJson() => {
    'id': id,
    'examId': examId,
    'classId': classId,
    'subjectId': subjectId,
    'startsAt': startsAt.toIso8601String(),
    'minutes': minutes,
    'room': room,
    'topics': topics,
    'maxMarks': maxMarks,
  };

  factory ExamPaper.fromJson(Json j) => ExamPaper(
    id: j.str('id'),
    examId: j.str('examId'),
    classId: j.str('classId'),
    subjectId: j.str('subjectId'),
    startsAt: j.date('startsAt'),
    minutes: j.integer('minutes'),
    room: j.str('room'),
    topics: j.strings('topics'),
    maxMarks: j.integer('maxMarks'),
  );
}

/// One subject line on a report card. Computed, never stored.
final class ReportLine {
  const ReportLine({
    required this.paper,
    required this.score,
    required this.classAverage,
    required this.rank,
    required this.outOf,
  });

  final ExamPaper paper;
  final double score;
  final double classAverage;
  final int rank;
  final int outOf;

  double get percent => score / paper.maxMarks * 100;
  String get grade => gradeFor(percent);
}

/// The school's grading scale.
String gradeFor(double percent) => switch (percent) {
  >= 90 => 'A+',
  >= 80 => 'A',
  >= 70 => 'B',
  >= 60 => 'C',
  >= 50 => 'D',
  _ => 'E',
};
