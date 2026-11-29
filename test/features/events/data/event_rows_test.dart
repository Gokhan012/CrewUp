import 'package:etkinlik_organizatoru/core/money.dart';
import 'package:etkinlik_organizatoru/features/auth/data/supabase_auth_mapping.dart';
import 'package:etkinlik_organizatoru/features/events/data/event_rows.dart';
import 'package:etkinlik_organizatoru/features/events/domain/event.dart';
import 'package:etkinlik_organizatoru/features/events/domain/event_draft.dart';
import 'package:etkinlik_organizatoru/features/events/domain/event_member.dart';
import 'package:flutter_test/flutter_test.dart';

Map<String, dynamic> _eventRow({
  String category = 'picnic',
  Object? finishedAt,
  Object? chosenTime,
  Object? chosenOption,
  Object? budget,
  Object? description,
  Object? location,
}) => {
  'id': '5d1c2f9e-0000-4000-8000-000000000001',
  'owner_id': '5d1c2f9e-0000-4000-8000-0000000000aa',
  'title': 'Belgrad Ormanı Pikniği',
  'description': description,
  'location': location,
  'category': category,
  'invite_code': 'PKN4X7',
  'budget_per_person': budget,
  'chosen_option_id': chosenOption,
  'chosen_time': chosenTime,
  'finished_at': finishedAt,
  'created_at': '2026-11-20T07:30:00+00:00',
};

void main() {
  group('events', () {
    test('full row with timestamps converted to local time', () {
      final event = EventRows.event(
        _eventRow(
          description: 'Mangal',
          location: 'Sarıyer',
          budget: 60000,
          chosenOption: '5d1c2f9e-0000-4000-8000-0000000000bb',
          chosenTime: '2026-11-27T08:00:00+00:00',
          finishedAt: '2026-11-28T09:00:00Z',
        ),
      );
      expect(event.id, '5d1c2f9e-0000-4000-8000-000000000001');
      expect(event.ownerId, '5d1c2f9e-0000-4000-8000-0000000000aa');
      expect(event.title, 'Belgrad Ormanı Pikniği');
      expect(event.description, 'Mangal');
      expect(event.location, 'Sarıyer');
      expect(event.category, EventCategory.picnic);
      expect(event.inviteCode, 'PKN4X7');
      expect(event.budgetPerPerson, const Money(60000));
      expect(event.createdAt, DateTime.utc(2026, 11, 20, 7, 30).toLocal());
      expect(event.createdAt.isUtc, isFalse);
      expect(event.chosenOptionId, '5d1c2f9e-0000-4000-8000-0000000000bb');
      expect(event.chosenTime, DateTime.utc(2026, 11, 27, 8).toLocal());
      expect(event.status, EventStatus.finished);
      expect(event.finishedAt, DateTime.utc(2026, 11, 28, 9).toLocal());
    });

    test('nullable fields', () {
      final event = EventRows.event(_eventRow());
      expect(event.description, isNull);
      expect(event.location, isNull);
      expect(event.budgetPerPerson, isNull);
      expect(event.chosenOptionId, isNull);
      expect(event.chosenTime, isNull);
      expect(event.finishedAt, isNull);
      expect(event.status, EventStatus.planned);
    });

    test('every category name round-trips; unknown falls back to other', () {
      for (final c in EventCategory.values) {
        expect(EventRows.event(_eventRow(category: c.name)).category, c);
      }
      expect(EventRows.category('kamp'), EventCategory.other);
    });

    test('create params and update values', () {
      final draft = EventDraft(
        title: '  Kamp ',
        description: ' ',
        location: 'Abant',
        category: EventCategory.houseParty,
        budgetPerPerson: const Money(150000),
      );
      expect(EventRows.createParams(draft), {
        'p_title': 'Kamp',
        'p_description': null,
        'p_location': 'Abant',
        'p_category': 'houseParty',
        'p_budget_per_person': 150000,
      });
      expect(EventRows.updateValues(draft), {
        'title': 'Kamp',
        'description': null,
        'location': 'Abant',
        'category': 'houseParty',
        'budget_per_person': 150000,
      });
    });
  });

  group('members', () {
    test('every role and rsvp value', () {
      for (final role in MemberRole.values) {
        for (final rsvp in Rsvp.values) {
          final member = EventRows.member({
            'event_id': 'e',
            'user_id': 'u',
            'role': role.name,
            'rsvp': rsvp.name,
            'joined_at': '2026-11-21T10:00:00.123456+00:00',
          });
          expect(member.role, role);
          expect(member.rsvp, rsvp);
          expect(member.eventId, 'e');
          expect(member.userId, 'u');
          expect(
            member.joinedAt,
            DateTime.utc(2026, 11, 21, 10, 0, 0, 123, 456).toLocal(),
          );
        }
      }
    });
  });

  group('preview', () {
    test('non-member: no event id', () {
      final preview = EventRows.preview({
        'event_id': null,
        'title': 'Film Gecesi',
        'category': 'movieNight',
        'owner_name': 'Berk Şahin',
        'member_count': 3,
        'is_member': false,
      });
      expect(preview.eventId, isNull);
      expect(preview.title, 'Film Gecesi');
      expect(preview.category, EventCategory.movieNight);
      expect(preview.ownerName, 'Berk Şahin');
      expect(preview.memberCount, 3);
    });

    test('member: event id present', () {
      final preview = EventRows.preview({
        'event_id': 'e1',
        'title': 'Kamp',
        'category': 'camp',
        'owner_name': null,
        'member_count': 1,
        'is_member': true,
      });
      expect(preview.eventId, 'e1');
      expect(preview.ownerName, '');
    });
  });

  group('profiles', () {
    test('row with and without avatar', () {
      final user = appUserFromProfileRow({
        'id': 'u1',
        'full_name': 'Şule Işık',
        'avatar_url': null,
        'created_at': '2026-11-20T07:30:00+00:00',
      });
      expect(user.id, 'u1');
      expect(user.fullName, 'Şule Işık');
      expect(user.email, '');
      expect(user.avatarUrl, isNull);
      expect(
        appUserFromProfileRow({
          'id': 'u1',
          'full_name': 'Şule',
          'avatar_url': 'https://x/a.jpg',
        }, email: 'sule@ornek.com').avatarUrl,
        'https://x/a.jpg',
      );
    });

    test('auth user: metadata name or the e-mail before @', () {
      expect(
        appUserFromAuth(
          id: 'u1',
          email: 'ece@ornek.com',
          metadata: {'full_name': ' Ece Yıldız '},
        ).fullName,
        'Ece Yıldız',
      );
      expect(
        appUserFromAuth(
          id: 'u1',
          email: 'ece@ornek.com',
          metadata: {},
        ).fullName,
        'ece',
      );
      expect(appUserFromAuth(id: 'u1', email: null).email, '');
    });
  });
}
