import 'dart:math' as math;

import '../hash.dart';
import '../models/models.dart';
import 'seed_people.dart';

// Homework --------------------------------------------------------------------

/// Pen strokes a teacher might leave: ticks, an underline and a ring.
///
/// Lines of writing are counted from 1. Places along a line are fractions of
/// the page's width.
abstract final class RedPen {
  /// What the letters on a line stand on.
  static double _foot(int line) => .1185 + (line - 1) / 12;

  static PenStroke tick(int line, double x, [double size = .06]) {
    final y = _foot(line);
    return PenStroke([
      x,
      y - size * .46,
      x + size * .18,
      y - size * .24,
      x + size * .34,
      y,
      x + size * .52,
      y - size * .34,
      x + size * .76,
      y - size * .76,
      x + size,
      y - size * 1.12,
    ]);
  }

  /// A tick in front of a line, where it is never in the way of the words.
  static PenStroke margin(int line) => tick(line, .008, .054);

  static PenStroke underline(int line, double from, double to) => PenStroke([
    for (var i = 0; i <= 14; i++) ...[
      from + (to - from) * i / 14,
      _foot(line) + .017 + math.sin(i * 1.1) * .003 + i * .0003,
    ],
  ]);

  /// Runs through the gaps beside the words, and squarer than an oval so that
  /// it does not cut off the first and last letter.
  static PenStroke ring(int line, double from, double to) {
    double wide(double v) => v.sign * math.pow(v.abs(), .6);
    return PenStroke([
      for (var i = 0; i <= 32; i++) ...[
        (from + to) / 2 +
            ((to - from) / 2 + .0055) * wide(math.cos(-2.2 + i / 32 * 6.7)),
        _foot(line) -
            .011 +
            .043 * wide(math.sin(-2.2 + i / 32 * 6.7)) * (1 + i * .005),
      ],
    ]);
  }
}

