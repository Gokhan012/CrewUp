# Hata ayıklama

Uygulamanın tüm tanılama satırları `[EO]` ile başlar ve `AppLogger` (`lib/core/logging/`) üzerinden yazılır. Satırlar redakte edilir: JWT'ler, `sb_publishable_` / `sb_secret_` anahtarları, `apikey` / `Authorization` / `password` / token değerleri maskelenir, e-postaların yalnızca ilk harfi ve alan adı kalır. Release derlemede yalnızca ayrıntısız hata satırları yazılır.

Biçim: `[EO][ETİKET][SEVİYE] zaman op=işlem Türü alan=değer ...`, örneğin:

```
[EO][AUTH][ERROR] 2026-11-27T10:15:02.120 op=auth.signUp AuthApiException statusCode=500 code=unexpected_failure message=Database error saving new user
```

Etiketler: `BOOT`, `AUTH`, `PROFILE`, `EVENTS`, `POLL`, `TASKS`, `REALTIME`, `NOTIFICATIONS`.

## Terminali süzmek

Git Bash:

```
flutter run --dart-define-from-file=env.json 2>&1 | grep --line-buffered "\[EO\]"
```

PowerShell:

```
flutter run --dart-define-from-file=env.json 2>&1 | Select-String -SimpleMatch "[EO]"
```

Süzülmüş çıktıda `r` / `R` tuşları çalışmaz. Hot reload gerekiyorsa `flutter run`'ı süzmeden çalıştırın ve satırları gözle bulun.

Terminal yoksa: debug derlemede giriş ekranındaki logoya **uzun basın** ya da profilde **Geliştirici → Hata günlüğü**'ne dokunun. "Hata günlüğü" ekranı (`/debug/log`) son 200 satırı listeler, **Kopyala** düğmesi hepsini panoya alır. Debug derlemede genel "Bir şeyler ters gitti" mesajının altında son hatanın kısa teknik özeti de görünür.

## BOOT satırları

Debug derlemede, ilk kare çizildikten sonra:

- `mode=supabase` veya `mode=fake`. Release derleme sahte modda açılmaz: `env.json` verilmemişse yapılandırma hatası ekranı görünür.
- `host=... url_https_supabase_co=... key_nonempty=... key_sb_publishable=... key_length=...`: anahtarın kendisi asla yazılmaz.
- `URL or key still looks like a placeholder` (WARN): env.json'daki değerler örnek gibi duruyor.
- `<url>/auth/v1/health` için 8 saniyelik tek bir deneme. Hata olursa `op=boot.probe` satırı gelir.
- Özet: `[EO][BOOT][INFO] ... supabase: url_ok=true key_ok=true reachable=true status=200`

| Özet | Anlamı |
|---|---|
| `url_ok=false` | URL `https://` ile başlamıyor ya da `.supabase.co` ile bitmiyor |
| `key_ok=false` | Anahtar `sb_publishable_` ile başlamıyor (eski anon/JWT anahtarı veya yanlış değer) |
| `reachable=false` | Sunucuya ulaşılamadı: hemen üstteki `NETWORK:` satırına bakın |
| `status=401` | Anahtar geçersiz veya başka projeye ait |
| `status=200` | URL ve ağ doğru; sorun başka yerde |

## Oturumun korunması (AUTH satırları)

Giriş yapan kullanıcı, uygulama kapatılıp açılsa da "Çıkış Yap"a basana kadar
girişli kalır. Açılışta oturum geri yüklenene kadar logolu bir açılış ekranı
(`/splash`) görünür; ardından doğrudan ana sayfaya ya da girişe gidilir.

- **Supabase modu:** oturumu supabase_flutter kendisi saklar (`Supabase.initialize`
  varsayılan ayarlarla). Erişim jetonu süresi dolmuşsa açılış ekranı yenilemeyi
  en fazla 8 sn bekler; çevrimdışıysa kayıtlı oturumla devam edilir. Ardından
  kullanıcı arka planda bir kez sunucuya sorulur (`getUser`).
- **Sahte mod:** yalnızca kullanıcı kimliği (`fake_session_user_id`,
  shared_preferences) saklanır, şifre asla. Kimlik tohum kullanıcılardan
  birine aitse onunla girilir; değilse (ör. önceki çalıştırmada kayıt olan
  kullanıcı) kimlik silinir ve giriş ekranı açılır.

