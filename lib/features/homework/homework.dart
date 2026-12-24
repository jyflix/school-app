import '../../app/nav.dart';
import '../../core/core.dart';

/// Pages for this part of the app.
final homeworkPages = <Feature, PageBuilder>{
  Feature.homework: (arg) => PageFrame(title: Feature.homework.title),
  Feature.marking: (arg) => PageFrame(title: Feature.marking.title),
};
