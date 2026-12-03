# Fişten masraf doldurma

Harcama Ekle formundaki **"Fişten doldur"** butonu fişin fotoğrafından mağaza adını ve toplam tutarı okur.

## Nasıl çalışır

1. Fotoğraf çekilir ya da galeriden seçilir.
2. Uygulama fotoğrafı Supabase'deki `scan-receipt` Edge Function'ına gönderir. Fonksiyon kullanıcının giriş yapıp yapmadığını kontrol eder ve fotoğrafı Google Gemini'ye okutur.
3. Okunan değerler formu doldurur, kaydetmek kullanıcıya kalır.
4. Okuma başarısız olursa kullanıcıya sebebi gösterilir: günlük kota doldu, bağlantı yok ya da genel bir hata. Bu durumda tutar elle girilir.

Uygulama sahte veri modunda (Supabase ayarı yokken) çalışıyorsa buton görünmez.

İlgili kod:
- `supabase/functions/scan-receipt/`: Edge Function (`index.ts`) ve Gemini isteğini kurup cevabı okuyan kısım (`receipt.ts`)
- `lib/features/expenses/data/receipt_scanner.dart`: fotoğrafı seçip fonksiyona gönderen ve hataları ayıran kısım

## Kurulum

1. [Google AI Studio](https://aistudio.google.com/)'dan bir API anahtarı al.
2. Fonksiyonu yayınla ve anahtarı kaydet (Supabase CLI ile, proje kök klasöründe):

   ```sh
   npx supabase login
   npx supabase functions deploy scan-receipt --project-ref <PROJE_REF>
   npx supabase secrets set GEMINI_API_KEY=<ANAHTAR> --project-ref <PROJE_REF>
   ```

   `<PROJE_REF>`, Supabase panelindeki proje adresindeki koddur (`https://<PROJE_REF>.supabase.co`).
   Anahtarı repoya, `env.json`'a ya da uygulamanın içine koyma. Sadece Supabase'de gizli değişken olarak durmalı.
3. İsteğe bağlı: başka bir model denemek için `GEMINI_MODEL` değişkenini ayarla. Varsayılan `gemini-3.8-flash`.

   ```sh
   npx supabase secrets set GEMINI_MODEL=gemini-3.5-flash-lite --project-ref <PROJE_REF>
   ```

## Gemini yoğun olduğunda

Gemini bazen `503` ("high demand") döner. Fonksiyon bu durumda ana modeli 1 saniye sonra bir kez daha dener, yine olmazsa yedek modele (`gemini-3.5-flash-lite`) geçer. Hepsi yoğunsa uygulama "Fiş okuma servisi şu an çok yoğun" der. Yedek modeli değiştirmek için:

```sh
npx supabase secrets set GEMINI_FALLBACK_MODEL=<MODEL> --project-ref <PROJE_REF>
```

`429` (kota) ve diğer hatalarda tekrar denenmez.

## Sorun giderme

- Supabase panelinde **Edge Functions → scan-receipt → Logs** sekmesine bak. Gemini'den dönen hata kodu orada yazar.
- Uygulama her seferinde "Fiş okunurken bir sorun oldu" diyorsa, uygulama logunda `expense.scanReceipt` satırını ara.
- Fonksiyon her istekte `401` dönüyorsa, fonksiyonu `--no-verify-jwt` ile yeniden yayınla. Kullanıcı kontrolünü fonksiyonun kendisi yapıyor.
- `429` hatası Gemini'nin ücretsiz kotasının dolduğunu gösterir. Kota gece yarısı (Pasifik saati: Türkiye saatiyle kışın 11:00, yazın 10:00) sıfırlanır. Güncel limitler AI Studio'daki proje sayfasında görünür.

## Gizlilik

Ücretsiz katmanda Google, gönderilen fotoğrafları kendi ürünlerini geliştirmek için kullanabilir ve inceleyebilir. Bu, gizlilik metninde (`legal_texts.dart`) yazıyor. Gerçek kullanıcılara açılırsa ücretli katmana geçilmeli.
