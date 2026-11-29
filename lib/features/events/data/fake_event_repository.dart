import 'dart:async';
import 'dart:math';

import '../../../core/watch_changes.dart';
import '../../auth/data/fake_user_store.dart';
import '../../notifications/data/fake_notification_store.dart';
import '../../notifications/domain/app_notification.dart';
import '../../notifications/domain/notification_recipients.dart';
import '../domain/event.dart';
import '../domain/event_draft.dart';
import '../domain/event_failure.dart';
import '../domain/event_member.dart';
import '../domain/invite_code.dart';
import 'event_repository.dart';
import 'fake_event_seed.dart';

/// In-memory [EventRepository] that enforces the same rules as the backend
/// (RLS policies and SQL functions). Data is lost on restart.
class FakeEventRepository implements EventRepository {
  FakeEventRepository({
    required this.users,
    this.delay = const Duration(milliseconds: 400),
    Random? random,
    DateTime Function()? clock,
    bool seed = true,
    this.notifications,
  }) : _random = random ?? Random.secure(),
       _now = clock ?? DateTime.now {
    if (seed) {
      final data = fakeSeedEvents(_now());
      _events.addAll(data.events);
      _members.addAll(data.members);
    }
  }

  /// Artificial latency on every write, so loading states are visible.
  final Duration delay;

  /// Accounts, for the owner name in invite previews.
  final FakeUserStore users;

  /// Notifications table written after mutations (the SQL triggers in the
  /// Supabase step); null in tests that don't need it.
  final FakeNotificationStore? notifications;
  final Random _random;
  final DateTime Function() _now;
  final List<Event> _events = [];
  final List<EventMember> _members = [];
  final List<void Function(String eventId, String userId)> _leaveGuards = [];
  final List<void Function(String eventId, String userId)> _leaveListeners = [];
  final _changes = StreamController<void>.broadcast();
  int _nextId = 1;

  @override
  Stream<List<MyEvent>> watchMyEvents(String userId) => _watch(
    () => [
      for (final m in _members.where((m) => m.userId == userId))
        MyEvent(_eventById(m.eventId)!, m),
    ],
  );

  @override
  Stream<Event?> watchEvent(String eventId) =>
      _watch(() => _eventById(eventId));

  @override
  Stream<List<EventMember>> watchMembers(String eventId) =>
      _watch(() => _members.where((m) => m.eventId == eventId).toList());

  @override
  Future<Event> createEvent(EventDraft draft, {required String userId}) async {
    await Future<void>.delayed(delay);
    _validate(draft);
    final now = _now();
    final event = Event(
      id: 'new-event-${_nextId++}',
      ownerId: userId,
      title: draft.title,
      description: draft.description,
      location: draft.location,
      category: draft.category,
      budgetPerPerson: draft.budgetPerPerson,
      inviteCode: InviteCode.generateUnique(
        _random,
        (code) => _events.any((e) => e.inviteCode == code),
      ),
      createdAt: now,
    );
    _events.add(event);
    _members.add(
      EventMember(
        eventId: event.id,
        userId: userId,
        role: MemberRole.owner,
        rsvp: Rsvp.yes,
        joinedAt: now,
      ),
    );
    _notify();
    return event;
  }

  @override
  Future<Event> updateEvent(
    String eventId,
    EventDraft draft, {
    required String userId,
  }) async {
    await Future<void>.delayed(delay);
    final event = _ownedEvent(eventId, userId);
    _validate(draft);
    final updated = event.copyWith(
      title: draft.title,
      description: () => draft.description,
      location: () => draft.location,
      category: draft.category,
      budgetPerPerson: () => draft.budgetPerPerson,
    );
    _events[_events.indexOf(event)] = updated;
    _notify();
    return updated;
  }

  @override
  Future<void> deleteEvent(String eventId, {required String userId}) async {
    await Future<void>.delayed(delay);
    final event = _ownedEvent(eventId, userId);
    _events.remove(event);
    _members.removeWhere((m) => m.eventId == eventId);
    notifications?.removeEvent(eventId);
    _notify();
  }

  @override
  Future<Event> setFinished(
    String eventId, {
    required bool finished,
    required String userId,
  }) async {
    await Future<void>.delayed(delay);
    final event = _ownedEvent(eventId, userId);
    final updated = event.copyWith(
      status: finished ? EventStatus.finished : EventStatus.planned,
      finishedAt: () => finished ? _now() : null,
    );
    _events[_events.indexOf(event)] = updated;
    _notify();
    if (finished && event.status != EventStatus.finished) {
      notify(
        NotificationType.eventFinished,
        eventId,
        userId,
        NotificationRecipients.eventFinished(membersOf(eventId), userId),
      );
    }
    return updated;
  }

  @override
  Future<EventInvitePreview> findByInviteCode(String code) async {
    await Future<void>.delayed(delay);
    final event = _eventByCode(code);
    return EventInvitePreview(
      eventId: event.id,
      title: event.title,
      category: event.category,
      ownerName: users.byId(event.ownerId)?.fullName ?? '',
      memberCount: _members.where((m) => m.eventId == event.id).length,
    );
  }

