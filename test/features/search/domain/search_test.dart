import 'package:etkinlik_organizatoru/features/events/domain/event.dart';
import 'package:etkinlik_organizatoru/features/events/domain/event_member.dart';
import 'package:etkinlik_organizatoru/features/search/domain/event_search.dart';
import 'package:etkinlik_organizatoru/features/search/domain/recent_searches.dart';
import 'package:flutter_test/flutter_test.dart';

final now = DateTime(2026, 11, 23, 10);
var _n = 0;

MyEvent _e(
  String title, {
  String? location,
  String? description,
  DateTime? time,
  EventCategory category = EventCategory.other,
  bool owner = false,
  EventStatus status = EventStatus.planned,
}) {
  final id = 'e${_n++}';
  return MyEvent(
    Event(
      id: id,
      ownerId: owner ? 'me' : 'x',
      title: title,
      location: location,
      description: description,
      category: category,
      inviteCode: 'ABCDEF',
      createdAt: DateTime(2026, 11, 1),
      status: status,
      chosenOptionId: time == null ? null : 'o$id',
      chosenTime: time,
    ),
    EventMember(
      eventId: id,
      userId: 'me',
      role: owner ? MemberRole.owner : MemberRole.member,
      rsvp: Rsvp.yes,
      joinedAt: DateTime(2026, 11, 1),
    ),
  );
}

List<String> titles(List<SearchResult> r) => [
  for (final x in r) x.item.event.title,
];

void main() {
  group('searchEvents', () {
    final belgrad = _e('Belgrad Ormanı Pikniği', location: 'Sarıyer');
    final kamp = _e(
      'Abant Kampı',
      location: 'Bolu',
      description: 'Belgrad yerine Abant',
    );
    final ilkbahar = _e('İlkbahar Şenliği', location: 'Kadıköy');
    final isik = _e('Işık Festivali');
    final all = [belgrad, kamp, ilkbahar, isik];

    test('case-insensitive substring, title highlight', () {
      final r = searchEvents(all, 'ORMAN', const SearchFilters(), now);
      expect(titles(r), ['Belgrad Ormanı Pikniği']);
      expect(r.single.titleMatch, (8, 13));
    });

    test('Turkish İ/I/ı/i', () {
      expect(
        titles(searchEvents(all, 'ilkbahar', const SearchFilters(), now)),
        ['İlkbahar Şenliği'],
      );
      expect(
        titles(searchEvents(all, 'İLKBAHAR', const SearchFilters(), now)),
        ['İlkbahar Şenliği'],
      );
      expect(titles(searchEvents(all, 'ışık', const SearchFilters(), now)), [
        'Işık Festivali',
      ]);
      expect(titles(searchEvents(all, 'IŞIK', const SearchFilters(), now)), [
        'Işık Festivali',
      ]);
      // No diacritic folding: "isik" is not "ışık".
      expect(searchEvents(all, 'isik', const SearchFilters(), now), isEmpty);
    });

    test('prefix before contains before location/description', () {
      final a = _e('Kamp ateşi');
      final b = _e('Yaz kampı');
      final c = _e('Piknik', location: 'Kamp alanı');
      final r = searchEvents([c, b, a], 'kamp', const SearchFilters(), now);
      expect(titles(r), ['Kamp ateşi', 'Yaz kampı', 'Piknik']);
      expect(r.last.titleMatch, isNull);
      // Description matches count too.
      expect(titles(searchEvents(all, 'belgrad', const SearchFilters(), now)), [
        'Belgrad Ormanı Pikniği',
        'Abant Kampı',
      ]);
    });

    test('ties: soonest chosen time first, no time last, then title', () {
      final late = _e('Parti B', time: DateTime(2026, 12, 10));
      final soon = _e('Parti C', time: DateTime(2026, 12, 1));
      final noTimeZ = _e('Parti Z');
      final noTimeA = _e('Parti Ç');
      final r = searchEvents(
        [noTimeZ, late, noTimeA, soon],
        'parti',
        const SearchFilters(),
        now,
      );
      expect(titles(r), ['Parti C', 'Parti B', 'Parti Ç', 'Parti Z']);
    });

    test('filters: category, status (effective), role', () {
      final mine = _e(
        'Benim piknik',
        owner: true,
        category: EventCategory.picnic,
      );
      final done = _e(
        'Eski piknik',
        category: EventCategory.picnic,
        status: EventStatus.finished,
      );
      final past = _e('Geçen hafta', time: DateTime(2026, 11, 10));
      final list = [mine, done, past, kamp];
      expect(
        titles(
          searchEvents(
            list,
            '',
            const SearchFilters(categories: {EventCategory.picnic}),
            now,
          ),
        ),
        ['Benim piknik', 'Eski piknik'],
      );
      expect(
        titles(
          searchEvents(
            list,
            '',
            const SearchFilters(status: StatusFilter.finished),
            now,
          ),
        ),
        ['Geçen hafta', 'Eski piknik'],
      );
      expect(
        titles(
          searchEvents(
            list,
            '',
            const SearchFilters(role: RoleFilter.owned),
            now,
          ),
        ),
        ['Benim piknik'],
      );
      expect(
        searchEvents(
          list,
          '',
          const SearchFilters(role: RoleFilter.joined),
          now,
        ).length,
        3,
      );
      expect(const SearchFilters().isEmpty, isTrue);
    });
  });

  group('recent searches', () {
    test('newest first, deduplicated case-insensitively, capped at 8', () {
      var list = <String>[];
      for (final q in ['kamp', 'Piknik', ' KAMP ', '', 'İzmir', 'izmir']) {
        list = addRecentSearch(list, q);
      }
      expect(list, ['izmir', 'KAMP', 'Piknik']);
      for (var i = 0; i < 10; i++) {
        list = addRecentSearch(list, 'q$i');
      }
      expect(list, hasLength(8));
      expect(list.first, 'q9');
    });

    test('remove', () {
      expect(removeRecentSearch(['a', 'b'], 'a'), ['b']);
    });
  });
}
