import '../../data/data.dart';

/// A subject name short enough for a narrow column.
String shortSubject(String subjectId) => switch (subjectId) {
  'geography' => 'Geog',
  'computing' => 'Comp',
  _ => DirectoryStore.subject(subjectId).name,
};
