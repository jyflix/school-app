import 'package:intl/intl.dart';

import '../models/models.dart';
import 'directory_store.dart';
import 'inbox_store.dart';
import 'store.dart';
import 'timetable_store.dart';

/// Parent-teacher meetings and consent forms.
///
/// A meeting takes a teacher who is in that day and a family that is still at
/// the school. Both are looked up each time, so whoever comes back has their
/// times and their meetings back.
class FamilyStore extends SchoolStore {
  FamilyStore(
    super.clock, {
    required this.directory,
    required this.inbox,
    required this.timetable,
    required List<MeetingSlot> slots,
    required List<ConsentForm> forms,
  }) : _slots = [...slots],
       _forms = [...forms] {
    timetable.followers.add(_callOff);
  }

  final DirectoryStore directory;
  final InboxStore inbox;
  final TimetableStore timetable;

  List<MeetingSlot> _slots;
  List<ConsentForm> _forms;

  /// Booked meetings that are off, as the people in them have been told.
  Set<String> _off = {};

  /// Upcoming slots in time order, without the days their teacher is away. The
  /// time of a family that has left is free.
  List<MeetingSlot> slots({String? teacherId, String? guardianId}) =>
      _slots
          .where((s) => s.endsAt.isAfter(now) && _teacherIn(s))
          .map((s) => _familyHere(s) ? s : s.free())
          .where(
            (s) =>
                (teacherId == null || s.teacherId == teacherId) &&
                (guardianId == null || s.guardianId == guardianId),
          )
          .toList()
        ..sort((a, b) => a.startsAt.compareTo(b.startsAt));

  bool _here(String? personId) => directory.find(personId)?.active ?? false;
  bool _teacherIn(MeetingSlot s) => !timetable.isAway(s.teacherId, s.startsAt);
  bool _familyHere(MeetingSlot s) =>
      !s.isBooked || (_here(s.guardianId) && _here(s.studentId));

  /// Books a slot. Returns false when someone else took it first, when it has
  /// begun, or when the teacher is not there after all.
  bool book(
    String slotId, {
    required String guardianId,
    required String studentId,
    String topic = '',
  }) {
    final slot = slots().where((s) => s.id == slotId).firstOrNull;
    if (slot == null || slot.isBooked || !slot.startsAt.isAfter(now)) {
      return false;
    }
    // This one takes the place of a meeting that was called off.
    final replaced = {
      slotId,
      for (final s in _slots)
        if (_off.contains(s.id) && s.guardianId == guardianId)
          if (s.overlaps(slot) ||
              (s.teacherId == slot.teacherId && s.studentId == studentId))
            s.id,
    };
    commit(() {
      _off = _off.difference(replaced);
      _slots = [
        for (final s in _slots)
          if (s.id == slotId)
            s.book(guardianId, studentId, topic)
          else
            replaced.contains(s.id) ? s.free() : s,
      ];
    });
    inbox.notify(
      [slot.teacherId],
      kind: AlertKind.event,
      title: '${directory.nameOf(guardianId)} booked a meeting',
      body:
          'About ${directory.nameOf(studentId)}.'
          '${topic.isEmpty ? '' : ' $topic'}',
      link: 'meetings',
      about: slotId,
    );
    return true;
  }

  /// Calls a meeting off and tells the other side. A time a family gives back
  /// is free again. One the teacher calls off goes, since they cannot make it.
  void cancelBooking(String slotId, {required String by}) {
    final slot = slots().where((s) => s.id == slotId).firstOrNull;
    if (slot == null || !slot.isBooked) return;
    final byTeacher = by == slot.teacherId;
    commit(
      () => _slots = byTeacher
          ? _slots.where((s) => s.id != slotId).toList()
          : replaceWhere(_slots, (s) => s.id == slotId, (s) => s.free()),
    );
    inbox
      ..withdraw(slotId)
      ..notify(
        [byTeacher ? slot.guardianId! : slot.teacherId],
        kind: AlertKind.event,
        title: 'Meeting cancelled',
        body:
            '${directory.nameOf(by)} cancelled the meeting about '
            '${directory.nameOf(slot.studentId)}. '
            '${byTeacher ? 'You can book another time.' : 'The time is free again.'}',
        link: byTeacher ? 'meetings:${slot.studentId}' : 'meetings',
      );
  }

