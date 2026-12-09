# CrewUp

CrewUp, arkadaş gruplarının birlikte etkinlik planlamasını sağlayan bir mobil uygulamadır. Etkinliği oluşturursun, arkadaşlarını davet edersin, kim geliyor, kim ne getiriyor, kim kime ne kadar borçlu hepsi tek yerde görünür.

Mobil Uygulama Geliştirme dersi dönem projesidir.

## Özellikler

- **Etkinlik:** Etkinlik oluşturma, davet etme, katılım durumu ve takvim
- **Harcamalar:** Harcama ekleme, kişi başı paylaştırma, kimin kime borçlu olduğu
- **Fiş okutma:** Fişin fotoğrafını çekince ya da galeriden seçince tutar ve mağaza adı otomatik dolar
- **Görevler ve anket:** Kim ne getirecek, ortak karar için oylama
- **Albüm ve Anı Hikâyeleri:** Etkinlik fotoğrafları ve paylaşılabilir anı kartları
- **Sosyal:** Arkadaşlar, mesajlaşma ve bildirimler

## Kullanılan teknolojiler

- Flutter (Dart), Riverpod, go_router
- Supabase: kimlik doğrulama, veritabanı, dosya depolama
- Fiş okuma için Supabase Edge Function üzerinden Gemini

## Çalıştırma

**Hazır APK:** [Releases](https://github.com/Gokhan012/Event_Organization_APP_V2.0/releases/latest) sayfasındaki `CrewUp.apk` dosyasını Android telefona indirip kurabilirsiniz.

**Koddan çalıştırma** (Flutter 3.47 veya üstü):

```bash
git clone https://github.com/Gokhan012/Event_Organization_APP_V2.0.git
cd Event_Organization_APP_V2.0
flutter pub get
flutter run --dart-define-from-file=env.json
```

Uygulama açılınca **Kayıt Ol** ile hesap oluşturabilirsiniz.

## Geliştirenler

- Gökhan Arda
- Metehan Şener
