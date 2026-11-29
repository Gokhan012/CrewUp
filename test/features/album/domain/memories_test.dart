import 'package:etkinlik_organizatoru/features/album/domain/memories.dart';
import 'package:etkinlik_organizatoru/features/album/domain/photo.dart';
import 'package:flutter_test/flutter_test.dart';

final now = DateTime(2026, 11, 23, 12);
var _n = 0;

Photo _photo(String event, String uploader, Duration ago) => Photo(
  id: 'p${_n++}',
  eventId: event,
  uploaderId: uploader,
  source: Photo.generatedSource(_n),
  width: 1080,
  height: 1600,
  createdAt: now.subtract(ago),
);

const _h = Duration(hours: 1);
const _d = Duration(days: 1);

void main() {
  test('one story per (event, uploader), photos oldest first', () {
    final a1 = _photo('e1', 'ece', _h * 3);
    final a2 = _photo('e1', 'ece', _h);
    final b1 = _photo('e1', 'mert', _h * 2);
    final c1 = _photo('e2', 'ece', _h * 5);
    final stories = recentStories([a2, b1, c1, a1], now);

    expect(stories.map((s) => (s.eventId, s.uploaderId)), [
      ('e1', 'ece'),
      ('e1', 'mert'),
      ('e2', 'ece'),
    ]);
    expect(stories.first.photos, [a1, a2]);
    expect(stories.first.latest, a2);
  });

  test('7-day window: older pairs and older photos drop out', () {
    final recent = _photo('e1', 'ece', _d * 6);
    final edge = _photo('e1', 'ece', _d * 7);
    final old = _photo('e1', 'ece', _d * 7 + const Duration(seconds: 1));
    final onlyOld = _photo('e2', 'mert', _d * 10);
    final stories = recentStories([recent, edge, old, onlyOld], now);

    expect(stories, hasLength(1));
    expect(stories.single.photos, [edge, recent]);
  });

  test('newest pair first, at most 10', () {
    final photos = [
      for (var i = 0; i < 12; i++) _photo('e$i', 'u', _h * (i + 1)),
    ];
    final stories = recentStories(photos.reversed.toList(), now);
    expect(stories, hasLength(10));
    expect(stories.map((s) => s.eventId), [for (var i = 0; i < 10; i++) 'e$i']);
  });

  test('story key changes when a new photo arrives', () {
    final first = recentStories([_photo('e1', 'ece', _h)], now).single.key;
    final second = recentStories([
      _photo('e1', 'ece', _h),
      _photo('e1', 'ece', Duration.zero),
    ], now).single.key;
    expect(first, isNot(second));
  });

  test('no photos, no stories', () {
    expect(recentStories(const [], now), isEmpty);
  });

  test('newestFirst', () {
    final old = _photo('e', 'u', _d);
    final fresh = _photo('e', 'u', _h);
    expect(newestFirst([old, fresh]), [fresh, old]);
  });

  test('generated source', () {
    final p = _photo('e', 'u', _h);
    expect(p.isGenerated, isTrue);
    expect(p.generatedSeed, isNotNull);
    final real = Photo(
      id: 'x',
      eventId: 'e',
      uploaderId: 'u',
      source: '/data/user/0/cache/a.jpg',
      width: 1,
      height: 1,
      createdAt: DateTime(2026),
    );
    expect(real.isGenerated, isFalse);
    expect(real.generatedSeed, isNull);
  });
}