  /// Looks again at which booked meetings can go ahead. The people in them hear
  /// when one is off, and when it is on again after they had read that.
  void _callOff() {
    final off = <String>{}, gone = <MeetingSlot>[], back = <MeetingSlot>[];
    for (final s in _slots) {
      if (!s.isBooked || !s.startsAt.isAfter(now)) continue;
      final goesAhead = _teacherIn(s) && _familyHere(s);
      if (!goesAhead) off.add(s.id);
      if (goesAhead == _off.contains(s.id)) (goesAhead ? back : gone).add(s);
    }
    if (gone.isEmpty && back.isEmpty) return;
    commit(() => _off = off);
    gone.forEach(_tellOff);
    for (final s in back) {
      for (final id in inbox.withdraw(_offId(s.id))) {
        _tell(id, s, 'is on after all');
      }
    }
    final days = {
      for (final s in [...gone, ...back]) (s.teacherId, dayOf(s.startsAt)),
    };
    for (final (teacherId, day) in days) {
      _tellTeacher(teacherId, day);
    }
  }

  void _tellOff(MeetingSlot s) {
    inbox.withdraw(_offId(s.id));
    final teacher = directory.nameOf(s.teacherId);
    final String why;
    if (_teacherIn(s)) {
      final who = _here(s.studentId) ? s.guardianId : s.studentId;
      why = '${directory.nameOf(who)} has left the school.';
      _tell(s.teacherId, s, 'is off', '$why The time is free again.');
    } else if (!_here(s.teacherId)) {
      why =
          '$teacher has left the school. You can book a time with another '
          'teacher.';
    } else {
      final others = slots(teacherId: s.teacherId).any((o) => !o.isBooked);
      why =
          '$teacher is away that day. '
          '${others ? 'You can book another time.' : 'Send a message to find another time.'}';
    }
    if (_here(s.guardianId)) _tell(s.guardianId!, s, 'is off', why);
  }

  void _tell(String to, MeetingSlot s, String how, [String? why]) {
    final teaching = to == s.teacherId;
    inbox.notify(
      [to],
      kind: AlertKind.event,
      title:
          'Your meeting with '
          '${directory.nameOf(teaching ? s.guardianId : s.teacherId)} $how',
      body: [
        '${DateFormat("EEEE d MMMM 'at' h:mm").format(s.startsAt)}, about '
            '${directory.nameOf(s.studentId)}.',
        ?why,
      ].join(' '),
      link: teaching ? 'meetings' : 'meetings:${s.studentId}',
      about: _offId(s.id),
    );
  }

  /// Tells a teacher once what a day off does to all their meetings of that day.
  void _tellTeacher(String teacherId, DateTime day) {
    final off = _offId('$teacherId/${dayKey(day)}');
    final knew = inbox.withdraw(off).isNotEmpty;
    final away = timetable.isAway(teacherId, day);
    if (!_here(teacherId) || !(away || knew)) return;
    final count = _slots
        .where((s) => s.teacherId == teacherId && sameDay(s.startsAt, day))
        .where((s) => s.isBooked && _familyHere(s))
        .length;
    final one = count == 1;
    inbox.notify(
      [teacherId],
      kind: AlertKind.event,
      title:
          'Your ${one ? 'meeting' : '$count meetings'} on '
          '${DateFormat('EEEE d MMMM').format(day)} ${one ? 'is' : 'are'} '
          '${away ? 'off' : 'on after all'}',
      body: away
          ? 'You are away, and the ${one ? 'family has' : 'families have'} '
                'been told.'
          : 'The ${one ? 'family expects' : 'families expect'} you.',
      link: 'meetings',
      about: away ? off : null,
    );
  }

  static String _offId(String of) => '$of/off';

  /// Adds back-to-back slots for a teacher. Skips any that already exist.
  int openSlots(
    String teacherId,
    DateTime from,
    DateTime to, {
    int minutes = 10,
  }) {
    final fresh = <MeetingSlot>[];
    for (
      var t = from;
      !t.add(Duration(minutes: minutes)).isAfter(to);
      t = t.add(Duration(minutes: minutes))
    ) {
      final exists = _slots.any(
        (s) => s.teacherId == teacherId && s.startsAt.isAtSameMomentAs(t),
      );
      if (exists) continue;
      fresh.add(
        MeetingSlot(
          id: newId('slot'),
          teacherId: teacherId,
          startsAt: t,
          minutes: minutes,
        ),
      );
    }
    if (fresh.isNotEmpty) commit(() => _slots = [..._slots, ...fresh]);
    return fresh.length;
  }

  /// Takes a free time off a teacher's sheet.
  void removeSlot(String slotId) {
    if (!slots().any((s) => s.id == slotId && !s.isBooked)) return;
    commit(() => _slots = _slots.where((s) => s.id != slotId).toList());
  }

  /// Every form, newest first.
  List<ConsentForm> get forms => List.unmodifiable(_forms);

