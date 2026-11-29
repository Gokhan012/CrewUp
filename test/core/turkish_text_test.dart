import 'package:etkinlik_organizatoru/core/turkish_text.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('initials keep Turkish letters as written', () {
    expect(initialsOf('Ece Yıldız'), 'EY');
    expect(initialsOf('Şule Işık'), 'ŞI');
    expect(initialsOf('İlker  Çağlar Öztürk'), 'İÖ');
    expect(initialsOf('ırmak'), 'ı');
    expect(initialsOf('  '), '?');
  });

  group('turkishLowerCase', () {
    test('maps İ/I correctly', () {
      expect(turkishLowerCase('İçecek'), 'içecek');
      expect(turkishLowerCase('ISIK'), 'ısık');
      expect(turkishLowerCase('IŞIK'), 'ışık');
      expect(turkishLowerCase('ÇĞÖŞÜ'), 'çğöşü');
    });
  });

  group('normalizeTitle', () {
    test('same item written differently', () {
      expect(normalizeTitle('Mangal Kömürü'), 'mangal kömürü');
      expect(normalizeTitle('mangal  kömürü!'), 'mangal kömürü');
      expect(normalizeTitle('  MANGAL KÖMÜRÜ. '), 'mangal kömürü');
      expect(normalizeTitle('İçecek'), normalizeTitle('içecek'));
      // I → ı (not i); "ş" and "s" stay different letters.
      expect(normalizeTitle('ISIK'), 'ısık');
      expect(normalizeTitle('IŞIK'), normalizeTitle('ışık'));
      expect(normalizeTitle('Işık'), normalizeTitle('ışık'));
      expect(normalizeTitle("Selin'in pastası"), 'selinin pastası');
      expect(normalizeTitle('Tabak, bardak, peçete'), 'tabak bardak peçete');
    });

    test('different items stay different', () {
      expect(normalizeTitle('ISIK'), isNot(normalizeTitle('ışık')));
      expect(normalizeTitle('IŞIK'), isNot(normalizeTitle('ışıklar')));
      expect(normalizeTitle('sis'), isNot(normalizeTitle('şiş')));
    });
  });

  test('compareTurkish follows the Turkish alphabet', () {
    final names = [
      'Zeynep',
      'Çağla',
      'Ceren',
      'İpek',
      'Ilgın',
      'Ömer',
      'Oya',
      'Şule',
      'Selin',
      'ece',
      'Ece',
      'Ümit',
      'Uğur',
    ];
    names.sort(compareTurkish);
    expect(names, [
      'Ceren',
      'Çağla',
      'Ece',
      'ece',
      'Ilgın',
      'İpek',
      'Oya',
      'Ömer',
      'Selin',
      'Şule',
      'Uğur',
      'Ümit',
      'Zeynep',
    ]);
    expect(compareTurkish('Ece', 'Ece'), 0);
  });

  test('asciiSlug', () {
    expect(asciiSlug("Selin'in Doğum Günü"), 'selinin-dogum-gunu');
    expect(asciiSlug('Belgrad Ormanı Pikniği'), 'belgrad-ormani-piknigi');
    expect(asciiSlug('ÇİĞ KÖFTE & Şalgam!'), 'cig-kofte-salgam');
    expect(asciiSlug('  Ev Partisi  '), 'ev-partisi');
    expect(asciiSlug('🎉🎉'), 'etkinlik');
  });
}