({List<Homework> homework, List<Submission> submissions}) demoHomework(
  DateTime now,
  List<Student> students,
) {
  final today = dayOf(now);
  DateTime at(int days, int hour, [int minute = 0]) {
    final d = addDays(today, days);
    return DateTime(d.year, d.month, d.day, hour, minute);
  }

  /// [days] school days from today, at a time.
  DateTime school(int days, int hour, [int minute = 0]) {
    var d = today;
    final step = days < 0 ? -1 : 1;
    for (var left = days.abs(); left > 0;) {
      d = addDays(d, step);
      if (isSchoolDay(d)) left--;
    }
    return DateTime(d.year, d.month, d.day, hour, minute);
  }

  final homework = <Homework>[
    // Grade 8B, where Maya is.
    Homework(
      id: 'hw-8b-math',
      classId: '8B',
      subjectId: 'math',
      teacherId: Cast.petrov,
      title: 'Ratio word problems',
      brief:
          'Questions 1 to 8 on page 64. Show each step, and write the final '
          'answer as a full sentence.',
      setOn: school(-2, 12),
      dueOn: at(0, 17),
      minutes: 25,
    ),
    Homework(
      id: 'hw-8b-lab',
      classId: '8B',
      subjectId: 'science',
      teacherId: Cast.okafor,
      title: 'Photosynthesis lab write-up',
      brief:
          'Write up the pondweed experiment: your question, method, results '
          'and one thing you would change. Half a page is plenty.',
      setOn: school(-2, 10, 50),
      dueOn: school(1, 8, 20),
      minutes: 35,
    ),
    Homework(
      id: 'hw-8b-eng',
      classId: '8B',
      subjectId: 'english',
      teacherId: Cast.whitlock,
      title: 'A scene that turns on one line',
      brief:
          'Write a short scene where a single line of dialogue changes '
          'everything. 200 to 300 words.',
      setOn: school(-1, 13),
      dueOn: school(3, 8, 20),
      minutes: 45,
    ),
    Homework(
      id: 'hw-8b-his',
      classId: '8B',
      subjectId: 'history',
      teacherId: Cast.solberg,
      title: 'Why Britain, why then?',
      brief:
          'Pick the two causes of the Industrial Revolution you find most '
          'convincing and defend them in a paragraph each.',
      setOn: school(-1, 14),
      dueOn: school(5, 8, 20),
      minutes: 40,
    ),
    Homework(
      id: 'hw-8b-spa',
      classId: '8B',
      subjectId: 'spanish',
      teacherId: Cast.moreno,
      title: 'Mi fin de semana',
      brief:
          'Write about last weekend in the past tense. Aim for 100 words and '
          'use at least five different verbs.',
      setOn: school(-4, 9),
      dueOn: school(-1, 15),
      minutes: 30,
    ),
    Homework(
      id: 'hw-8b-web',
      classId: '8B',
      subjectId: 'science',
      teacherId: Cast.okafor,
      title: 'Food web of a rock pool',
      brief:
          'Describe a rock pool food web with at least six living things, and '
          'explain what happens if one of them disappears.',
      setOn: school(-8, 10, 50),
      dueOn: school(-5, 8, 20),
      minutes: 30,
    ),
    Homework(
      id: 'hw-8b-geo',
      classId: '8B',
      subjectId: 'geography',
      teacherId: Cast.costa,
      title: 'Read a contour map',
      brief:
          'Use the map sheet to answer all ten questions about height, slope '
          'and direction.',
      setOn: school(-7, 11),
      dueOn: school(-4, 15),
      points: 10,
      minutes: 20,
    ),
    Homework(
      id: 'hw-8b-com',
      classId: '8B',
      subjectId: 'computing',
      teacherId: Cast.zhang,
      title: 'Loop the loop',
      brief:
          'Write a loop that prints the 7 times table, then change it so the '
          'user picks the number.',
      setOn: school(-9, 9),
      dueOn: school(-6, 15),
      points: 10,
      minutes: 20,
    ),
    // Mr Okafor's other classes, so there is a real pile to mark.
    Homework(
      id: 'hw-8a-matter',
      classId: '8A',
      subjectId: 'science',
      teacherId: Cast.okafor,
      title: 'States of matter in your kitchen',
      brief:
          'Find one change of state at home. Explain what the particles are '
          'doing before and after.',
      setOn: school(-4, 9),
      dueOn: school(-1, 15),
      minutes: 25,
    ),
    Homework(
      id: 'hw-7a-circuits',
      classId: '7A',
      subjectId: 'science',
      teacherId: Cast.okafor,
      title: 'Break a circuit on purpose',
      brief:
          'List three ways to stop a bulb lighting, and say which is easiest '
          'to find and why.',
      setOn: school(-3, 11),
      dueOn: at(0, 18),
      points: 10,
      minutes: 20,
    ),
    Homework(
      id: 'hw-7b-cells',
      classId: '7B',
      subjectId: 'science',
      teacherId: Cast.okafor,
      title: 'Onion cells under the microscope',
      brief:
          'Describe what you saw at each magnification and label the parts '
          'you could make out.',
      setOn: school(-1, 9),
      dueOn: school(2, 8, 20),
      minutes: 30,
    ),
    // Grade 5A, where Leo is.
    Homework(
      id: 'hw-5a-frac',
      classId: '5A',
      subjectId: 'math',
      teacherId: Cast.alvarez,
      title: 'Fractions on a number line',
      brief:
          'Place all twelve fractions on the number line, then circle the '
          'pairs that are equal.',
      setOn: school(-1, 11),
      dueOn: school(1, 8, 20),
      points: 12,
      minutes: 20,
    ),
    Homework(
      id: 'hw-5a-street',
      classId: '5A',
      subjectId: 'english',
      teacherId: Cast.haddad,
      title: 'Describe your street',
      brief:
          'Use your senses. What would someone hear, smell and see if they '
          'walked down your street at breakfast time?',
      setOn: school(-2, 14),
      dueOn: school(2, 8, 20),
      minutes: 25,
    ),
    Homework(
      id: 'hw-5a-bean',
      classId: '5A',
      subjectId: 'science',
      teacherId: Cast.diallo,
      title: 'Bean diary, week two',
      brief:
          'Measure your bean each day and write one sentence about what '
          'changed.',
      setOn: school(-6, 9),
      dueOn: school(-1, 15),
      points: 10,
      minutes: 10,
    ),
    Homework(
      id: 'hw-5a-spell',
      classId: '5A',
      subjectId: 'english',
      teacherId: Cast.haddad,
      title: 'Spelling set 12',
      brief: 'Learn the ten words, then use each one in a sentence.',
      setOn: school(-8, 14),
      dueOn: school(-5, 8, 20),
      points: 10,
      minutes: 15,
    ),
    // One each for the remaining classes, so school-wide numbers are honest.
    Homework(
      id: 'hw-5b-frac',
      classId: '5B',
      subjectId: 'math',
      teacherId: Cast.alvarez,
      title: 'Fractions on a number line',
      brief:
          'Place all twelve fractions on the number line, then circle the '
          'pairs that are equal.',
      setOn: school(-1, 11),
      dueOn: school(1, 8, 20),
      points: 12,
      minutes: 20,
    ),
    Homework(
      id: 'hw-6a-poem',
      classId: '6A',
      subjectId: 'english',
      teacherId: Cast.haddad,
      title: 'A poem in ten lines',
      brief: 'Write about weather without naming it.',
      setOn: school(-3, 10),
      dueOn: school(1, 8, 20),
      minutes: 25,
    ),
    Homework(
      id: 'hw-6b-maps',
      classId: '6B',
      subjectId: 'geography',
      teacherId: Cast.costa,
      title: 'Map your way to school',
      brief: 'Draw your route with a key, a scale and a north arrow.',
      setOn: school(-2, 10),
      dueOn: school(3, 8, 20),
      minutes: 30,
    ),
  ];

  final submissions = <Submission>[
    Submission(
      homeworkId: 'hw-8b-lab',
      studentId: Cast.maya,
      state: SubmissionState.draft,
      text:
          'Question: does pondweed make more bubbles when the lamp is closer?\n'
          'Method: we put pondweed in a beaker of water, moved the lamp to 10, '
          '20 and 30 cm, and counted bubbles for one minute each time.',
    ),
    Submission(
      homeworkId: 'hw-8b-spa',
      studentId: Cast.maya,
      state: SubmissionState.submitted,
      submittedAt: school(-1, 14, 52),
      text:
          'El sábado fui al mercado con mi madre y mi hermano. Compramos fruta '
          'y pan. Por la tarde jugué al baloncesto con mis amigos y después '
          'vimos una película. El domingo mi abuela preparó una paella enorme. '
          'Comimos mucho y hablamos hasta la noche.',
    ),
    Submission(
      homeworkId: 'hw-8b-web',
      studentId: Cast.maya,
      state: SubmissionState.returned,
      submittedAt: school(-6, 18, 10),
      returnedAt: school(-1, 16, 5),
      score: 18,
      comment:
          'Lovely chain of reasoning about the limpets. Next time name the '
          'producer first, then build up.',
      text:
          'In a rock pool the seaweed and tiny algae make their own food from '
          'sunlight. Limpets and winkles graze on the algae. Crabs eat the '
          'winkles, and blennies eat small crabs. A gull can take the crabs and '
          'the blennies. If the limpets disappeared, the algae would spread over '
          'the rocks, and the crabs would have to eat more winkles instead.',
      strokes: [
        RedPen.margin(2),
        RedPen.underline(2, .094, .492),
        RedPen.margin(4),
        RedPen.ring(6, .327, .579),
        RedPen.tick(8, .765, .054),
      ],
    ),
    Submission(
      homeworkId: 'hw-8b-geo',
      studentId: Cast.maya,
      state: SubmissionState.returned,
      submittedAt: school(-4, 14, 20),
      returnedAt: school(-3, 15, 30),
      score: 8,
      comment: 'Look at 4 and 7 again. Close lines mean steep, not high.',
      text:
          '1. 240 m   2. North-east\n3. The west side   4. 1.5 km\n'
          '5. A valley   6. 120 m\n7. High ground   8. The church\n'
          '9. Downhill   10. About 25 minutes',
      strokes: [
        RedPen.tick(1, .8),
        RedPen.ring(2, .495, .621),
        RedPen.tick(3, .8),
        RedPen.ring(4, .138, .379),
        RedPen.tick(5, .8),
      ],
    ),
    Submission(
      homeworkId: 'hw-8b-com',
      studentId: Cast.maya,
      state: SubmissionState.returned,
      submittedAt: school(-7, 17),
      returnedAt: school(-5, 12),
      score: 10,
      comment: 'Runs first time, and tidy too.',
      text:
          'number = int(input("Which table? "))\n'
          'for i in range(1, 13):\n'
          '    print(i, "x", number, "=", i * number)',
      strokes: [RedPen.underline(2, .23, .452), RedPen.tick(3, .85, .08)],
    ),
    Submission(
      homeworkId: 'hw-5a-bean',
      studentId: Cast.leo,
      state: SubmissionState.submitted,
      submittedAt: school(-1, 8, 5),
      text:
          'Monday 4 cm. It has two leaves.\nTuesday 5 cm. It leans to the '
          'window.\nWednesday 7 cm!! It grew the most.\nThursday 8 cm. I turned '
          'the pot round.\nFriday 8 and a half cm. It is leaning back again.',
    ),
    Submission(
      homeworkId: 'hw-5a-spell',
      studentId: Cast.leo,
      state: SubmissionState.returned,
      submittedAt: school(-5, 8, 2),
      returnedAt: school(-4, 15),
      score: 9,
      comment: 'So close! Remember: necessary has one collar and two sleeves.',
      text:
          'It is neccessary to feed the cat.\nMy knee has a bruise.\n'
          'The library is quiet.\nWe had a picnic on the island.\n'
          'I will definitely be there.',
      strokes: [
        RedPen.ring(1, .183, .399),
        for (var line = 2; line <= 5; line++) RedPen.tick(line, .76),
      ],
    ),
  ];

  // Classmates' work, written in a few voices so a marking pile feels real.
  const voices = <String, List<String>>{
    'hw-8b-lab': [
      'My question was whether light changes how fast pondweed makes oxygen. At '
          '10 cm I counted 41 bubbles, at 20 cm 22 and at 30 cm 9. Closer light '
          'means more bubbles, so more photosynthesis. I would use a syringe '
          'next time because some bubbles were bigger than others.',
      'We counted bubbles from pondweed at three distances. The closest lamp '
          'gave the most. One trial went wrong because the lamp warmed the '
          'water, so heat might have helped as well as light. I would put a '
          'glass tank of water between them.',
      'Results: 10 cm 38 bubbles, 20 cm 20 bubbles, 30 cm 11 bubbles. This '
          'shows plants need light to make food. I would repeat each distance '
          'three times and take an average.',
    ],
    'hw-8a-matter': [
      'Butter in a warm pan. Before, the particles are packed close and only '
          'shake on the spot. After, they have enough energy to slide past each '
          'other, so it runs. The butter is still butter.',
      'The bathroom mirror after a shower. Water vapour hits the cold glass, '
          'the particles slow down and come together into drops. That is '
          'condensation, and it gives heat to the mirror.',
      'Ice lollies. They melt from the outside in because the outside touches '
          'warm air first. The particles inside stay fixed for longer.',
      'I boiled the kettle. The bubbles are not air, they are water turning '
          'into gas. The steam you can see is tiny drops, the real gas is '
          'invisible near the spout.',
    ],
    'hw-7a-circuits': [
      '1. Take out the battery. 2. Unclip one wire. 3. Unscrew the bulb. The '
          'battery is easiest to find because you can just look. A broken wire '
          'inside the plastic would be hardest.',
      'Open the switch, use a flat battery, or put a pencil eraser in the gap. '
          'The eraser is an insulator so no current gets through. The switch is '
          'easiest to spot.',
      'I turned one cell the wrong way round and the bulb went out. Then I '
          'loosened the bulb. Then I snipped the wire (with permission).',
    ],
    'hw-7b-cells': [
      'At x40 it looked like a brick wall. At x100 I could see a dark dot in '
          'most bricks, which is the nucleus. At x400 the cell walls looked '
          'double because two cells touch.',
      'The cells are long boxes in rows. I labelled the cell wall, the nucleus '
          'and the cytoplasm. I could not see chloroplasts because onions grow '
          'underground and are not green.',
    ],
    'hw-5a-bean': [
      'My bean is 6 cm now. It has a hairy stem.',
      'Mine did not grow on Tuesday because I forgot to water it.',
    ],
    'hw-8b-spa': [
      'El sábado visité a mis primos. Jugamos al fútbol y comimos pizza.',
      'El domingo dormí mucho y ayudé a mi padre en el jardín.',
    ],
  };
  const comments = [
    'Clear and well organised.',
    'Good detail. Keep explaining the why.',
    'Nice work. Watch your units.',
    'You are nearly there. Come and see me about the last part.',
  ];

  for (final h in homework) {
    final lines = voices[h.id];
    final classmates = students.where((s) => s.classId == h.classId);
    final span = math.max(1, daysBetween(h.setOn, h.dueOn));
    final elapsed = (daysBetween(h.setOn, now) / span).clamp(0.0, 1.0);
    for (final s in classmates) {
      if (s.id == Cast.maya || s.id == Cast.leo) continue;
      final keen = stableUnit('${s.id}#${h.id}');
      if (keen > .12 + elapsed * .8) continue;
      // Finished before the deadline, and never in the future.
      final latest = now.isBefore(h.dueOn) ? now : h.dueOn;
      final window = latest.difference(h.setOn).inMinutes - 30;
      if (window <= 0) continue;
      final submittedAt = _awake(
        h.setOn.add(
          Duration(minutes: 20 + (window * (.25 + keen * .75)).floor()),
        ),
        after: h.setOn,
        unit: keen,
      );
      final pastDue = daysBetween(h.dueOn, now);
      final marked = pastDue > 2;
      final score = (h.points * (.62 + stableUnit('${h.id}~${s.id}') * .38))
          .roundToDouble();
      submissions.add(
        Submission(
          homeworkId: h.id,
          studentId: s.id,
          text: lines == null
              ? 'All questions answered on the sheet.'
              : lines[stableHash('${s.id}${h.id}') % lines.length],
          state: marked ? SubmissionState.returned : SubmissionState.submitted,
          submittedAt: submittedAt,
          returnedAt: marked ? addDays(h.dueOn, 2) : null,
          score: marked ? score : null,
          comment: marked
              ? comments[stableHash('${h.id}-${s.id}') % comments.length]
              : '',
          strokes: marked ? [RedPen.margin(1)] : const [],
        ),
      );
    }
  }
  return (homework: homework, submissions: submissions);
}