  ConsentForm? form(String id) => _forms.where((f) => f.id == id).firstOrNull;

  /// Forms sent to a student's class, soonest due first.
  List<ConsentForm> formsFor(String studentId) {
    final classId = directory.student(studentId).classId;
    return _forms.where((f) => f.classIds.contains(classId)).toList()
      ..sort((a, b) => a.dueOn.compareTo(b.dueOn));
  }

  List<ConsentForm> formsBy(String staffId) =>
      _forms.where((f) => f.createdBy == staffId).toList()
        ..sort((a, b) => b.dueOn.compareTo(a.dueOn));

  /// Forms still waiting for an answer about one student.
  List<ConsentForm> unsigned(String studentId) => formsFor(studentId)
      .where(
        (f) => f.answerFor(studentId) == null && !f.dueOn.isBefore(clock.today),
      )
      .toList();

  /// Students a form asks about whose families have not answered, in roll
  /// order. Give [classIds] to look at only some of its classes.
  List<Student> unanswered(String formId, {Iterable<String>? classIds}) {
    final f = form(formId);
    return [
      for (final c in f?.classIds ?? const <String>[])
        if (classIds == null || classIds.contains(c))
          for (final s in directory.studentsIn(c))
            if (f!.answerFor(s.id) == null) s,
    ];
  }

  /// Reminds the families who have not answered, in place of any earlier
  /// reminder. Returns how many students are still waiting for an answer.
  int remind(String formId, {Iterable<String>? classIds}) {
    final f = form(formId);
    final waiting = unanswered(formId, classIds: classIds);
    if (f == null || waiting.isEmpty) return 0;
    final families = {for (final s in waiting) ...s.guardianIds};
    inbox
      ..withdraw(_reminder(formId), from: families)
      ..notify(
        families,
        kind: AlertKind.event,
        title: 'Still to sign: ${f.title}',
        body: '${directory.nameOf(f.createdBy)} is waiting for your answer.',
        link: 'consents:$formId',
        about: _reminder(formId),
      );
    return waiting.length;
  }

  void sign(
    String formId, {
    required String studentId,
    required String signedBy,
    required bool agreed,
    required List<List<double>> signature,
  }) {
    final f = form(formId);
    if (f == null) return;
    final answer = Consent(
      studentId: studentId,
      signedBy: signedBy,
      agreed: agreed,
      signedAt: now,
      signature: signature,
    );
    commit(
      () => _forms = replaceWhere(
        _forms,
        (f) => f.id == formId,
        (f) => f.copyWith(
          answers: [
            ...f.answers.where((a) => a.studentId != studentId),
            answer,
          ],
        ),
      ),
    );
    // A changed answer takes the place of the first, so that nobody packs the
    // bus from an old yes.
    final reply = '$formId/$studentId';
    inbox
      ..withdraw(reply)
      ..notify(
        [f.createdBy],
        kind: AlertKind.event,
        title: '${directory.nameOf(studentId)}: ${agreed ? 'yes' : 'no'}',
        body: '${directory.nameOf(signedBy)} signed "${f.title}".',
        link: 'consents:$formId',
        about: reply,
      );
    // Nor does a family that has answered need reminding.
    final open = {for (final s in unanswered(formId)) ...s.guardianIds};
    inbox.withdraw(
      _reminder(formId),
      from: {...directory.student(studentId).guardianIds}.difference(open),
    );
  }

  static String _reminder(String formId) => '$formId/reminder';

  ConsentForm createForm({
    required String title,
    required String details,
    required List<String> classIds,
    required DateTime dueOn,
    required String createdBy,
  }) {
    final f = ConsentForm(
      id: newId('form'),
      title: title,
      details: details,
      classIds: classIds,
      dueOn: dueOn,
      createdBy: createdBy,
    );
    commit(() => _forms = [f, ..._forms]);
    inbox.notify(
      {
        for (final c in classIds)
          for (final s in directory.studentsIn(c)) ...s.guardianIds,
      },
      kind: AlertKind.event,
      title: 'Please sign: $title',
      body: details,
      link: 'consents:${f.id}',
    );
    return f;
  }

  @override
  String get key => 'family';

  @override
  Json toJson() => {
    'slots': [for (final s in _slots) s.toJson()],
    'off': _off.toList(),
    'forms': [for (final f in _forms) f.toJson()],
  };

  @override
  void restore(Json json) => commit(() {
    _slots = json.list('slots', MeetingSlot.fromJson);
    _off = json.strings('off').toSet();
    _forms = json.list('forms', ConsentForm.fromJson);
  });
}
