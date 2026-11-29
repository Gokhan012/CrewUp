**Etkinlik Organizatörü**

Mobil Uygulama Geliştirme Dersi Dönem Projesi

**Ders:** Mobil Uygulama Geliştirme (Bilgisayar Mühendisliği)

**Ekip:** 2 kişi

**Süre:** 10 hafta

1\. Proje Özeti

Etkinlik organizatörü; arkadaş buluşması, piknik, doğum günü, kamp gibi etkinliklerin planlanmasından bitişine kadar her şeyi tek uygulamada toplayan bir mobil uygulamadır.

Bugün bu iş için genellikle dört ayrı araç kullanılıyor: WhatsApp grubu (iletişim), Doodle (zaman oylaması), Splitwise (masraf paylaşımı) ve ortak bir albüm (fotoğraflar). Bu uygulama hepsini tek akışta birleştirir ve etkinlik bitince katılımcılara paylaşılabilir "Anı Hikâyeleri" sunar.

> *Etkinlik organizatörü, bir buluşmanın davetinden fotoğraflarına kadar tüm sürecini tek uygulamada toplar. Katılımcılar zamanı oylar, kimin ne getireceği paylaşılır, masraflar adil şekilde bölüşülür ve etkinlik bittiğinde herkesin paylaşabileceği Anı Hikâyeleri oluşur.*

2\. Çekirdek Özellikler (MVP)

Aşağıdaki altı özellik projenin temelidir. Ekstra özelliklere ancak bunlar çalışır hale geldikten sonra geçilir.

2.1 Etkinlik oluşturma ve davet

- Etkinlik oluşturma (ad, açıklama, yer)

- Davet kodu veya paylaşılabilir link ile katılım

- Katılım yanıtı: Evet / Hayır / Belki

2.2 Zaman oylaması

- Birkaç tarih ve saat seçeneği ekleme

- Katılımcıların oy vermesi

- Kazanan zamanın seçilmesi

2.3 Görev dağılımı

- "Kim ne getiriyor" listesi

- Görevi üstlenme ve tamamlandı olarak işaretleme

2.4 Masraf paylaşımı

- Harcamaları kalem kalem girip kişilere bölüştürme (eşit veya özel bölüşüm)

- Kişi bazlı bakiye hesabı

- Borç sadeleştirme: en az sayıda transferle "kim kime ne kadar borçlu" listesi

- Ödendi işaretleme

2.5 Fotoğraf albümü

- Basit yükleme, listeleme ve görüntüleme

2.6 Özet ekranı

- Katılımcılar, toplam masraf, kim ne getirdi ve albüm tek ekranda toplanır

3\. Ekstra Eklenecek Özellikler

Uygulamanın sıradan bir Splitwise klonu gibi görünmemesi için çekirdek özelliklerin üzerine eklenecek özgünlük katmanı. Hepsi mevcut verileri birbirine bağlayan, kapsamı büyütmeyen eklerdir.

3.1 Öncelikli ekstralar (planlanan)

**Anı Hikâyeleri (ana ekstra)**

Etkinlik bitince kaydırmalı hikâye kartları (Anı Hikâyeleri) oluşur. Kartlar Instagram story boyutunda görsel olarak paylaşılabilir. Örnek kartlar:

- En çok fotoğraf çeken kişi

- En cömert katılımcı

- Toplam harcama

- Kim kaç şey getirdi

- Kazanan zaman dilimi

**Neden:** Sunumda en çok göze çarpan özelliktir. Gerekli veri (masraflar, görevler, oylar, fotoğraflar) zaten uygulamada bulunduğu için ekstra backend gerektirmez; özet ekranının görsel olarak cilalanmış halidir.

**Etkinlik şablonları**

Piknik, kamp, doğum günü, ev partisi ve film gecesi için hazır görev listesi ve tahmini bütçe. Kullanıcıya ilk dakikadan değer katar, uygulaması birkaç saatlik iştir.

**Hafif görev uyarıları**

Küçük bir kontrol kodu ile uygulamanın "akıllı" olduğu izlenimini veren iki basit uyarı:

- "Bu kategoride kimse görev almamış"

- "Aynı şeyi iki kişi getiriyor"

3.2 Zaman kalırsa eklenebilecek ek fikirler

Aşağıdaki fikirler Anı Hikâyeleri'ne alternatif ya da ek olarak değerlendirilebilir. Efor tahminleri yaklaşıktır.

