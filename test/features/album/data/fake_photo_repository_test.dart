import 'dart:math';

import 'package:etkinlik_organizatoru/features/album/data/fake_photo_repository.dart';
import 'package:etkinlik_organizatoru/features/album/domain/memories.dart';
import 'package:etkinlik_organizatoru/features/album/domain/photo.dart';
import 'package:etkinlik_organizatoru/features/album/domain/photo_failure.dart';
import 'package:etkinlik_organizatoru/features/auth/data/fake_user_store.dart';
import 'package:etkinlik_organizatoru/features/events/data/fake_event_repository.dart';
import 'package:etkinlik_organizatoru/features/events/domain/event.dart';
import 'package:etkinlik_organizatoru/features/events/domain/event_draft.dart';
import 'package:etkinlik_organizatoru/features/events/domain/event_member.dart';
import 'package:flutter_test/flutter_test.dart';

const ece = 'user-1'; // owner
const mert = 'user-2'; // yes
const selin = 'user-3'; // no
const berk = 'user-4'; // not a member

final now = DateTime(2026, 11, 23, 12);

List<PickedPhoto> _files(int n) => [
  for (var i = 0; i < n; i++)
    PickedPhoto(path: '/tmp/p$i.jpg', width: 1600, height: 1200),
];

void main() {
  late FakeEventRepository events;
  late FakePhotoRepository repo;
  late Event event;

  setUp(() async {
    events = FakeEventRepository(
      users: FakeUserStore(),
      delay: Duration.zero,
      random: Random(1),
      clock: () => now,
      seed: false,
    );
    repo = FakePhotoRepository(
      events: events,
      delay: Duration.zero,
      seed: false,
    );
    event = await events.createEvent(
      EventDraft(title: 'Piknik', category: EventCategory.picnic),
      userId: ece,
    );
    await events.joinByCode(event.inviteCode, userId: mert);
    await events.joinByCode(event.inviteCode, userId: selin);
    await events.setRsvp(event.id, Rsvp.no, userId: selin);
  });

  tearDown(() {
    repo.dispose();
    events.dispose();
  });

  Future<List<Photo>> photos() => repo.watchPhotos(event.id).first;

  test('members upload; photos keep path, size, uploader and time', () async {
    final added = await repo.addPhotos(event.id, _files(2), userId: mert);
    expect(added, hasLength(2));
    final first = added.first;
    expect(first.uploaderId, mert);
    expect(first.source, '/tmp/p0.jpg');
    expect((first.width, first.height), (1600, 1200));
    expect(first.createdAt, now);
    expect(first.isGenerated, isFalse);
    expect(await photos(), hasLength(2));
  });

  test('rsvp "no" can\'t upload, the owner can; non-members can\'t', () async {
    await expectLater(
      repo.addPhotos(event.id, _files(1), userId: selin),
      throwsA(isA<PhotoDeclinedMember>()),
    );
    await expectLater(
      repo.addPhotos(event.id, _files(1), userId: berk),
      throwsA(isA<PhotoMembersOnly>()),
    );
    await events.setRsvp(event.id, Rsvp.no, userId: ece);
    await repo.addPhotos(event.id, _files(1), userId: ece);
    expect(await photos(), hasLength(1));
  });

  test('at most 20 per upload', () async {
    await repo.addPhotos(event.id, _files(20), userId: ece);
    await expectLater(
      repo.addPhotos(event.id, _files(21), userId: ece),
      throwsA(isA<TooManyPhotosInUpload>()),
    );
  });

  test('at most 200 per event', () async {
    for (var i = 0; i < 9; i++) {
      await repo.addPhotos(event.id, _files(20), userId: ece);
    }
    await repo.addPhotos(event.id, _files(19), userId: mert);
    expect(await photos(), hasLength(199));
    await expectLater(
      repo.addPhotos(event.id, _files(2), userId: mert),
      throwsA(isA<AlbumFull>()),
    );
    await repo.addPhotos(event.id, _files(1), userId: mert);
    expect(await photos(), hasLength(200));
  });

  test('only the uploader deletes (not even the owner)', () async {
    final photo = (await repo.addPhotos(
      event.id,
      _files(1),
      userId: mert,
    )).single;
    await expectLater(
      repo.deletePhoto(photo.id, userId: ece),
      throwsA(isA<PhotoUploaderOnly>()),
    );
    await repo.deletePhoto(photo.id, userId: mert);
    expect(await photos(), isEmpty);
    await expectLater(
      repo.deletePhoto(photo.id, userId: mert),
      throwsA(isA<PhotoNotFound>()),
    );
  });

  test('recent photos follow membership', () async {
    await repo.addPhotos(event.id, _files(2), userId: ece);
    expect(await repo.watchRecentPhotosForUser(mert).first, hasLength(2));
    expect(await repo.watchRecentPhotosForUser(berk).first, isEmpty);

    final emissions = <int>[];
    final sub = repo
        .watchRecentPhotosForUser(berk)
        .listen((p) => emissions.add(p.length));
    await pumpEventQueue();
    await events.joinByCode(event.inviteCode, userId: berk);
    await pumpEventQueue();
    await sub.cancel();
    expect(emissions, [0, 2]);
  });

  group('seed', () {
    test('8 / 12 / 4 photos, Belgrad by 3 uploaders, all recent', () async {
      final seededEvents = FakeEventRepository(
        users: FakeUserStore(),
        delay: Duration.zero,
        clock: () => now,
      );
      final seeded = FakePhotoRepository(
        events: seededEvents,
        delay: Duration.zero,
      );
      final picnic = await seeded.watchPhotos('event-1').first;
      expect(picnic, hasLength(8));
      expect(picnic.map((p) => p.uploaderId).toSet(), hasLength(3));
      expect(await seeded.watchPhotos('event-5').first, hasLength(12));
      expect(await seeded.watchPhotos('event-3').first, hasLength(4));
      expect(await seeded.watchPhotos('event-2').first, isEmpty);

      final all = await seeded.watchRecentPhotosForUser(ece).first;
      expect(all.every((p) => p.isGenerated), isTrue);
      for (final p in all) {
        expect(seededEvents.findMembership(p.eventId, p.uploaderId), isNotNull);
      }
      // Ece is in all three events: 3 + 3 + 2 pairs... capped by the window.
      expect(recentStories(all, now).length, greaterThanOrEqualTo(7));
    });
  });
}