/// Moves a moment in the night back to the evening before it.
DateTime _awake(DateTime t, {required DateTime after, required double unit}) {
  if (t.hour >= 7 && t.hour < 22) return t;
  final day = t.hour < 7 ? addDays(t, -1) : t;
  final evening = DateTime(
    day.year,
    day.month,
    day.day,
    16,
    (unit * 330).floor(),
  );
  return evening.isAfter(after)
      ? evening
      : after.add(Duration(minutes: 20 + (unit * 40).floor()));
}

// Exams -----------------------------------------------------------------------

const _examSubjects = [
  'math',
  'english',
  'science',
  'history',
  'geography',
  'spanish',
  'computing',
];

/// Maya's and Leo's marks tell a story: Spanish recovering, computing strong,
/// history the one to watch. One mark for each exam up to Unit test 2.
const _story = <String, Map<String, List<double>>>{
  Cast.maya: {
    'math': [76, 81, 86, 89],
    'english': [84, 83, 88, 86],
    'science': [87, 90, 93, 94],
    'history': [78, 74, 71, 75],
    'geography': [79, 82, 84, 82],
    'spanish': [61, 68, 77, 81],
    'computing': [90, 92, 95, 97],
  },
  Cast.leo: {
    'math': [88, 90, 91, 93],
    'english': [69, 72, 75, 78],
    'science': [85, 86, 90, 88],
    'history': [73, 76, 74, 77],
    'geography': [80, 78, 83, 85],
    'spanish': [71, 75, 79, 76],
    'computing': [82, 88, 87, 91],
  },
};