| **Fikir**                              | **Ne yapar**                                                                                                                                                                                                                                                  | **Efor**                          |
|----------------------------------------|---------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------|-----------------------------------|
| **Hava durumuna duyarlı planlama**     | Ücretsiz bir hava durumu API'si (örneğin Open-Meteo) ile etkinlik tarihi için tahmin çeker. Yağmur ihtimali yüksekse görev listesine "Şemsiye/çadır getiren yok", "Yedek mekân belirleyin" gibi öneriler ekler; oylamada her tarihin yanında tahmin gösterir. | Düşük-orta                        |
| **Etkinlik günü modu**                 | Etkinlik günü uygulama farklı bir ekrana geçer: kalan görevler, "geldim" işareti, tek dokunuşla hızlı masraf ekleme, "yoldayım" bildirimi.                                                                                                                    | Orta                              |
| **Fotoğraf anı kapsülü**               | Albüm etkinlik sırasında herkese kapalıdır, sadece yükleme yapılır. Etkinlik bittikten sonra bildirimle herkese birden açılır. Fotoğraflar EXIF saatine göre zaman çizelgesine dizilebilir.                                                                   | Düşük-orta                        |
| **Tam görev dengeleyici**              | Diyet/alerji profili ile "Menüde vegan seçenek yok", "Fıstık alerjisi olan biri var" gibi uyarılar; geçmiş etkinliklere bakarak adalet göstergesi.                                                                                                            | Orta                              |
| **Oyunlaştırma ve rozetler**           | "Zamanında ödeyen", "Fotoğraf ustası" gibi rozetler ve profilde etkinlik geçmişi.                                                                                                                                                                             | Düşük                             |
| **IBAN kopyala ve ödeme hatırlatması** | Borç listesinde IBAN kopyalama butonu, ödendi işareti ve nazik hatırlatma bildirimi.                                                                                                                                                                          | Düşük                             |
| **Takvimden müsaitlik önerisi**        | Cihaz takvimindeki müsait/meşgul bilgisine bakıp herkesin boş olduğu saatleri önerir. Etkinlik detayları okunmaz, yalnızca doluluk bilgisi kullanılır.                                                                                                        | Orta-yüksek (izin yönetimi riski) |
| **Offline-first masraf girişi**        | İnternetin çekmediği ortamlarda (kamp, piknik) masraf girişi çevrimdışı çalışır, bağlantı gelince senkronize olur.                                                                                                                                            | Yüksek (senkronizasyon riski)     |

**Önerilen kombinasyon:** Anı Hikâyeleri + etkinlik şablonları + hafif görev uyarıları. Anı Hikâyeleri'ni başka bir özellikle değiştirmek isterseniz hava durumuna duyarlı planlama ve etkinlik günü modu en dengeli ikilidir. Takvim entegrasyonu ve offline-first, 2 kişilik ekip ve 10 hafta için riskli olduğundan önerilmez.

4\. Teknik Çerçeve

- **Backend:** Firebase veya Supabase (kendi sunucu yazılmıyor)

- **Mobil teknoloji:** Flutter, React Native, Kotlin vb. Dersin şartına göre belirlenecek.

- **Davet:** SMS veya e-posta yerine davet kodu / link

Bilinçli olarak kapsam dışı bırakılanlar

| **Özellik**              | **Neden kapsam dışı**                                               |
|--------------------------|---------------------------------------------------------------------|
| **Fiş OCR'ı**            | Çok zaman alır; kalemleri elle girip kişilere atamak daha gerçekçi. |
| **SMS / e-posta daveti** | Ek servis ve maliyet gerektirir; davet kodu yeterli.                |

5\. Haftalık Takvim

| **Hafta** | **İş**                                              |
|-----------|-----------------------------------------------------|
| **1-2**   | Teknoloji seçimi, veri modeli, tasarım, giriş/kayıt |
| **3-4**   | Etkinlik oluşturma, davet, katılım                  |
| **5**     | Zaman oylaması                                      |
| **6**     | Görev dağılımı, şablonlar, görev uyarıları          |
| **7-8**   | Masraf paylaşımı, borç sadeleştirme                 |
| **9**     | Fotoğraf albümü, özet ekranı, Anı Hikâyeleri        |
| **10**    | Hata düzeltme, test, sunum, rapor                   |

**Öncelik sırası:** çekirdek özellikler, Anı Hikâyeleri, şablonlar, görev uyarıları. Zaman daralırsa önce görev uyarıları, sonra şablonlar düşer. Anı Hikâyeleri en son vazgeçilecek özelliktir.

6\. Önerilen İş Bölümü

- **Kişi A:** Etkinlik oluşturma, davet, zaman oylaması, görevler, şablonlar, görev uyarıları

- **Kişi B:** Masraf paylaşımı, borç sadeleştirme, fotoğraf albümü

- **Birlikte:** Veri modeli, tasarım, özet ekranı, Anı Hikâyeleri, test ve sunum

7\. Riskler ve Önlemler

- **Kapsam şişmesi:** Önce çekirdek özellikler çalışır hale gelmeli, ekstralar sonra gelmeli.

- **Fotoğraf yükleme ve yetki kontrolü:** Beklenenden uzun sürebilir; albümü basit tutun (yükle, listele, görüntüle).

- **Borç hesabı hataları:** Birim testleriyle doğrulayın (örneğin 3-4 kişilik senaryolar).

- **Son haftaya sıkışma:** Hafta 10 yalnızca test, düzeltme ve sunum içindir; yeni özellik eklenmez.

8\. Sonraki Adım

Anı Hikâyeleri kartlarını ve her kart için hesaplanacak veriyi belirlemek, ardından veri modelini (tablolar ve ilişkiler) buna göre tasarlamak.
