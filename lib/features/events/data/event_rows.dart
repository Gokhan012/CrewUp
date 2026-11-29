import '../../../core/money.dart';
import '../domain/event.dart';
import '../domain/event_draft.dart';
import '../domain/event_member.dart';
import 'event_repository.dart';

/// Pure row <-> model mapping for `events`, `event_members` and the
/// invite preview function. Timestamps arrive in UTC and become local.
abstract final class EventRows {
  static DateTime? _time(Object? value) =>
      value == null ? null : DateTime.parse(value as String).toLocal();

  static EventCategory category(Object? value) => EventCategory.values
      .firstWhere((c) => c.name == value, orElse: () => EventCategory.other);

  static Event event(Map<String, dynamic> row) {
    final budget = row['budget_per_person'] as num?;
    final finishedAt = _time(row['finished_at']);
    return Event(
      id: row['id'] as String,
      ownerId: row['owner_id'] as String,
      title: row['title'] as String,
      description: row['description'] as String?,
      location: row['location'] as String?,
      category: category(row['category']),
      inviteCode: row['invite_code'] as String,
      createdAt: _time(row['created_at'])!,
      status: finishedAt == null ? EventStatus.planned : EventStatus.finished,
      finishedAt: finishedAt,
      chosenOptionId: row['chosen_option_id'] as String?,
      chosenTime: _time(row['chosen_time']),
      budgetPerPerson: budget == null ? null : Money(budget.toInt()),
    );
  }

  static EventMember member(Map<String, dynamic> row) => EventMember(
    eventId: row['event_id'] as String,
    userId: row['user_id'] as String,
    role: MemberRole.values.byName(row['role'] as String),
    rsvp: Rsvp.values.byName(row['rsvp'] as String),
    joinedAt: _time(row['joined_at'])!,
  );

  /// A row of get_event_preview_by_code.
  static EventInvitePreview preview(Map<String, dynamic> row) =>
      EventInvitePreview(
        eventId: row['event_id'] as String?,
        title: row['title'] as String,
        category: category(row['category']),
        ownerName: (row['owner_name'] as String?) ?? '',
        memberCount: (row['member_count'] as num?)?.toInt() ?? 0,
      );

  /// Parameters of create_event.
  static Map<String, dynamic> createParams(EventDraft draft) => {
    'p_title': draft.title,
    'p_description': draft.description,
    'p_location': draft.location,
    'p_category': draft.category.name,
    'p_budget_per_person': draft.budgetPerPerson?.kurus,
  };

  /// Columns the owner may update (see the grants in 0002_events.sql).
  static Map<String, dynamic> updateValues(EventDraft draft) => {
    'title': draft.title,
    'description': draft.description,
    'location': draft.location,
    'category': draft.category.name,
    'budget_per_person': draft.budgetPerPerson?.kurus,
  };
}
