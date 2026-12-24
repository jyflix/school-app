import '../../app/nav.dart';
import '../../core/core.dart';

/// Pages for this part of the app.
final communityPages = <Feature, PageBuilder>{
  Feature.chat: (arg) => PageFrame(title: Feature.chat.title),
  Feature.notices: (arg) => PageFrame(title: Feature.notices.title),
  Feature.calendar: (arg) => PageFrame(title: Feature.calendar.title),
  Feature.polls: (arg) => PageFrame(title: Feature.polls.title),
  Feature.clubs: (arg) => PageFrame(title: Feature.clubs.title),
  Feature.lostFound: (arg) => PageFrame(title: Feature.lostFound.title),
  Feature.helpdesk: (arg) => PageFrame(title: Feature.helpdesk.title),
  Feature.directory: (arg) => PageFrame(title: Feature.directory.title),
};
