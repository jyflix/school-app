import '../../app/nav.dart';
import 'calendar_page.dart';
import 'chat_page.dart';
import 'clubs_page.dart';
import 'directory_page.dart';
import 'helpdesk_page.dart';
import 'lost_found_page.dart';
import 'notices_page.dart';
import 'polls_page.dart';
import 'thread_page.dart';

/// Pages for talking to each other: chat, notices, events, polls, clubs, lost
/// property, the helpdesk and the directory.
final communityPages = <Feature, PageBuilder>{
  Feature.chat: (arg) =>
      arg == null ? const ChatPage() : ThreadPage(threadId: arg),
  Feature.notices: (arg) =>
      arg == null ? const NoticesPage() : NoticePage(noticeId: arg),
  Feature.calendar: (arg) =>
      arg == null ? const CalendarPage() : EventPage(eventId: arg),
  Feature.polls: (_) => const PollsPage(),
  Feature.clubs: (arg) =>
      arg == null ? const ClubsPage() : ClubPage(clubId: arg),
  Feature.lostFound: (_) => const LostFoundPage(),
  Feature.helpdesk: (arg) =>
      arg == null ? const HelpdeskPage() : TicketPage(ticketId: arg),
  Feature.directory: (arg) =>
      arg == null ? const DirectoryPage() : PersonPage(personId: arg),
};