| Logda | Anlamı |
|---|---|
| `auth.restore ok` | Sahte mod: hatırlanan kullanıcıyla girildi |
| `auth.restore unknown user, forgotten` | Sahte mod: hatırlanan kullanıcı yok, kimlik silindi |
| `auth.restore waiting for refresh` | Supabase: süresi dolmuş jeton yenileniyor |
| `op=auth.restore ... TimeoutException` | Yenileme 8 sn'de bitmedi; kayıtlı oturumla devam |
| `auth.session ended reason=sessionExpired` | Yenileme jetonu reddedildi (süresi dolmuş, geçersiz ya da kullanıcı silinmiş) |
| `auth.session ended reason=rejected` | `getUser` 401/403/404 döndü: kullanıcı sunucuda silinmiş |

Son iki durumda kullanıcı yerelde çıkış yapar ve giriş ekranında bir kez
"Oturumun sona erdi, lütfen tekrar giriş yap" görür. Loglarda jeton ya da
e-posta bulunmaz.

## Şifre sıfırlama

"Şifremi Unuttum" e-postasındaki bağlantı `crewup://reset-password` adresiyle
uygulamayı açar ve yeni şifre ekranına götürür; şifre kaydedilene ya da
"Vazgeç" denene kadar başka ekran açılmaz. Kaydedince diğer cihazlardaki
oturumlar kapanır.

- Dashboard → Authentication → URL Configuration → Redirect URLs listesinde
  `crewup://reset-password` olmalı. Yoksa bağlantı Site URL'ye gider.
- Bağlantı, istendiği telefonda (ve uygulama silinmeden) açılmalıdır: kod o
  cihazdaki PKCE anahtarıyla değiştirilir. Bağlantı tek kullanımlıktır.
- `access_token` taşıyan bağlantılar bilerek reddedilir
  (`PasswordResetLink.accepts`).
- Varsayılan Supabase e-postası yalnızca proje ekibine ve saatte birkaç adet
  gönderir; diğer kullanıcılar için SMTP gerekir.

| Logda | Anlamı |
|---|---|
| `auth.recovery started` | Bağlantı kabul edildi |
| `op=auth.recovery.link` | Bağlantı geçersiz, süresi dolmuş ya da başka cihazda istenmiş |
| `op=auth.signOut.others` | Şifre değişti ama diğer oturumlar kapatılamadı |

## Sahte modda mesajlaşma

Supabase modunda mesajlar ve arkadaşlıklar veritabanındadır
(`0008_friends.sql`, `0009_messages.sql`). Sahte mesaj deposu ise uygulama çalıştığı sürece **herkes için
tektir**: Ece'nin Mert'e yazdığı mesaj, debug kullanıcı değiştiriciyle (ya
da çıkış yapıp Mert olarak girince) Mert'in gelen kutusunda okunmamış
görünür. Uygulama kapanınca mesajlar silinir.

- Mesaj yalnızca gönder'e basınca oluşur; karşı taraf kendiliğinden
  cevap vermez.
- Okundu bilgisi alıcıya aittir: sohbeti açan kişi yalnızca kendine gelen
  mesajları okur. Son mesajımın altında karşı taraf okuduysa "Görüldü",
  okumadıysa "Gönderildi" yazar.
- Her ikili için tek konuşma vardır (kimlik iki kullanıcıdan sırasız
  türetilir). Henüz mesaj yazılmamış konuşma listede görünmez.
- Engelleme ya da arkadaşlıktan çıkarma iki tarafta da yazma kutusunu
  kaldırır.

Elle denemek için: Ece ile Mert'e yaz, debug kullanıcı değiştiriciyle
Mert'e geç, cevap ver, Ece'ye dön.

## Profil

Her sekmenin sağ üstündeki avatar profili (`/profile`) açar. Debug
kullanıcı değiştirici profilin "Geliştirici" bölümündedir (yalnızca debug
derleme ve sahte mod); seçince ana sayfaya döner.

- **Ad:** Supabase oturumu yalnızca kayıttaki adı bilir; gösterilen ad
  `profiles` satırından gelir (girişten sonra yüklenir, düzenlemede hemen
  değişir). Çevrimdışıysa oturumdaki ad görünür.
- **Fotoğraf:** Supabase'de `avatars` deposundadır; `profiles.avatar_url`
  depodaki yolu tutar (URL değil). Sahte modda bellektedir, uygulama
  kapanınca silinir.
- **Şifre:** sahte modda yeni şifre de bellektedir; yeniden başlatınca
  `Test1234` geri gelir.

| Logda | Anlamı |
|---|---|
| `op=profile.load` | Girişten sonra profil satırı okunamadı; oturumdaki ad kalır |
| `op=profile.update` | Ad kaydedilemedi |
| `op=profile.pickPhoto` | Galeri ya da kamera açılamadı |
| `op=auth.changePassword` | Şifre değiştirilemedi; 401/403/404 ise oturum biter |

## Sık görülen nedenler

