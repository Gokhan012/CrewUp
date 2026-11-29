import 'package:etkinlik_organizatoru/features/events/domain/event.dart';
import 'package:etkinlik_organizatoru/features/events/domain/event_draft.dart';
import 'package:etkinlik_organizatoru/features/events/domain/event_member.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('EventDraft validation', () {
    EventDraft draft({String title = 'Piknik', String? d, String? l}) =>
        EventDraft(
          title: title,
          description: d,
          location: l,
          category: EventCategory.picnic,
        );

    test('valid draft has no errors and trims input', () {
      final valid = draft(title: '  Piknik  ', d: '  ', l: ' Moda ');
      expect(valid.validate(), isEmpty);
      expect(valid.title, 'Piknik');
      expect(valid.description, isNull);
      expect(valid.location, 'Moda');
    });

    test('title: required, 3 to 60 characters', () {
      expect(draft(title: '   ').validate(), [EventFieldError.titleRequired]);
      expect(draft(title: 'ab').validate(), [EventFieldError.titleTooShort]);
      expect(draft(title: 'abc').validate(), isEmpty);
      expect(draft(title: 'ş' * 60).validate(), isEmpty);
      expect(draft(title: 'ş' * 61).validate(), [EventFieldError.titleTooLong]);
    });

    test('description up to 500, location up to 100', () {
      expect(draft(d: 'a' * 500).validate(), isEmpty);
      expect(draft(d: 'a' * 501).validate(), [
        EventFieldError.descriptionTooLong,
      ]);
      expect(draft(l: 'a' * 100).validate(), isEmpty);
      expect(draft(l: 'a' * 101).validate(), [EventFieldError.locationTooLong]);
    });

    test('lengths count code points (emoji = 1)', () {
      expect(draft(title: '🎉🎉🎉').validate(), isEmpty);
    });
  });

  group('home lists', () {
    final created = DateTime(2026, 1, 1);
    Event event(String id, {DateTime? time, EventStatus? status}) => Event(
      id: id,
      ownerId: 'o',
      title: id,
      category: EventCategory.other,
      inviteCode: 'ABCDEF',
      createdAt: created,
      chosenOptionId: time == null ? null : 'option-$id',
      chosenTime: time,
      status: status ?? EventStatus.planned,
    );
    MyEvent mine(Event e, Rsvp rsvp) => MyEvent(
      e,
      EventMember(
        eventId: e.id,
        userId: 'me',
        role: MemberRole.member,
        rsvp: rsvp,
        joinedAt: created,
      ),
    );

    final all = [
      mine(event('no-time'), Rsvp.yes),
      mine(event('late', time: DateTime(2026, 3, 1)), Rsvp.maybe),
      mine(event('early', time: DateTime(2026, 2, 1)), Rsvp.yes),
      mine(event('declined'), Rsvp.no),
      mine(event('invite'), Rsvp.pending),
      mine(event('done', status: EventStatus.finished), Rsvp.yes),
    ];

    test('upcoming: planned, yes or maybe, by time, no time last', () {
      expect(
        upcomingEvents(all, DateTime(2026, 1, 15)).map((e) => e.event.id),
        ['early', 'late', 'no-time'],
      );
    });

    test('pending invites', () {
      expect(pendingInvites(all).map((e) => e.event.id), ['invite']);
    });
  });

  group('effectiveStatus', () {
    final now = DateTime(2026, 11, 23, 12);
    Event event({DateTime? time, EventStatus status = EventStatus.planned}) =>
        Event(
          id: 'e',
          ownerId: 'o',
          title: 'Piknik',
          category: EventCategory.picnic,
          inviteCode: 'ABCDEF',
          createdAt: DateTime(2026, 11, 1),
          status: status,
          chosenOptionId: time == null ? null : 'option',
          chosenTime: time,
        );

    test('marked finished by the owner', () {
      expect(
        event(status: EventStatus.finished).effectiveStatus(now),
        EventStatus.finished,
      );
      expect(
        event(
          status: EventStatus.finished,
          time: DateTime(2026, 12, 1),
        ).effectiveStatus(now),
        EventStatus.finished,
      );
    });

    test('chosen time + 1 day in the past', () {
      expect(
        event(time: DateTime(2026, 11, 22, 11, 59)).effectiveStatus(now),
        EventStatus.finished,
      );
      // Exactly one day ago is not yet "past".
      expect(
        event(time: DateTime(2026, 11, 22, 12)).effectiveStatus(now),
        EventStatus.planned,
      );
      expect(
        event(time: DateTime(2026, 11, 23, 9)).effectiveStatus(now),
        EventStatus.planned,
      );
    });

    test('no time and not marked: planned', () {
      expect(event().effectiveStatus(now), EventStatus.planned);
      expect(event().isFinished(now), isFalse);
    });

    test('upcomingEvents leaves out events finished by time', () {
      final past = event(time: DateTime(2026, 11, 20));
      final list = [
        MyEvent(
          past,
          EventMember(
            eventId: 'e',
            userId: 'me',
            role: MemberRole.member,
            rsvp: Rsvp.yes,
            joinedAt: DateTime(2026, 11, 1),
          ),
        ),
      ];
      expect(upcomingEvents(list, now), isEmpty);
      expect(upcomingEvents(list, DateTime(2026, 11, 20, 12)), hasLength(1));
    });
  });
}