  @override
  Future<EventMember> joinByCode(String code, {required String userId}) async {
    await Future<void>.delayed(delay);
    final event = _eventByCode(code);
    final existing = _membership(event.id, userId);
    if (existing != null) return existing;
    final member = EventMember(
      eventId: event.id,
      userId: userId,
      role: MemberRole.member,
      rsvp: Rsvp.pending,
      joinedAt: _now(),
    );
    _members.add(member);
    _notify();
    notify(
      NotificationType.memberJoined,
      event.id,
      userId,
      NotificationRecipients.memberJoined(membersOf(event.id), userId),
    );
    return member;
  }

  @override
  Future<void> setRsvp(
    String eventId,
    Rsvp rsvp, {
    required String userId,
  }) async {
    await Future<void>.delayed(delay);
    final member = _membership(eventId, userId);
    if (member == null) throw const NotEventMember();
    _members[_members.indexOf(member)] = member.copyWith(rsvp: rsvp);
    _notify();
    if (member.rsvp != rsvp) {
      notify(
        NotificationType.rsvpChanged,
        eventId,
        userId,
        NotificationRecipients.rsvpChanged(membersOf(eventId), userId),
        {NotificationParams.rsvp: rsvp.name},
      );
    }
  }

  @override
  Future<void> leaveEvent(String eventId, {required String userId}) async {
    await Future<void>.delayed(delay);
    final member = _membership(eventId, userId);
    if (member == null) throw const NotEventMember();
    if (member.isOwner) throw const OwnerCannotLeave();
    for (final guard in _leaveGuards) {
      guard(eventId, userId);
    }
    _members.remove(member);
    for (final listener in _leaveListeners) {
      listener(eventId, userId);
    }
    notifications?.removeRecipientInEvent(eventId, userId);
    _notify();
  }

  void dispose() => _changes.close();

  // --- Shared with the other fakes (in the backend these are tables of the
  // same database, so e.g. the poll can update the event row). ---

  /// The fake backend's clock.
  DateTime now() => _now();

  /// Writes one notification per recipient, like a SQL trigger.
  void notify(
    NotificationType type,
    String eventId,
    String actorId,
    List<String> recipients, [
    Map<String, Object> params = const {},
  ]) => notifications?.add(
    type: type,
    eventId: eventId,
    actorId: actorId,
    recipients: recipients,
    createdAt: _now(),
    params: params,
  );

  /// Fires after every change to events or memberships.
  Stream<void> get changes => _changes.stream;

  Event? findEvent(String eventId) => _eventById(eventId);

  EventMember? findMembership(String eventId, String userId) =>
      _membership(eventId, userId);

  /// Ids of the events [userId] is a member of.
  List<String> memberEventIds(String userId) => [
    for (final m in _members)
      if (m.userId == userId) m.eventId,
  ];

  List<EventMember> membersOf(String eventId) =>
      _members.where((m) => m.eventId == eventId).toList();

  /// Adds [userId] as a member who hasn't answered yet (rsvp pending), as
  /// when they join by code. Used by the fake friends feature to invite
  /// friends; does nothing for existing members.
  void addInvitedMember(String eventId, String userId) {
    if (_eventById(eventId) == null || _membership(eventId, userId) != null) {
      return;
    }
    _members.add(
      EventMember(
        eventId: eventId,
        userId: userId,
        role: MemberRole.member,
        rsvp: Rsvp.pending,
        joinedAt: _now(),
      ),
    );
    _notify();
  }

  /// Checks run before a member leaves; a guard throws an [EventFailure]
  /// to block it (the expenses fake blocks a non-zero balance).
  void addLeaveGuard(void Function(String eventId, String userId) guard) =>
      _leaveGuards.add(guard);

  /// Runs after a member left, like the cleanup in leave_event
  /// (0004_tasks.sql): the poll drops their votes, tasks get unassigned.
  void addLeaveListener(void Function(String eventId, String userId) l) =>
      _leaveListeners.add(l);

  /// Sets or clears the chosen poll option and its time together.
  void setChosenOption(String eventId, {String? optionId, DateTime? time}) {
    final event = _eventById(eventId);
    if (event == null) return;
    _events[_events.indexOf(event)] = event.copyWith(
      chosenOptionId: () => optionId,
      chosenTime: () => time,
    );
    _notify();
  }

  // --- helpers ---

  /// Emits [read]'s current value on listen and after every change.
  Stream<T> _watch<T>(T Function() read) =>
      watchChanges([_changes.stream], read);

  void _notify() => _changes.add(null);

  Event? _eventById(String id) {
    for (final event in _events) {
      if (event.id == id) return event;
    }
    return null;
  }

  Event _eventByCode(String input) {
    final code = InviteCode.normalize(input);
    for (final event in _events) {
      if (event.inviteCode == code) return event;
    }
    throw const EventNotFound();
  }

  EventMember? _membership(String eventId, String userId) {
    for (final member in _members) {
      if (member.eventId == eventId && member.userId == userId) return member;
    }
    return null;
  }

  Event _ownedEvent(String eventId, String userId) {
    final event = _eventById(eventId);
    if (event == null) throw const EventNotFound();
    if (!event.isOwnedBy(userId)) throw const NotEventOwner();
    return event;
  }

  void _validate(EventDraft draft) {
    final errors = draft.validate();
    if (errors.isNotEmpty) throw InvalidEventInput(errors);
  }
}
