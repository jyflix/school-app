import '../models/models.dart';
import 'directory_store.dart';
import 'inbox_store.dart';
import 'store.dart';

/// Parent-teacher meetings and consent forms.
class FamilyStore extends SchoolStore {
  FamilyStore(
    super.clock, {
    required this.directory,
    required this.inbox,
    required List<MeetingSlot> slots,
    required List<ConsentForm> forms,
  }) : _slots = [...slots],
       _forms = [...forms];

  final DirectoryStore directory;
  final InboxStore inbox;

  List<MeetingSlot> _slots;
  List<ConsentForm> _forms;

  /// Upcoming slots in time order.
  List<MeetingSlot> slots({String? teacherId, String? guardianId}) =>
      _slots
          .where(
            (s) =>
                s.endsAt.isAfter(now) &&
                (teacherId == null || s.teacherId == teacherId) &&
                (guardianId == null || s.guardianId == guardianId),
          )
          .toList()
        ..sort((a, b) => a.startsAt.compareTo(b.startsAt));

  /// Books a slot. Returns false when someone else took it first.
  bool book(
    String slotId, {
    required String guardianId,
    required String studentId,
    String topic = '',
  }) {
    final slot = _slots.where((s) => s.id == slotId).firstOrNull;
    if (slot == null || slot.isBooked) return false;
    commit(
      () => _slots = replaceWhere(
        _slots,
        (s) => s.id == slotId,
        (s) => s.book(guardianId, studentId, topic),
      ),
    );
    inbox.notify(
      [slot.teacherId],
      kind: AlertKind.event,
      title: '${directory.nameOf(guardianId)} booked a meeting',
      body:
          'About ${directory.nameOf(studentId)}.'
          '${topic.isEmpty ? '' : ' $topic'}',
      link: 'meetings',
    );
    return true;
  }

  void cancelBooking(String slotId, {required String by}) {
    final slot = _slots.where((s) => s.id == slotId).firstOrNull;
    if (slot == null || !slot.isBooked) return;
    commit(
      () =>
          _slots = replaceWhere(_slots, (s) => s.id == slotId, (s) => s.free()),
    );
    final other = by == slot.teacherId ? slot.guardianId! : slot.teacherId;
    inbox.notify(
      [other],
      kind: AlertKind.event,
      title: 'Meeting cancelled',
      body: '${directory.nameOf(by)} cancelled. The slot is open again.',
      link: 'meetings',
    );
  }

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

  void removeSlot(String slotId) => commit(
    () => _slots = _slots.where((s) => s.id != slotId || s.isBooked).toList(),
  );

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

  /// Reminds the families who have not answered. Returns how many students are
  /// still waiting for an answer.
  int remind(String formId, {Iterable<String>? classIds}) {
    final f = form(formId);
    final waiting = unanswered(formId, classIds: classIds);
    if (f == null || waiting.isEmpty) return 0;
    inbox.notify(
      {for (final s in waiting) ...s.guardianIds},
      kind: AlertKind.event,
      title: 'Still to sign: ${f.title}',
      body: '${directory.nameOf(f.createdBy)} is waiting for your answer.',
      link: 'consents:$formId',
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
    inbox.notify(
      [f.createdBy],
      kind: AlertKind.event,
      title: '${directory.nameOf(studentId)}: ${agreed ? 'yes' : 'no'}',
      body: '${directory.nameOf(signedBy)} signed "${f.title}".',
      link: 'consents:$formId',
    );
  }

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
    'forms': [for (final f in _forms) f.toJson()],
  };

  @override
  void restore(Json json) => commit(() {
    _slots = json.list('slots', MeetingSlot.fromJson);
    _forms = json.list('forms', ConsentForm.fromJson);
  });
}
