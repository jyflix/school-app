import 'package:intl/intl.dart';

import '../models/models.dart';
import 'directory_store.dart';
import 'inbox_store.dart';
import 'store.dart';

/// What people hear about homework, each in words meant for them.
class HomeworkNews {
  const HomeworkNews(this._inbox);

  final InboxStore _inbox;

  // What a piece of news is about, so that it can be taken back.
  static String _reminder(String homeworkId) => '$homeworkId/nudge';
  static String _day(String homeworkId) => '$homeworkId/due';

  static String _subject(Homework homework) =>
      DirectoryStore.subject(homework.subjectId).name;

  /// Tells students that they have been set homework.
  void assigned(Homework homework, Iterable<String> students) => _inbox.notify(
    students,
    kind: AlertKind.homework,
    title: 'New ${_subject(homework)} homework',
    body: homework.title,
    link: 'homework:${homework.id}',
    about: homework.id,
  );

  /// Whether a student has not read yet that a homework was set.
  bool isUnread(Homework homework, String studentId) =>
      _inbox.forPerson(studentId).any((a) => a.about == homework.id && !a.read);

  /// Corrects the title in everything that was said about a homework.
  void renamed(Homework homework, String old) {
    String? fixed(String text) => text.startsWith(old)
        ? text.replaceRange(0, old.length, homework.title)
        : null;
    _inbox.reword((a) {
      final page = a.link?.split(':').last ?? '';
      if (page.split('/').first != homework.id) return a;
      // Marks have the title in their title, everything else in its body.
      final body = fixed(a.body);
      return a.copyWith(
        body: body,
        title: body == null ? fixed(a.title) : null,
      );
    });
  }

  /// Takes back what was said about a new day. Returns who had not read it.
  Set<String> withdrawDay(String homeworkId) {
    final unread = _inbox.unreadBy(_day(homeworkId));
    return unread.difference(_inbox.withdraw(_day(homeworkId)));
  }

  /// Tells people about a new day, each with the student it is about.
  void moved(Homework homework, Iterable<(Student, String)> people) {
    final day = DateFormat('EEEE d MMMM').format(homework.dueOn);
    for (final (student, person) in people) {
      final own = person == student.id;
      _inbox.notify(
        [person],
        kind: AlertKind.homework,
        title: 'New day for ${_whose(homework, student, own: own)}',
        body: '${homework.title} is now due $day.',
        link: own
            ? 'homework:${homework.id}'
            : 'homework:${homework.id}/${student.id}',
        about: _day(homework.id),
      );
    }
  }

  /// Removes everything that was said about a homework that is still to be
  /// done. Returns who had read some of it.
  Set<String> withdraw(String homeworkId) => {
    for (final about in [homeworkId, _day(homeworkId), _reminder(homeworkId)])
      ..._inbox.withdraw(about),
  };

  /// Tells people that a homework is off, each with the student it is about.
  void takenBack(Homework homework, Iterable<(Student, String)> people) {
    for (final (student, person) in people) {
      final own = person == student.id;
      _inbox.notify(
        [person],
        kind: AlertKind.homework,
        title: '${_whose(homework, student, own: own)} was taken back',
        body: '${homework.title} no longer has to be done.',
        link: own ? 'homework' : 'child:${student.id}',
      );
    }
  }

  static String _whose(
    Homework homework,
    Student student, {
    required bool own,
  }) => '${own ? '' : "${student.firstName}'s "}${_subject(homework)} homework';

  /// Reminds students to hand something in, in place of any earlier reminder.
  void remind(Homework homework, Set<String> students) => _inbox
    ..withdraw(_reminder(homework.id), from: students)
    ..notify(
      students,
      kind: AlertKind.homework,
      title: 'Still to hand in',
      body: homework.title,
      link: 'homework:${homework.id}',
      about: _reminder(homework.id),
    );

  /// Tells a teacher that work is in, if somebody has the lessons.
  void handedIn(Homework homework, Student student, {String? teacher}) => _inbox
    ..withdraw(_reminder(homework.id), from: {student.id})
    ..notify(
      [?teacher],
      kind: AlertKind.homework,
      title: '${student.name} handed in work',
      body: '${homework.title}, ${homework.classId}',
      link: 'marking:${homework.id}/${student.id}',
    );

  /// Tells a student and their family about marks, or about marks [again].
  void marked(
    Homework homework,
    Submission work,
    Student student, {
    required bool again,
  }) {
    final marks = '${tidyScore(work.score!)} out of ${homework.points}';
    _inbox
      ..withdraw(work.id)
      ..notify(
        [student.id],
        kind: AlertKind.grade,
        title: '${homework.title} ${again ? 'was marked again' : 'is marked'}',
        body:
            '${again ? 'You now have' : 'You got'} $marks. '
            'Tap to see the red pen.',
        link: 'homework:${homework.id}',
        about: work.id,
      )
      ..notify(
        student.guardianIds,
        kind: AlertKind.grade,
        title:
            "${student.firstName}'s homework "
            '${again ? 'was marked again' : 'came back'}',
        body: '${homework.title}: ${again ? 'now ' : ''}$marks.',
        link: 'homework:${work.id}',
        about: work.id,
      );
  }
}
