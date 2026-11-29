import '../domain/photo.dart';

// Seeded users from fake_auth_seed.dart.
const _ece = 'user-1';
const _mert = 'user-2';
const _selin = 'user-3';
const _berk = 'user-4';

/// Seed photos relative to [now]. They have no real image: the source is
/// `generated:<seed>` and the app paints an original abstract placeholder.
/// Belgrad Ormanı Pikniği: 8 photos by Ece, Mert and Berk; Ev Partisi: 12;
/// Selin'in Doğum Günü: 4. Spread over the last days so relative times
/// differ ("12 dk önce", "22 sa önce", "3 gün önce").
List<Photo> fakeSeedPhotos(DateTime now) {
  final photos = <Photo>[];
  var seed = 0;

  void add(String eventId, String uploader, List<Duration> agos) {
    for (final ago in agos) {
      seed++;
      final portrait = seed % 3 != 0;
      photos.add(
        Photo(
          id: 'photo-${eventId.split('-').last}-$seed',
          eventId: eventId,
          uploaderId: uploader,
          source: Photo.generatedSource(seed),
          width: portrait ? 1080 : 1600,
          height: portrait ? 1600 : 1080,
          createdAt: now.subtract(ago),
        ),
      );
    }
  }

  Duration m(int minutes) => Duration(minutes: minutes);
  Duration h(int hours) => Duration(hours: hours);
  Duration d(int days, [int hours = 0]) => Duration(days: days, hours: hours);

  add('event-1', _ece, [m(30), m(20), m(12)]);
  add('event-1', _mert, [h(23), h(22), h(22) - m(10)]);
  add('event-1', _berk, [d(2, 3), d(2, 1)]);

  add('event-5', _mert, [d(3, 6), d(3, 5), d(3, 4), d(3, 3), d(3, 2)]);
  add('event-5', _ece, [d(4, 2), d(4, 1), d(4), d(3, 23)]);
  add('event-5', _berk, [d(5, 4), d(5, 3), d(5, 2)]);

  add('event-3', _selin, [d(1, 5), d(1, 4)]);
  add('event-3', _ece, [h(8), h(7)]);

  return photos;
}