({
  List<Exam> exams,
  List<ExamPaper> papers,
  Map<String, Map<String, double>> marks,
})
demoExams(DateTime now, List<Student> students) {
  final today = dayOf(now);
  DateTime monday(int weeks) {
    final d = addDays(today, weeks * 7);
    return addDays(d, DateTime.monday - d.weekday);
  }

  final exams = <Exam>[
    Exam(
      id: 'ex-base',
      name: 'Baseline test',
      startsOn: monday(-13),
      endsOn: addDays(monday(-13), 4),
      published: true,
    ),
    Exam(
      id: 'ex-unit1',
      name: 'Unit test 1',
      startsOn: monday(-9),
      endsOn: addDays(monday(-9), 4),
      published: true,
    ),
    Exam(
      id: 'ex-mid',
      name: 'Mid-term exams',
      startsOn: monday(-5),
      endsOn: addDays(monday(-5), 8),
      published: true,
    ),
    Exam(
      id: 'ex-unit2',
      name: 'Unit test 2',
      startsOn: monday(-1),
      endsOn: addDays(monday(-1), 4),
    ),
    Exam(
      id: 'ex-final',
      name: 'Final exams',
      startsOn: monday(2),
      endsOn: addDays(monday(2), 8),
    ),
  ];

  final syllabus = demoUnits();
  final papers = <ExamPaper>[];
  final marks = <String, Map<String, double>>{};
  for (final (examIndex, exam) in exams.indexed) {
    // Everything starts on a Monday. Exams take a day each, over two weeks. A
    // test week has only five days, so its last two papers follow another.
    final testWeek = daysBetween(exam.startsOn, exam.endsOn) < 7;
    for (final (i, subject) in _examSubjects.indexed) {
      final second = testWeek && i > 4;
      final date = addDays(
        exam.startsOn,
        i < 5
            ? i
            : second
            ? i - 2
            : i + 2,
      );
      for (final c in demoClasses) {
        final id = '${exam.id}-${c.id}-$subject';
        papers.add(
          ExamPaper(
            id: id,
            examId: exam.id,
            classId: c.id,
            subjectId: subject,
            startsAt: DateTime(
              date.year,
              date.month,
              date.day,
              second ? 11 : 9,
            ),
            minutes: testWeek ? 45 : 90,
            room: c.room,
            // What the class has got to on its Syllabus page.
            topics: [
              for (final u in syllabus)
                if (u.classId == c.id &&
                    u.subjectId == subject &&
                    u.doneTopics > 0)
                  u.title,
            ],
          ),
        );
        if (examIndex > 3) continue;
        // Unit test 2 is still being marked: some papers are done, Mr Okafor's
        // 8B paper is half done, the rest have not been started.
        final roster = students.where((s) => s.classId == c.id).toList()
          ..sort((a, b) => a.roll.compareTo(b.roll));
        if (exam.id == 'ex-unit2') {
          final started = subject != 'science' && stableUnit('$id?') < .8;
          if (!started && id != 'ex-unit2-8B-science') continue;
        }
        final take = id == 'ex-unit2-8B-science'
            ? roster.where((s) => s.roll <= 11 && s.id != Cast.maya)
            : roster;
        marks[id] = {
          for (final s in take) s.id: _mark(s.id, subject, examIndex),
        };
      }
    }
  }
  return (exams: exams, papers: papers, marks: marks);
}

double _mark(String studentId, String subject, int exam) {
  final story = _story[studentId]?[subject];
  if (story != null) return story[exam];
  final ability = 52 + stableUnit('able/$studentId') * 40;
  final flair = (stableUnit('$studentId+$subject') - .5) * 18;
  final trend = (stableUnit('trend/$studentId') - .4) * 3.2 * exam;
  final luck = (stableUnit('$studentId/$subject/$exam') - .5) * 9;
  return (ability + flair + trend + luck).clamp(28, 99).roundToDouble();
}

// Quizzes ---------------------------------------------------------------------

