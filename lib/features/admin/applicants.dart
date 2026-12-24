import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../data/data.dart';

/// What each stop on the way in means, and where it leads.
extension StageWords on AdmissionStage {
  AdmissionStage? get next =>
      this == AdmissionStage.enrolled ? null : AdmissionStage.values[index + 1];

  /// Nobody goes back once they are a student.
  AdmissionStage? get previous =>
      this == AdmissionStage.enquiry || this == AdmissionStage.enrolled
      ? null
      : AdmissionStage.values[index - 1];

  /// What there is to do for the people at this stop.
  String get todo => switch (this) {
    AdmissionStage.enquiry => 'They asked about a place. Next is their form.',
    AdmissionStage.applied => 'Their form is in. Next is a day to meet.',
    AdmissionStage.interview => 'Meet them, then decide about a place.',
    AdmissionStage.offered => 'They have a place. Next is their answer.',
    AdmissionStage.enrolled => 'They have a class and are on the register.',
  };

  /// Shown when nobody is at this stop.
  String get emptyTitle => switch (this) {
    AdmissionStage.enquiry => 'No new enquiries',
    AdmissionStage.applied => 'No forms waiting',
    AdmissionStage.interview => 'Nobody to meet',
    AdmissionStage.offered => 'No offers out',
    AdmissionStage.enrolled => 'Nobody enrolled yet',
  };

  /// And how someone gets here.
  String get emptyMessage => switch (this) {
    AdmissionStage.enquiry =>
      'When a family asks about a place, add them with the button below.',
    AdmissionStage.applied => 'Move someone here once their form arrives.',
    AdmissionStage.interview => 'Move someone here once you agree on a day.',
    AdmissionStage.offered => 'Move someone here when you offer them a place.',
    AdmissionStage.enrolled =>
      'Choose a class for someone with an offer, and they join the school.',
  };

  /// The button that moves someone on from here.
  String get moveOn => this == AdmissionStage.offered
      ? 'Choose a class'
      : 'Move to ${next?.label}';
}

/// Someone to draw an applicant's picture from: they are not in the directory
/// until they have a class.
Person faceOf(Applicant a) => Guardian(
  id: a.id,
  name: a.name,
  email: '',
  phone: a.phone,
  childIds: const [],
);

/// The same for the parent who called.
Person guardianFace(Applicant a) => Guardian(
  id: '${a.id}-guardian',
  name: a.guardianName,
  email: '',
  phone: a.phone,
  childIds: const [],
);

int daysWaiting(Applicant a, DateTime today) =>
    daysBetween(a.enquiredOn, today);

/// `Waiting 12 days`.
String waiting(BuildContext context, Applicant a) =>
    switch (daysWaiting(a, context.watch<SchoolClock>().today)) {
      <= 0 => 'Asked today',
      1 => 'Waiting 1 day',
      final n => 'Waiting $n days',
    };

/// The student an applicant has become, if they are still at the school.
Student? studentOf(DirectoryStore directory, Applicant a) {
  if (a.stage != AdmissionStage.enrolled) return null;
  return directory.students
      .where(
        (s) =>
            s.name == a.name &&
            directory.guardiansOf(s.id).any((g) => g.name == a.guardianName),
      )
      .firstOrNull;
}
