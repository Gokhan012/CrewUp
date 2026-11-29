import '../../../core/money.dart';
import '../domain/event.dart';
import '../domain/event_member.dart';

// Seeded users from fake_auth_seed.dart.
const _ece = 'user-1';
const _mert = 'user-2';
const _selin = 'user-3';
const _berk = 'user-4';

/// Seed events relative to [now]. Every seeded user owns at least one event,
/// said yes to one and has one pending invite. Events with a chosen time
/// point at a poll option that fake_poll_seed.dart creates with that time.
({List<Event> events, List<EventMember> members}) fakeSeedEvents(DateTime now) {
  final today = DateTime(now.year, now.month, now.day);
  DateTime daysAgo(int days) => today.subtract(Duration(days: days));
  DateTime inDays(int days, int hour, [int minute = 0]) =>
      today.add(Duration(days: days, hours: hour, minutes: minute));

  final events = [
    Event(
      id: 'event-1',
      ownerId: _ece,
      title: 'Belgrad Ormanı Pikniği',
      description: 'Mangal, top ve bol sohbet. Herkes bir şey getirsin!',
      location: 'Belgrad Ormanı, Neşet Suyu',
      category: EventCategory.picnic,
      budgetPerPerson: const Money.lira(600),
      inviteCode: 'PKN4X7',
      createdAt: daysAgo(6),
      chosenOptionId: 'option-1-1',
      chosenTime: inDays(4, 11),
    ),
    Event(
      id: 'event-2',
      ownerId: _mert,
      title: 'Abant Kampı',
      description: 'İki gece çadır kampı. Uyku tulumunu unutma.',
      location: 'Abant Gölü',
      category: EventCategory.camp,
      budgetPerPerson: const Money.lira(1500),
      inviteCode: 'KMP8R2',
      createdAt: daysAgo(5),
    ),
    Event(
      id: 'event-3',
      ownerId: _selin,
      title: 'Selin\'in Doğum Günü',
      location: 'Moda, Kadıköy',
      category: EventCategory.birthday,
      budgetPerPerson: const Money.lira(700),
      inviteCode: 'DGN5T3',
      createdAt: daysAgo(4),
      chosenOptionId: 'option-3-1',
      chosenTime: inDays(10, 19, 30),
    ),
    Event(
      id: 'event-4',
      ownerId: _berk,
      title: 'Film Gecesi',
      description: 'Bilim kurgu maratonu, patlamış mısır bizden.',
      location: 'Berk\'in evi',
      category: EventCategory.movieNight,
      inviteCode: 'FMG9Q6',
      createdAt: daysAgo(3),
    ),
    Event(
      id: 'event-5',
      ownerId: _mert,
      title: 'Ev Partisi',
      location: 'Beşiktaş',
      category: EventCategory.houseParty,
      budgetPerPerson: const Money.lira(800),
      inviteCode: 'EVP3W8',
      createdAt: daysAgo(30),
      status: EventStatus.finished,
      // Marked finished two days ago, so its memory stories are still "new".
      finishedAt: daysAgo(2),
      chosenOptionId: 'option-5-1',
      chosenTime: daysAgo(20).add(const Duration(hours: 21)),
    ),
  ];

  EventMember member(String eventId, String userId, Rsvp rsvp, int ago) =>
      EventMember(
        eventId: eventId,
        userId: userId,
        role: MemberRole.member,
        rsvp: rsvp,
        joinedAt: daysAgo(ago),
      );
  EventMember owner(Event event) => EventMember(
    eventId: event.id,
    userId: event.ownerId,
    role: MemberRole.owner,
    rsvp: Rsvp.yes,
    joinedAt: event.createdAt,
  );

  final members = [
    owner(events[0]),
    member('event-1', _mert, Rsvp.yes, 5),
    member('event-1', _berk, Rsvp.yes, 5),
    member('event-1', _selin, Rsvp.pending, 4),
    owner(events[1]),
    member('event-2', _selin, Rsvp.yes, 4),
    member('event-2', _berk, Rsvp.maybe, 3),
    member('event-2', _ece, Rsvp.pending, 2),
    owner(events[2]),
    member('event-3', _ece, Rsvp.yes, 3),
    member('event-3', _mert, Rsvp.no, 3),
    member('event-3', _berk, Rsvp.pending, 2),
    owner(events[3]),
    member('event-4', _ece, Rsvp.maybe, 2),
    member('event-4', _mert, Rsvp.pending, 1),
    owner(events[4]),
    member('event-5', _ece, Rsvp.yes, 29),
    member('event-5', _berk, Rsvp.yes, 29),
  ];

  return (events: events, members: members);
}