List<Quiz> demoQuizzes(DateTime now) {
  DateTime ago(int days) =>
      addDays(dayOf(now), -days).add(const Duration(hours: 9));
  return [
    Quiz(
      id: 'qz-cells',
      title: 'Cells and energy',
      subjectId: 'science',
      classId: '8B',
      teacherId: Cast.okafor,
      openedOn: ago(1),
      questions: const [
        QuizQuestion(
          prompt: 'Which part of a plant cell captures light?',
          options: ['Nucleus', 'Chloroplast', 'Vacuole', 'Cell wall'],
          answer: 1,
          why: 'Chloroplasts hold chlorophyll, the green pigment that absorbs light.',
        ),
        QuizQuestion(
          prompt: 'Which gas do plants take in for photosynthesis?',
          options: ['Oxygen', 'Nitrogen', 'Carbon dioxide', 'Hydrogen'],
          answer: 2,
          why: 'It enters through tiny pores in the leaf called stomata.',
        ),
        QuizQuestion(
          prompt: 'Where does most aerobic respiration happen?',
          options: ['Mitochondria', 'Ribosomes', 'Nucleus', 'Cell wall'],
          answer: 0,
          why: 'Mitochondria release energy from glucose using oxygen.',
        ),
        QuizQuestion(
          prompt: 'What does the cell membrane do?',
          options: [
            'Makes proteins',
            'Controls what goes in and out',
            'Captures sunlight',
            'Holds the genes',
          ],
          answer: 1,
          why: 'Think of it as a gatekeeper around the cell.',
        ),
        QuizQuestion(
          prompt: 'Which of these do plant cells have but animal cells do not?',
          options: ['Cell wall', 'Nucleus', 'Cell membrane', 'Mitochondria'],
          answer: 0,
          why:
              'The cell wall is made of cellulose and keeps the plant upright.',
        ),
        QuizQuestion(
          prompt: 'Photosynthesis makes glucose and which gas?',
          options: ['Carbon dioxide', 'Oxygen', 'Methane', 'Helium'],
          answer: 1,
          why: 'Those are the bubbles you counted coming off the pondweed.',
        ),
      ],
    ),
    Quiz(
      id: 'qz-ratio',
      title: 'Ratio and percent',
      subjectId: 'math',
      classId: '8B',
      teacherId: Cast.petrov,
      openedOn: ago(4),
      questions: const [
        QuizQuestion(
          prompt: 'Simplify 18 : 24',
          options: ['2 : 3', '3 : 4', '4 : 5', '6 : 9'],
          answer: 1,
          why: 'Divide both sides by 6.',
        ),
        QuizQuestion(
          prompt: 'What is 15% of 80?',
          options: ['8', '10', '12', '15'],
          answer: 2,
          why: '10% is 8 and 5% is 4, so 15% is 12.',
        ),
        QuizQuestion(
          prompt: 'Share 45 in the ratio 2 : 3. What is the larger share?',
          options: ['18', '25', '27', '30'],
          answer: 2,
          why: 'There are 5 parts of 9, and three parts make 27.',
        ),
        QuizQuestion(
          prompt: 'A coat costs 40 and is 25% off. What do you pay?',
          options: ['10', '15', '30', '35'],
          answer: 2,
          why: '25% of 40 is 10, and 40 minus 10 is 30.',
        ),
        QuizQuestion(
          prompt: 'Which is the same as 0.6?',
          options: ['6%', '60%', '1/6', '3/6'],
          answer: 1,
          why: '0.6 is six tenths, or sixty hundredths.',
        ),
        QuizQuestion(
          prompt: '5 pens cost 4. What do 15 pens cost?',
          options: ['8', '10', '12', '20'],
          answer: 2,
          why: 'Three times as many pens cost three times as much.',
        ),
      ],
    ),
    Quiz(
      id: 'qz-rivers',
      title: 'Rivers, source to sea',
      subjectId: 'geography',
      classId: '8B',
      teacherId: Cast.costa,
      openedOn: ago(8),
      secondsPerQuestion: 25,
      questions: const [
        QuizQuestion(
          prompt: 'Where does a river begin?',
          options: ['Mouth', 'Source', 'Delta', 'Meander'],
          answer: 1,
          why: 'The source is often a spring, a lake or melting ice.',
        ),
        QuizQuestion(
          prompt: 'What is a meander?',
          options: [
            'A bend in a river',
            'A waterfall',
            'A flood wall',
            'A small boat',
          ],
          answer: 0,
          why: 'Meanders grow as water wears away the outside of the bend.',
        ),
        QuizQuestion(
          prompt: 'What is the area drained by a river called?',
          options: ['Floodplain', 'Estuary', 'Drainage basin', 'Canyon'],
          answer: 2,
          why: 'All the rain that falls there ends up in the same river.',
        ),
        QuizQuestion(
          prompt: 'What happens on the outside of a river bend?',
          options: [
            'Water slows and drops sediment',
            'Water speeds up and erodes the bank',
            'The river splits in two',
            'Nothing changes',
          ],
          answer: 1,
          why: 'Water there has further to go, so it flows faster.',
        ),
        QuizQuestion(
          prompt: 'Which landform can build up where a river meets the sea?',
          options: ['Delta', 'Glacier', 'Plateau', 'Volcano'],
          answer: 0,
          why: 'The river slows down and drops what it was carrying.',
        ),
      ],
    ),
    Quiz(
      id: 'qz-comida',
      title: 'Food words',
      subjectId: 'spanish',
      classId: '8B',
      teacherId: Cast.moreno,
      openedOn: ago(2),
      secondsPerQuestion: 20,
      questions: const [
        QuizQuestion(
          prompt: 'What is "la manzana"?',
          options: ['Orange', 'Apple', 'Bread', 'Lemon'],
          answer: 1,
          why: 'Orange is "la naranja". They sound close, so watch out.',
        ),
        QuizQuestion(
          prompt: 'How do you say "bread"?',
          options: ['el pan', 'el pez', 'la sal', 'el pie'],
          answer: 0,
          why: '"El pez" is a fish and "el pie" is a foot.',
        ),
        QuizQuestion(
          prompt: '"Tengo hambre" means...',
          options: ['I am tired', 'I am hungry', 'I am late', 'I am cold'],
          answer: 1,
          why: 'In Spanish you "have" hunger.',
        ),
        QuizQuestion(
          prompt: 'What is "el queso"?',
          options: ['Milk', 'Butter', 'Cheese', 'Egg'],
          answer: 2,
          why: 'Milk is "la leche" and an egg is "el huevo".',
        ),
        QuizQuestion(
          prompt: 'Choose the right word: ___ leche',
          options: ['el', 'la', 'los', 'las'],
          answer: 1,
          why: '"Leche" is feminine and there is only one.',
        ),
      ],
    ),
    Quiz(
      id: 'qz-5frac',
      title: 'Fractions warm-up',
      subjectId: 'math',
      classId: '5A',
      teacherId: Cast.alvarez,
      openedOn: ago(3),
      questions: const [
        QuizQuestion(
          prompt: 'Which fraction is equal to one half?',
          options: ['2/3', '3/6', '3/5', '1/3'],
          answer: 1,
          why: '3 is half of 6.',
        ),
        QuizQuestion(
          prompt: 'What is 1/4 + 2/4?',
          options: ['3/8', '3/4', '1/2', '2/4'],
          answer: 1,
          why: 'The quarters stay quarters. Just count them.',
        ),
        QuizQuestion(
          prompt: 'Which is bigger, 2/3 or 1/2?',
          options: ['2/3', '1/2', 'They are equal', 'You cannot tell'],
          answer: 0,
          why: 'In sixths, that is 4/6 against 3/6.',
        ),
        QuizQuestion(
          prompt: 'What is 3/10 as a decimal?',
          options: ['3.0', '0.03', '0.3', '0.13'],
          answer: 2,
          why: 'The first place after the point is tenths.',
        ),
        QuizQuestion(
          prompt: 'What is half of 3/4?',
          options: ['3/8', '3/2', '1/4', '6/4'],
          answer: 0,
          why: 'Cut each quarter in two and you get eighths.',
        ),
      ],
    ),
    Quiz(
      id: 'qz-5planets',
      title: 'Our solar system',
      subjectId: 'science',
      classId: '5A',
      teacherId: Cast.diallo,
      openedOn: ago(1),
      questions: const [
        QuizQuestion(
          prompt: 'Which planet is closest to the Sun?',
          options: ['Venus', 'Mercury', 'Earth', 'Mars'],
          answer: 1,
          why: 'Mercury goes round the Sun in just 88 days.',
        ),
        QuizQuestion(
          prompt: 'How long does Earth take to go around the Sun?',
          options: ['A day', 'A month', 'About 365 days', 'Ten years'],
          answer: 2,
          why: 'That trip is what we call a year.',
        ),
        QuizQuestion(
          prompt: 'What causes day and night?',
          options: [
            'Earth spinning',
            'The Moon hiding the Sun',
            'Clouds',
            'Earth going around the Sun',
          ],
          answer: 0,
          why: 'We turn to face the Sun, then away from it.',
        ),
        QuizQuestion(
          prompt: 'Which planet is the largest?',
          options: ['Saturn', 'Jupiter', 'Neptune', 'Earth'],
          answer: 1,
          why: 'More than a thousand Earths would fit inside it.',
        ),
        QuizQuestion(
          prompt: 'What is the Sun?',
          options: ['A planet', 'A moon', 'A star', 'A comet'],
          answer: 2,
          why: 'It looks bigger than other stars because it is so close.',
        ),
      ],
    ),
  ];
}

List<QuizAttempt> demoAttempts(
  DateTime now,
  List<Quiz> quizzes,
  List<Student> students,
) {
  final out = <QuizAttempt>[
    QuizAttempt(
      quizId: 'qz-rivers',
      studentId: Cast.maya,
      answers: const [1, 0, 2, 1, 0],
      correct: 5,
      finishedAt: addDays(now, -6),
    ),
    QuizAttempt(
      quizId: 'qz-ratio',
      studentId: Cast.maya,
      answers: const [1, 2, 0, 2, 1, 3],
      correct: 4,
      finishedAt: addDays(now, -2),
    ),
    QuizAttempt(
      quizId: 'qz-5frac',
      studentId: Cast.leo,
      answers: const [1, 1, 0, 2, 2],
      correct: 4,
      finishedAt: addDays(now, -1),
    ),
  ];
  for (final q in quizzes) {
    for (final s in students.where((s) => s.classId == q.classId)) {
      if (s.id == Cast.maya || s.id == Cast.leo) continue;
      if (stableUnit('take/${q.id}/${s.id}') > .62) continue;
      final skill = .45 + stableUnit('able/${s.id}') * .5;
      final answers = [
        for (final (i, question) in q.questions.indexed)
          stableUnit('${s.id}/${q.id}/$i') < skill
              ? question.answer
              : (question.answer + 1 + stableHash('$i${s.id}') % 3) %
                    question.options.length,
      ];
      var correct = 0;
      for (final (i, a) in answers.indexed) {
        if (a == q.questions[i].answer) correct++;
      }
      out.add(
        QuizAttempt(
          quizId: q.id,
          studentId: s.id,
          answers: answers,
          correct: correct,
          finishedAt: q.openedOn.add(
            Duration(
              minutes: 40 + (stableUnit('when/${s.id}${q.id}') * 500).floor(),
            ),
          ),
        ),
      );
    }
  }
  return out;
}

