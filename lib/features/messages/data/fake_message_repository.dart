import 'dart:async';

import '../../../core/watch_changes.dart';
import '../../auth/data/fake_user_store.dart';
import '../../friends/data/fake_social_store.dart';
import '../../friends/domain/friendship.dart';
import '../domain/message.dart';
import 'message_repository.dart';

/// In-memory [MessageRepository]: one store for everybody (like the
/// future `messages` table), so a message Ece sends is in Mert's inbox
/// when the app switches to Mert in the same run. Read state is per
/// message and belongs to its recipient. Messages are only ever created
/// by [send] (and the seed); nothing answers on its own. Who may message
/// whom comes from [social] (friends, blocks).
class FakeMessageRepository implements MessageRepository {
  FakeMessageRepository({
    required this.social,
    required this.users,
    this.delay = const Duration(milliseconds: 150),
    bool seed = true,
  }) {
    if (seed) _seed(social.now());
  }

  final FakeSocialStore social;
  final FakeUserStore users;
  final Duration delay;

  final Map<String, Conversation> _conversations = {};

  /// In sending order; [oldestFirst] keeps it for equal times.
  final List<Message> _messages = [];
  final _changes = StreamController<void>.broadcast();
  int _nextId = 1;

  DateTime get _now => social.now();

  /// Demo conversations, consistent for both sides: a message is read
  /// (readAt set) or unread for its recipient only.
  void _seed(DateTime now) {
    void add(
      String from,
      String to,
      String text,
      Duration ago, {
      bool read = true,
    }) {
      final c = Conversation(from, to);
      _conversations[c.id] = c;
      final sentAt = now.subtract(ago);
      _messages.add(
        Message(
          id: 'seed-message-${_nextId++}',
          conversationId: c.id,
          senderId: from,
          text: text,
          sentAt: sentAt,
          readAt: read ? sentAt.add(const Duration(minutes: 1)) : null,
        ),
      );
    }

    // Ece (user-1) and Mert (user-2): Mert's last message is unread for
    // Ece; for Mert it is his own ("Gönderildi").
    add(
      'user-1',
      'user-2',
      'Hafta sonu piknik için hazır mısın?',
      const Duration(days: 1, hours: 2),
    );
    add(
      'user-2',
      'user-1',
      'Evet! Mangalı ben getiririm.',
      const Duration(days: 1, hours: 1),
    );
    add(
      'user-2',
      'user-1',
      'Saat kaçta buluşuyoruz?',
      const Duration(minutes: 25),
      read: false,
    );
    // Ece and Selin (user-3): all read on both sides.
    add(
      'user-3',
      'user-1',
      'Doğum günü listesini gördün mü?',
      const Duration(days: 3),
    );
    add(
      'user-1',
      'user-3',
      'Gördüm, pastayı ben alıyorum.',
      const Duration(days: 3) - const Duration(minutes: 40),
    );
  }

  PublicProfile _profile(String id) {
    final u = users.byId(id);
    return PublicProfile(
      id: id,
      fullName: u?.fullName ?? '',
      avatarUrl: u?.avatarUrl,
    );
  }

  Conversation _mine(String conversationId, String userId) {
    final c = _conversations[conversationId];
    if (c == null || !c.involves(userId)) throw const ConversationNotFound();
    return c;
  }

  List<Message> _of(String conversationId) =>
      oldestFirst(_messages.where((m) => m.conversationId == conversationId));

  /// Conversations with at least one message, newest last message first.
  /// One that was only opened stays out of both lists until someone writes.
  List<ConversationPreview> _previews(String userId) {
    final list = <(int, ConversationPreview)>[];
    for (final c in _conversations.values) {
      if (!c.involves(userId)) continue;
      final messages = _of(c.id);
      if (messages.isEmpty) continue;
      list.add((
        _messages.indexOf(messages.last),
        ConversationPreview(
          conversationId: c.id,
          other: _profile(c.otherThan(userId)),
          lastMessage: messages.last,
          unread: messages.where((m) => m.isUnreadFor(userId)).length,
        ),
      ));
    }
    // Ties (same time) by sending order, newest first.
    list.sort((a, b) {
      final byTime = b.$2.lastMessage!.sentAt.compareTo(
        a.$2.lastMessage!.sentAt,
      );
      return byTime != 0 ? byTime : b.$1.compareTo(a.$1);
    });
    return [for (final (_, p) in list) p];
  }

  int _unread(String userId) => _messages
      .where(
        (m) =>
            m.isUnreadFor(userId) &&
            _conversations[m.conversationId]!.involves(userId),
      )
      .length;

  Stream<T> _watch<T>(T Function() read) => watchChanges(
    [_changes.stream],
    read,
    isFailure: (e) => e is MessageFailure,
  );

  void _notify() {
    if (!_changes.isClosed) _changes.add(null);
  }

  @override
  Stream<List<ConversationPreview>> watchConversations(String userId) =>
      _watch(() => _previews(userId));

  @override
  Stream<List<Message>> watchMessages(
    String conversationId, {
    required String userId,
  }) => _watch(() {
    _mine(conversationId, userId);
    return _of(conversationId);
  });

  @override
  Stream<int> watchUnreadCount(String userId) => _watch(() => _unread(userId));

  @override
  Future<String> openConversation(
    String otherId, {
    required String userId,
  }) async {
    await Future<void>.delayed(delay);
    if (!social.graph.canMessage(userId, otherId)) throw const CannotMessage();
    // The id names the pair, whoever starts: never a second conversation.
    final c = Conversation(userId, otherId);
    _conversations.putIfAbsent(c.id, () => c);
    return c.id;
  }

  @override
  Future<Message> send(
    String conversationId,
    String text, {
    required String userId,
  }) async {
    await Future<void>.delayed(delay);
    final c = _mine(conversationId, userId);
    if (!social.graph.canMessage(userId, c.otherThan(userId))) {
      throw const CannotMessage();
    }
    final error = MessageRules.validate(text);
    if (error != null) throw InvalidMessage(error);
    final message = Message(
      id: 'message-${_nextId++}',
      conversationId: c.id,
      senderId: userId,
      text: text.trim(),
      sentAt: _now,
    );
    _messages.add(message);
    _notify();
    return message;
  }

  @override
  Future<void> markRead(String conversationId, {required String userId}) async {
    _mine(conversationId, userId);
    var changed = false;
    for (var i = 0; i < _messages.length; i++) {
      final m = _messages[i];
      // Only messages to me: my own are read by the other person.
      if (m.conversationId == conversationId && m.isUnreadFor(userId)) {
        _messages[i] = m.read(_now);
        changed = true;
      }
    }
    if (changed) _notify();
  }

  void dispose() => _changes.close();
}
