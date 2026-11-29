import 'package:etkinlik_organizatoru/features/memory_stories/presentation/memory_stories_export.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('ASCII file names, numbered from 1', () {
    expect(
      memoryStoryFileName("Selin'in Doğum Günü", 0),
      'selinin-dogum-gunu-ani-hikayesi-1.png',
    );
    expect(
      memoryStoryFileName('Belgrad Ormanı Pikniği', 6),
      'belgrad-ormani-piknigi-ani-hikayesi-7.png',
    );
    expect(memoryStoryFileName('🎉', 1), 'etkinlik-ani-hikayesi-2.png');
  });
}