// Flashcards and notes --------------------------------------------------------

const demoDecks = <FlashDeck>[
  FlashDeck(
    id: 'dk-cells',
    title: 'Parts of a cell',
    subjectId: 'science',
    grade: 8,
    cards: [
      FlashCard('Nucleus', 'Holds the DNA and controls the cell'),
      FlashCard(
        'Cell membrane',
        'Lets some things in and out, and keeps others out',
      ),
      FlashCard('Cytoplasm', 'The jelly where most reactions happen'),
      FlashCard('Mitochondria', 'Release energy from glucose'),
      FlashCard('Chloroplast', 'Captures light to make food'),
      FlashCard('Cell wall', 'Stiff cellulose layer that supports plant cells'),
      FlashCard('Vacuole', 'Stores cell sap and keeps plant cells firm'),
      FlashCard('Ribosome', 'Builds proteins'),
    ],
  ),
  FlashDeck(
    id: 'dk-market',
    title: 'At the market',
    subjectId: 'spanish',
    grade: 8,
    cards: [
      FlashCard('la manzana', 'the apple'),
      FlashCard('la naranja', 'the orange'),
      FlashCard('el pan', 'the bread'),
      FlashCard('el queso', 'the cheese'),
      FlashCard('la leche', 'the milk'),
      FlashCard('los huevos', 'the eggs'),
      FlashCard('las verduras', 'the vegetables'),
      FlashCard('¿Cuánto cuesta?', 'How much does it cost?'),
      FlashCard('Quisiera...', 'I would like...'),
      FlashCard('la bolsa', 'the bag'),
    ],
  ),
  FlashDeck(
    id: 'dk-rivers',
    title: 'River words',
    subjectId: 'geography',
    grade: 8,
    cards: [
      FlashCard('Source', 'Where a river starts'),
      FlashCard('Tributary', 'A smaller river that joins a bigger one'),
      FlashCard('Confluence', 'The point where two rivers meet'),
      FlashCard('Meander', 'A bend in a river'),
      FlashCard('Floodplain', 'Flat land beside a river that can flood'),
      FlashCard('Mouth', 'Where a river meets the sea or a lake'),
      FlashCard('Erosion', 'Wearing away rock and soil'),
    ],
  ),
  FlashDeck(
    id: 'dk-percent',
    title: 'Percent shortcuts',
    subjectId: 'math',
    grade: 8,
    cards: [
      FlashCard('10% of a number', 'Divide by 10'),
      FlashCard('5% of a number', 'Find 10%, then halve it'),
      FlashCard('25% of a number', 'Divide by 4'),
      FlashCard('1% of a number', 'Divide by 100'),
      FlashCard('20% off', 'Multiply by 0.8'),
      FlashCard('A 15% rise', 'Multiply by 1.15'),
    ],
  ),
  FlashDeck(
    id: 'dk-planets',
    title: 'Planets in order',
    subjectId: 'science',
    grade: 5,
    cards: [
      FlashCard('1st from the Sun', 'Mercury'),
      FlashCard('2nd from the Sun', 'Venus'),
      FlashCard('3rd from the Sun', 'Earth'),
      FlashCard('4th from the Sun', 'Mars'),
      FlashCard('5th from the Sun', 'Jupiter'),
      FlashCard('6th from the Sun', 'Saturn'),
      FlashCard('7th from the Sun', 'Uranus'),
      FlashCard('8th from the Sun', 'Neptune'),
    ],
  ),
  FlashDeck(
    id: 'dk-tables',
    title: 'Tricky times tables',
    subjectId: 'math',
    grade: 5,
    cards: [
      FlashCard('7 × 6', '42'),
      FlashCard('7 × 7', '49'),
      FlashCard('7 × 8', '56'),
      FlashCard('8 × 6', '48'),
      FlashCard('8 × 8', '64'),
      FlashCard('8 × 9', '72'),
      FlashCard('9 × 7', '63'),
      FlashCard('9 × 6', '54'),
    ],
  ),
  FlashDeck(
    id: 'dk-homophones',
    title: 'Sound the same, mean different',
    subjectId: 'english',
    grade: 5,
    cards: [
      FlashCard(
        'their / there / they\u2019re',
        'belongs to them / in that place / they are',
      ),
      FlashCard('its / it\u2019s', 'belongs to it / it is'),
      FlashCard('your / you\u2019re', 'belongs to you / you are'),
      FlashCard('break / brake', 'to snap / to slow down'),
      FlashCard('hear / here', 'with your ears / in this place'),
      FlashCard('piece / peace', 'a bit of something / no fighting'),
    ],
  ),
];