| Logda | Olası neden | Nereye bakılır |
|---|---|---|
| `NETWORK: ...` (`SocketException`, `TimeoutException`, `HandshakeException`, `AuthRetryableFetchException`) | Emülatörün interneti yok, URL yanlış, emülatör saati yanlış (TLS) | Emülatörde tarayıcıyla bir siteyi açmayı deneyin, env.json'daki URL'yi kontrol edin |
| `statusCode=401` / `403`, `code=no_api_key` / `invalid_api_key` | Geçersiz ya da yanlış projenin anahtarı | Dashboard → Project Settings → API Keys |
| `statusCode=422 code=weak_password` | Şifre, projedeki şifre kuralına uymuyor | Authentication → Sign In / Providers → Email |
| `statusCode=422 code=user_already_exists` / `email_exists` | Bu e-posta zaten kayıtlı | Authentication → Users |
| `message=Database error saving new user` | Kayıtta çalışan profil trigger'ı (`0001_profiles.sql`) hata veriyor: migration çalıştırılmamış, tablo/izin eksik | Logs → Postgres, Database → Functions / Triggers |
| `statusCode=429`, `code=over_request_rate_limit` | Çok fazla deneme; biraz bekleyin | Authentication → Rate Limits |
| `statusCode=500` | Trigger veya fonksiyon hatası | Logs → Auth, ardından Logs → Postgres (asıl hata mesajı orada) |
| `PostgrestException code=42501` | RLS / yetki (grant) eksik | Database → Policies, ilgili migration'daki `grant` satırları |
| `PostgrestException code=PGRST202` / `42883` | Fonksiyon yok: migration çalıştırılmamış | Database → Functions |
| `PostgrestException message=NOT_OWNER` vb. | Beklenen iş kuralı hatası (aşağıdaki kod listesi) | — |

Proje bir hafta etkinliksiz kalınca Free plan projeyi duraklatır. Tüm istekler ağ hatası ya da 5xx veriyorsa önce Dashboard'da projenin durumuna bakın.

## SQL fonksiyonlarının hata kodları

Fonksiyonlar iş kuralı hatalarını sabit kodlarla bildirir: `PostgrestException message=KOD code=P0001`. Uygulama bunları Türkçe mesajlara çevirir. Bu kodlar beklenen hatalardır, sunucu arızası değildir.

| Kod | Dosya | Anlamı |
|---|---|---|
| `NOT_AUTHENTICATED` | hepsi | Oturum yok (genel hata mesajı gösterilir) |
| `EVENT_NOT_FOUND` | 0002, 0003, 0004 | Etkinlik yok |
| `NOT_OWNER` | 0003 | Yalnızca etkinlik sahibi (seçenek ekleme/silme, saat seçme/kaldırma) |
| `NOT_MEMBER` | 0002, 0003, 0004 | Etkinliğin üyesi değil |
| `OWNER_CANNOT_LEAVE` | 0002, 0004 | Sahip ayrılamaz |
| `INVALID_CODE` | 0002 | Davet kodu biçimi hatalı |
| `IMMUTABLE_FIELD` | 0002 | Değiştirilemeyen bir etkinlik alanı |
| `OPTION_NOT_FOUND` | 0003 | Saat seçeneği yok (ya da bu etkinliğe ait değil) |
| `POLL_CLOSED` | 0003 | Saat seçilmiş; oylama kapalı |
| `INVALID_TIME` | 0003 | Saat geçmişte ya da boş |
| `DUPLICATE_OPTION` | 0003 | Bu saat zaten var |
| `TOO_MANY_OPTIONS` | 0003 | En fazla 10 seçenek |
| `TASK_NOT_FOUND` | 0004 | Görev yok |
| `DECLINED_CANT_ADD` | 0004 | "Hayır" diyen üye görev ekleyemez (sahip hariç) |
| `DECLINED_CANT_CLAIM` | 0004 | "Hayır" diyen üye görev alamaz |
| `NOT_CREATOR_OR_OWNER` | 0004 | Düzenleme/silme: görevi ekleyen ya da etkinlik sahibi |
| `TASK_ALREADY_CLAIMED` | 0004 | Görevi başkası almış |
| `NOT_ASSIGNEE` | 0004 | Görevi yalnızca alan kişi bırakabilir |
| `TASK_DONE` | 0004 | Tamamlanmış görev bırakılamaz |
| `NOT_ASSIGNEE_OR_OWNER` | 0004 | Tamamlandı işareti: görevi alan ya da etkinlik sahibi |
| `INVALID_INPUT` | 0004, 0006, 0007 | Girilen değer sınırların dışında |
| `EXPENSE_NOT_FOUND`, `SETTLEMENT_NOT_FOUND` | 0006 | Masraf / ödeme yok |
| `NOT_CREATOR`, `NOT_SETTLEMENT_CREATOR` | 0006 | Yalnızca ekleyen düzenler / siler |
| `PARTIES_ONLY`, `INVALID_SETTLEMENT` | 0006 | Ödemeyi taraflardan biri kaydeder; tutar sıfırdan büyük |
| `NON_ZERO_BALANCE` | 0006 | Bakiyesi sıfır olmayan üye ayrılamaz |
| `PHOTO_NOT_FOUND`, `NOT_UPLOADER` | 0007 | Fotoğraf yok / yalnızca ekleyen siler |
| `TOO_MANY_PHOTOS`, `ALBUM_FULL` | 0007 | Tek seferde 20, etkinlikte 200 fotoğraf |
| `SELF`, `USER_NOT_FOUND`, `FRIENDSHIP_EXISTS`, `REQUEST_NOT_FOUND`, `NOT_ADDRESSEE`, `NOT_FRIENDS`, `ALREADY_FRIENDS` | 0008 | Arkadaşlık isteği kuralları |
| `FRIEND_BLOCKED`, `NOT_BLOCKED` | 0008 | Engelleme |
| `NOT_EVENT_OWNER`, `EVENT_FINISHED`, `ALREADY_EVENT_MEMBER` | 0008 | Arkadaşı etkinliğe davet |
| `GROUP_NAME_INVALID`, `GROUP_NOT_FOUND`, `GROUP_MEMBER_NOT_FRIEND`, `TOO_MANY_GROUPS`, `TOO_MANY_GROUP_MEMBERS` | 0008 | Arkadaş grupları |
| `INVALID_FRIEND_CODE`, `FRIEND_CODE_NOT_FOUND`, `OWN_FRIEND_CODE` | 0008 | Arkadaş kodu |
| `CONVERSATION_NOT_FOUND`, `CANNOT_MESSAGE`, `MESSAGE_EMPTY`, `MESSAGE_TOO_LONG` | 0009 | Mesajlar |

