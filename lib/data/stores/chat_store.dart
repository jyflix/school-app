import '../models/models.dart';
import 'directory_store.dart';
import 'inbox_store.dart';
import 'store.dart';

class ChatStore extends SchoolStore {
  ChatStore(
    super.clock, {
    required this.directory,
    required this.inbox,
    required List<ChatThread> threads,
  }) : _threads = [...threads];

  final DirectoryStore directory;
  final InboxStore inbox;

  List<ChatThread> _threads;

  /// Messages that were begun and not sent, by conversation and writer. Kept
  /// until the app closes.
  final drafts = <String, String>{};

  /// Most recently active first. A chat that nobody has written in yet is only
  /// there for whoever opened it.
  List<ChatThread> threadsFor(String personId) =>
      _threads
          .where(
            (t) => t.isGroup || t.messages.isNotEmpty
                ? t.memberIds.contains(personId)
                : t.memberIds.first == personId,
          )
          .toList()
        ..sort((a, b) {
          final at = a.last?.sentAt ?? DateTime(2000);
          final bt = b.last?.sentAt ?? DateTime(2000);
          return bt.compareTo(at);
        });

  ChatThread? thread(String id) =>
      _threads.where((t) => t.id == id).firstOrNull;

  int unread(String personId) =>
      threadsFor(personId).fold(0, (sum, t) => sum + t.unreadFor(personId));

  /// The other person in a one-to-one thread.
  Person? partner(ChatThread thread, String me) => thread.isGroup
      ? null
      : directory.find(thread.memberIds.where((id) => id != me).firstOrNull);

  /// The members of a conversation who are still at the school.
  List<Person> membersHere(ChatThread thread) => [
    for (final id in thread.memberIds)
      if (directory.find(id) case final p? when p.active) p,
  ];

  /// Whether everyone else in a conversation has left the school, so that
  /// nobody would read what is written.
  bool isOver(ChatThread thread, String me) =>
      membersHere(thread).every((p) => p.id == me);

  /// Whether everyone a message went to has read it. Those who have left the
  /// school only count when nobody else is there any more.
  bool isSeen(ChatThread thread, ChatMessage message) {
    final readers = isOver(thread, message.senderId)
        ? thread.memberIds
        : [for (final p in membersHere(thread)) p.id];
    return readers.every(
      (id) =>
          id == message.senderId ||
          !(thread.readAt[id] ?? DateTime(2000)).isBefore(message.sentAt),
    );
  }

  String titleOf(ChatThread thread, String me) =>
      thread.title ?? partner(thread, me)?.displayName ?? 'Conversation';

  /// Opens the one-to-one thread with someone, creating it if needed.
  ChatThread openWith(String me, String other) {
    final existing = _threads
        .where(
          (t) =>
              !t.isGroup &&
              t.memberIds.length == 2 &&
              t.memberIds.contains(me) &&
              t.memberIds.contains(other),
        )
        .firstOrNull;
    if (existing != null) return existing;
    final t = ChatThread(
      id: newId('chat'),
      memberIds: [me, other],
      messages: const [],
    );
    commit(() => _threads = [..._threads, t]);
    return t;
  }

  ChatThread createGroup(String title, List<String> memberIds) {
    final t = ChatThread(
      id: newId('chat'),
      memberIds: memberIds.toSet().toList(),
      messages: const [],
      title: title,
    );
    commit(() => _threads = [..._threads, t]);
    return t;
  }

  void send(String threadId, String senderId, String text) {
    final at = now;
    final t = thread(threadId);
    if (t == null || text.trim().isEmpty || isOver(t, senderId)) return;
    final message = ChatMessage(
      id: newId('msg'),
      senderId: senderId,
      text: text.trim(),
      sentAt: at,
    );
    commit(
      () => _threads = replaceWhere(
        _threads,
        (t) => t.id == threadId,
        (t) => t.copyWith(
          messages: [...t.messages, message],
          readAt: {...t.readAt, senderId: at},
        ),
      ),
    );
    final from = directory.nameOf(senderId);
    inbox.notify(
      t.memberIds.where((id) => id != senderId),
      kind: AlertKind.message,
      title: t.isGroup ? '$from in ${t.title}' : from,
      body: message.text,
      link: 'chat:$threadId',
    );
  }

  void markRead(String threadId, String personId) {
    final t = thread(threadId);
    if (t == null || t.unreadFor(personId) == 0) return;
    // The clock can be set back, so the last message may be later than now.
    final last = t.messages.last.sentAt;
    final read = last.isAfter(now) ? last : now;
    commit(
      () => _threads = replaceWhere(
        _threads,
        (t) => t.id == threadId,
        (t) => t.copyWith(readAt: {...t.readAt, personId: read}),
      ),
    );
  }

  @override
  String get key => 'chat';

  @override
  Json toJson() => {
    'threads': [for (final t in _threads) t.toJson()],
  };

  @override
  void restore(Json json) =>
      commit(() => _threads = json.list('threads', ChatThread.fromJson));
}