const demoNotes = <StudyNote>[
  StudyNote(
    id: 'nt-photo',
    title: 'How plants make food',
    subjectId: 'science',
    grade: 8,
    minutes: 3,
    paragraphs: [
      'A leaf is a solar panel. Inside its cells sit chloroplasts, packed with a '
          'green pigment called chlorophyll that soaks up light.',
      'The plant uses that energy to join carbon dioxide from the air with water '
          'from the soil. The result is glucose, a sugar the plant can burn or '
          'build with, and oxygen, which drifts out through the leaf.',
      'Three things set the speed: light, carbon dioxide and temperature. '
          'Whichever is in shortest supply holds everything else back. That is '
          'the limiting factor.',
    ],
    keyPoints: [
      'Carbon dioxide + water, with light, gives glucose + oxygen',
      'Chlorophyll absorbs the light',
      'The scarcest ingredient is the limiting factor',
    ],
  ),
  StudyNote(
    id: 'nt-resp',
    title: 'Respiration is not breathing',
    subjectId: 'science',
    grade: 8,
    minutes: 2,
    paragraphs: [
      'Breathing moves air in and out of your lungs. Respiration is a chemical '
          'reaction inside your cells that releases energy from glucose.',
      'Plants respire too, all day and all night. In bright light they make more '
          'oxygen than they use, so it looks as if they only photosynthesise.',
    ],
    keyPoints: [
      'Respiration happens in every living cell',
      'Most of it happens in the mitochondria',
      'Glucose + oxygen gives carbon dioxide + water, and energy',
    ],
  ),
  StudyNote(
    id: 'nt-ratio',
    title: 'Ratios in plain words',
    subjectId: 'math',
    grade: 8,
    minutes: 3,
    paragraphs: [
      'A ratio compares parts. Squash mixed 1 : 4 means one part squash for every '
          'four parts water, whatever size a part is.',
      'To share an amount in a ratio, add the parts, divide to find one part, '
          'then multiply back up. To share 45 in the ratio 2 : 3, there are five '
          'parts of 9, so the shares are 18 and 27.',
      'Always check by adding the shares. If they do not make the total, '
          'something slipped.',
    ],
    keyPoints: [
      'Add the parts, find one part, multiply up',
      'Simplify by dividing both sides by the same number',
      'Check that the shares add to the total',
    ],
  ),
  StudyNote(
    id: 'nt-indrev',
    title: 'Why the Industrial Revolution began in Britain',
    subjectId: 'history',
    grade: 8,
    minutes: 4,
    paragraphs: [
      'Historians argue about this one, which is what makes it interesting. Most '
          'answers mix several causes rather than picking one.',
      'Britain had coal close to the surface and near water, so fuel was cheap to '
          'move. Wages were high, which made machines that saved labour worth '
          'buying. Trade, including trade built on slavery and empire, brought in '
          'money and raw cotton.',
      'Banks lent, patents protected inventors, and canals tied it together. Take '
          'any one of these away and the story changes.',
    ],
    keyPoints: [
      'Cheap coal and high wages made machines pay',
      'Trade and empire supplied money and materials',
      'Look for how causes connect, not just a list',
    ],
  ),
  StudyNote(
    id: 'nt-show',
    title: 'Show, then tell a little',
    subjectId: 'english',
    grade: 8,
    minutes: 2,
    paragraphs: [
      '"Tom was nervous" tells us. "Tom read the same line four times" shows us, '
          'and lets the reader work it out.',
      'You cannot show everything, or the story never moves. Show the moments '
          'that matter and tell your way between them.',
    ],
    keyPoints: [
      'Use actions and details in place of feeling words',
      'Slow down for the important moments',
    ],
  ),
  StudyNote(
    id: 'nt-rivers',
    title: 'How rivers shape the land',
    subjectId: 'geography',
    grade: 8,
    minutes: 3,
    paragraphs: [
      'High in the hills a river cuts down, carving a steep V-shaped valley. '
          'Lower down it swings from side to side and widens the valley floor.',
      'On the outside of each bend the water is fast and wears the bank away. On '
          'the inside it is slow and drops sand and gravel. Over time the bend '
          'grows, and sometimes the river cuts through and leaves a curved lake '
          'behind, called an oxbow lake.',
    ],
    keyPoints: [
      'Upper course cuts down, lower course spreads out',
      'Outside of a bend erodes, inside deposits',
      'Oxbow lakes are old meanders cut off from the river',
    ],
  ),
  StudyNote(
    id: 'nt-ser',
    title: 'Ser or estar?',
    subjectId: 'spanish',
    grade: 8,
    minutes: 2,
    paragraphs: [
      'Both mean "to be". Use ser for what something is: identity, origin, '
          'profession, time. Use estar for how or where it is: feelings, '
          'condition, location.',
      '"Es aburrido" means he is a boring person. "Está aburrido" means he is '
          'bored right now. The choice matters!',
    ],
    keyPoints: [
      'Ser: what it is. Soy de Lima.',
      'Estar: how or where it is. Estoy en casa.',
    ],
  ),
  StudyNote(
    id: 'nt-loops',
    title: 'Loops, and when to stop',
    subjectId: 'computing',
    grade: 8,
    minutes: 2,
    paragraphs: [
      'Use a for loop when you know how many times to repeat, and a while loop '
          'when you are waiting for something to change.',
      'Every while loop needs a way out. If nothing inside it can make the '
          'condition false, the program never stops.',
    ],
    keyPoints: [
      'for: a known number of times',
      'while: until something changes',
      'Check that a while loop can end',
    ],
  ),
  StudyNote(
    id: 'nt-moon',
    title: 'Why the Moon changes shape',
    subjectId: 'science',
    grade: 5,
    minutes: 2,
    paragraphs: [
      'The Moon does not make its own light. It reflects light from the Sun, and '
          'half of it is always lit.',
      'As the Moon travels around Earth, we see more or less of the lit half. '
          'That is why it goes from a thin crescent to a full circle and back '
          'again, about once a month.',
    ],
    keyPoints: [
      'Half the Moon is always lit by the Sun',
      'Phases come from where the Moon is around Earth',
      'New moon to new moon takes about 29 and a half days',
    ],
  ),
  StudyNote(
    id: 'nt-frac',
    title: 'Fractions are numbers too',
    subjectId: 'math',
    grade: 5,
    minutes: 2,
    paragraphs: [
      'Every fraction has a place on the number line, just like 1, 2 and 3. One '
          'half sits exactly between 0 and 1.',
      'Equal fractions sit in the same place. 1/2, 2/4 and 3/6 are three names '
          'for one point.',
    ],
    keyPoints: [
      'The bottom number says how many equal parts',
      'The top number says how many you have',
      'Multiply top and bottom by the same number to get an equal fraction',
    ],
  ),
];

// Syllabus --------------------------------------------------------------------

const _unitsLower = <String, List<String>>{
  'math': [
    'Place value|Read big numbers;Round to the nearest 100;Negative numbers',
    'Fractions|Equal fractions;Add and subtract;Fractions of amounts;Decimals',
    'Shape|Angles;Perimeter;Area of rectangles',
    'Data|Bar charts;Line graphs;Averages',
  ],
  'english': [
    'Stories|Characters;Settings;Planning a plot',
    'Words|Spelling rules;Prefixes and suffixes;Homophones',
    'Facts|Finding information;Writing a report;Headings and captions',
    'Poems|Rhythm;Similes and metaphors;Performing aloud',
  ],
  'science': [
    'Living things|Life cycles;Seeds and growth;Food chains',
    'Earth and space|The solar system;Day and night;The Moon',
    'Materials|Dissolving;Filtering;Reversible changes',
    'Forces|Gravity;Friction;Levers and pulleys',
  ],
  'history': [
    'First civilisations|Mesopotamia;The Indus Valley;Ancient Egypt',
    'Ancient Greece|City states;Daily life;The Olympics',
    'Rome|The Republic;The army;Roads and trade',
  ],
  'geography': [
    'Maps|Keys and symbols;Grid references;Compass points',
    'Weather|Measuring rain;Clouds;Climate zones',
    'Settlements|Villages and cities;Land use;Getting around',
  ],
  'spanish': [
    'All about me|Greetings;Family;Age and birthday',
    'At school|Classroom words;Telling the time;Subjects',
    'Out and about|Places in town;Directions;Weather',
  ],
  'computing': [
    'Algorithms|Giving clear steps;Finding mistakes;Repeating',
    'Making games|Sprites;Scores;Levels',
    'Being online|Passwords;Kind messages;Checking facts',
  ],
};