`PostgrestException code=PGRST202` (fonksiyon bulunamadı) çıkarsa ilgili migration çalıştırılmamış demektir: 0001'den 0009'a kadar sırayla çalıştırın. Hepsi tekrar çalıştırılabilir.

## Supabase Dashboard'da

- **Logs → Auth:** kayıt/giriş isteklerinin sunucudaki hatası.
- **Logs → Postgres:** trigger ve fonksiyon hataları, gerçek SQL hata mesajı.
- **Database → Functions / Triggers:** `handle_new_user` fonksiyonunun ve `on_auth_user_created` trigger'ının gerçekten var olup olmadığı.

## Ekran görüntüleri (cihaz olmadan arayüze bakmak)

`flutter test --tags screenshots --run-skipped` tüm ana ekranları ve önemli
hallerini (yükleniyor, hata, boş, uzun Türkçe metin, çok öğe) sahte verilerle
`build/screenshots/<ekran>_<boyut>.png` olarak çizer (411×891, 320×568 ve
320×568 + 1.3 yazı boyutu). Yalnızca bazı ekranlar için:
`SCREENSHOT_ONLY=home,chat flutter test --tags screenshots --run-skipped`.
Yerleşim hataları çıktıda `LAYOUT ...` satırı olarak görünür. Test çizicisi
gölgeleri bulanıklaştırmadan (sert gri kenar) ve emojileri kutu olarak çizer;
bunları cihazda değerlendir. PNG'ler git'e girmez.

Oluşturma sihirbazının adımları `wizard_<adım>` adıyla çizilir (ör.
`SCREENSHOT_ONLY=wizard,create`); hub için `create`, `create_mid`,
`create_draft`. Alt gezinme her sekmede çizilir (`home`, `events`,
`create`, `friends`); rozetli hali `home_badges` / `friends_badges`, Supabase
bayraklarıyla hali `home_supabase_flags` / `friends_supabase_flags`.
"Öne Çıkanlar" kartları `home_highlights` (Supabase bayraklarıyla
`home_highlights_supabase_flags`), ekranları `calendar*`, `my_tasks*`,
`my_balances*`, `pending_polls*`, `my_memories*`; açılış ekranı `splash`,
süresi dolan oturum `login_session_expired`.
Mesajlar: `chat_sent`, `chat_seen_long_word`, `messages_mert_unread`.
Profil: `profile*` (fotoğraflı `profile_photo`, Supabase bayraklarıyla
`profile_supabase_flags*`), `edit_profile*`, `change_password*`, `about`.

Gölgeler test çizicisinde bulanık çizilmediği için kesik gölge hatası PNG'de
görünmez. Bunun yerine `test/lint/shadow_clip_test.dart` render ağacını
tarar: `Ink` içinde gölge ya da gölgesini kesen bir kırpma (Material,
ClipRRect...) varsa test kırılır. Gölgeli kart gerekiyorsa `AppCard` kullan.