const _unitsUpper = <String, List<String>>{
  'math': [
    'Number|Powers and roots;Standard form;Estimating',
    'Ratio and percent|Simplifying ratios;Sharing in a ratio;Percentages;Reverse percentages',
    'Algebra|Expressions;Linear equations;Sequences',
    'Geometry|Angles in parallel lines;Area and volume;Pythagoras',
  ],
  'english': [
    'The short story|Voice;Tension;Endings',
    'Drama|Reading a script;Subtext;Staging',
    'Persuasion|Rhetoric;Building an argument;Speeches',
    'Poetry|Form;Imagery;Comparing poems',
  ],
  'science': [
    'Cells and energy|Cell structure;Photosynthesis;Respiration;Food webs',
    'Particles|States of matter;Diffusion;Pressure',
    'Electricity|Series circuits;Parallel circuits;Resistance',
    'Forces and motion|Speed;Balanced forces;Moments',
  ],
  'history': [
    'The Industrial Revolution|Causes;Factory life;Reform',
    'Empire|Trade;Resistance;Legacies',
    'The First World War|Causes;The trenches;The home front',
  ],
  'geography': [
    'Rivers|The water cycle;Erosion and deposition;Flooding',
    'Population|Birth and death rates;Migration;Growing cities',
    'Climate|Climate zones;Climate change;Adapting',
  ],
  'spanish': [
    'Weekends|Past tense;Free time;Making plans',
    'Food|At the market;In a restaurant;Opinions',
    'Travel|Transport;Holidays;Problems on a trip',
  ],
  'computing': [
    'Programming|Variables;Loops;Lists;Functions',
    'Data|Binary;Images;Spreadsheets',
    'Networks|How the web works;Staying safe;Encryption',
  ],
};

List<SyllabusUnit> demoUnits() {
  final out = <SyllabusUnit>[];
  for (final c in demoClasses) {
    final plan = c.grade <= 6 ? _unitsLower : _unitsUpper;
    for (final entry in plan.entries) {
      final units = [for (final u in entry.value) u.split('|')];
      final total = units.fold(0, (n, u) => n + u[1].split(';').length);
      // Between a third and two thirds of the year has been taught.
      var taught = (total * (.36 + stableUnit('${c.id}${entry.key}') * .3))
          .round();
      for (final (i, unit) in units.indexed) {
        final topics = unit[1].split(';');
        final done = math.min(taught, topics.length);
        taught -= done;
        out.add(
          SyllabusUnit(
            id: 'un-${c.id}-${entry.key}-$i',
            classId: c.id,
            subjectId: entry.key,
            order: i,
            title: unit[0],
            topics: topics,
            doneTopics: done,
          ),
        );
      }
    }
  }
  return out;
}

// Questions, planner, focus and mood ------------------------------------------

List<Doubt> demoDoubts(DateTime now, List<Student> students) {
  final today = dayOf(now);
  DateTime at(int days, int hour, int minute) =>
      addDays(today, days).add(Duration(hours: hour, minutes: minute));
  String someone(String classId, int index) => students
      .where((s) => s.classId == classId && s.id != Cast.maya)
      .elementAt(index)
      .id;
  return [
    Doubt(
      id: 'ask-1',
      studentId: Cast.maya,
      teacherId: Cast.okafor,
      subjectId: 'science',
      question:
          'In the lab write-up, should I include the trial that went wrong?',
      askedAt: at(0, 9, 53),
    ),
    Doubt(
      id: 'ask-2',
      studentId: Cast.maya,
      teacherId: Cast.okafor,
      subjectId: 'science',
      question:
          'Why do plants need respiration if they already have photosynthesis?',
      askedAt: at(-3, 16, 40),
      answer:
          'Photosynthesis makes the sugar. Respiration releases the energy '
          'inside it. Think of cooking dinner, then eating it.',
      answeredAt: at(-3, 18, 5),
      helped: true,
    ),
    Doubt(
      id: 'ask-3',
      studentId: someone('8A', 4),
      teacherId: Cast.okafor,
      subjectId: 'science',
      question:
          'Is steam a gas or tiny drops? The book and the internet disagree.',
      askedAt: at(-1, 19, 12),
    ),
    Doubt(
      id: 'ask-4',
      studentId: someone('7A', 2),
      teacherId: Cast.okafor,
      subjectId: 'science',
      question: 'Can I use a lemon as the battery for my circuit homework?',
      askedAt: at(-1, 17, 30),
    ),
    Doubt(
      id: 'ask-5',
      studentId: Cast.maya,
      teacherId: Cast.moreno,
      subjectId: 'spanish',
      question: 'When do I use "fui" for "ir" and when is it from "ser"?',
      askedAt: at(-6, 17, 5),
      answer:
          'They look identical in the past. The rest of the sentence tells '
          'you: "fui al cine" can only be going.',
      answeredAt: at(-5, 8, 10),
    ),
  ];
}

List<PlannerTask> demoTasks(DateTime now) {
  final today = dayOf(now);
  return [
    PlannerTask(
      id: 'task-1',
      ownerId: Cast.maya,
      title: 'Practise clarinet for 20 minutes',
      due: today,
    ),
    PlannerTask(
      id: 'task-2',
      ownerId: Cast.maya,
      title: 'Return library book',
      due: nextSchoolDay(today),
    ),
    PlannerTask(
      id: 'task-3',
      ownerId: Cast.maya,
      title: 'Ask Ivy about the science fair',
      due: addDays(today, 2),
    ),
    PlannerTask(
      id: 'task-4',
      ownerId: Cast.maya,
      title: 'Pack PE kit',
      due: today,
      done: true,
    ),
    PlannerTask(
      id: 'task-5',
      ownerId: Cast.leo,
      title: 'Water the bean',
      due: today,
    ),
  ];
}

List<FocusSession> demoFocus(DateTime now) {
  FocusSession s(int daysAgo, int hour, int minutes, String subject) =>
      FocusSession(
        studentId: Cast.maya,
        finishedAt: addDays(dayOf(now), -daysAgo).add(Duration(hours: hour)),
        minutes: minutes,
        subjectId: subject,
      );
  return [
    s(1, 18, 25, 'math'),
    s(2, 17, 15, 'spanish'),
    s(3, 18, 25, 'science'),
    s(4, 19, 10, 'english'),
    s(6, 16, 25, 'history'),
  ];
}

List<MoodEntry> demoMoods(DateTime now) {
  const levels = [4, 3, 5, 4, 2, 4];
  final out = <MoodEntry>[];
  var d = dayOf(now);
  for (final level in levels) {
    d = addDays(d, -1);
    while (!isSchoolDay(d)) {
      d = addDays(d, -1);
    }
    out.add(
      MoodEntry(
        studentId: Cast.maya,
        date: d.add(const Duration(hours: 8, minutes: 10)),
        level: level,
        note: level == 2 ? 'Forgot my history book' : '',
      ),
    );
  }
  return out;
}
