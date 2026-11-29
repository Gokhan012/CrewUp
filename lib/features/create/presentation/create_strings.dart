import '../../../core/formatters.dart';
import '../domain/create_template.dart';
import '../domain/create_wizard.dart';

/// All user-visible strings of the "Oluştur" tab and the create wizard.
abstract final class CreateStrings {
  // Hub.
  static const title = 'Oluştur';
  static const planNew = 'Yeni etkinlik planla';
  static const planNewBody =
      'Adım adım: tür, detaylar, zaman, katılımcılar, görevler ve bütçe.';
  static const join = 'Koda katıl';
  static const joinBody = 'Davet koduyla bir etkinliğe katıl.';
  static const quickStart = 'Hızlı başlat';
  static const quickStartBody =
      'Bir şablon seç: başlık, görevler, saat önerileri ve bütçe hazır gelsin.';
  static const searchTemplates = 'Şablon ara';
  static const clearSearch = 'Aramayı temizle';
  static const all = 'Tümü';
  static const noTemplates = 'Aramana uyan şablon yok.';
  static const fromPast = 'Geçmiş etkinlikten';
  static const fromPastBody =
      'Bilgileri ve görev listesi kopyalanır; oylar, masraflar, fotoğraflar '
      've seçilen saat kopyalanmaz.';
  static const noPast = 'Henüz tamamlanmış bir etkinliğin yok.';
  static const pastError = 'Etkinlikler yüklenemedi.';
  static const retry = 'Tekrar dene';
  static const withFriends = 'Arkadaşlarınla başla';
  static const withFriendsBody =
      'Arkadaşlarını seç; etkinliği oluşturunca davet edilsinler.';
  static const pickFriends = 'Arkadaş seç';
  static const noFriends = 'Henüz arkadaşın yok.';
  static const toFriends = 'Arkadaş ekle';
  static String continueWith(int n) => n == 0 ? 'Devam' : 'Devam ($n)';
  static const tips = 'İpuçları';
  static const nextTip = 'Sonraki ipucu';
  static const tipList = [
    'Saati tek başına seçme: 2-3 seçenek ekle, oylamayı arkadaşların yapsın.',
    'Görevleri erkenden dağıt; "kim ne getiriyor" listesi son dakika '
        'telaşını önler.',
    'Masrafları anında gir; etkinlik bitince kimin kime borcu olduğu '
        'hazır olur.',
  ];

  // "Taslağım" card.
  static const draft = 'Taslağım';
  static const untitled = 'İsimsiz etkinlik';
  static String draftStep(WizardStep step) =>
      'Adım ${step.index + 1}/${WizardStep.values.length} · ${stepName(step)}';
  static const resume = 'Devam et';
  static const discard = 'Sil';
  static const discardTitle = 'Taslak silinsin mi?';
  static const discardBody = 'Girdiğin bilgiler kaybolur.';
  static const replaceTitle = 'Yeni bir plan başlatılsın mı?';
  static const replaceBody =
      'Kaydedilmemiş bir taslağın var. Yeni plan başlatırsan taslak silinir.';
  static const replace = 'Yeni başlat';
  static const keep = 'Vazgeç';

  // Template cards.
  static String perPerson(String amount) => 'Kişi başı ~$amount';
  static String taskCount(int n) => '$n görev';
  static String duration(Duration d) =>
      d.inDays >= 1 ? 'Yaklaşık ${d.inDays} gün' : 'Yaklaşık ${d.inHours} saat';

  static const _days = {
    DateTime.monday: 'pazartesi',
    DateTime.tuesday: 'salı',
    DateTime.wednesday: 'çarşamba',
    DateTime.thursday: 'perşembe',
    DateTime.friday: 'cuma',
    DateTime.saturday: 'cumartesi',
    DateTime.sunday: 'pazar',
  };

  /// "Bu cumartesi 19:00", "Gelecek cuma 20:00".
  static String slotLabel(SlotRule rule) {
    final time =
        '${rule.hour.toString().padLeft(2, '0')}:${rule.minute.toString().padLeft(2, '0')}';
    return '${rule.nextWeek ? 'Gelecek' : 'Bu'} ${_days[rule.weekday]} $time';
  }

  /// "29 Kas" for the date under a slot label.
  static String slotDate(DateTime at) => formatShortDate(at);

  // Wizard frame.
  static const wizardTitle = 'Yeni etkinlik';
  static const close = 'Kapat';
  static const back = 'Geri';
  static const next = 'İleri';
  static const create = 'Etkinliği oluştur';
  static const edit = 'Düzenle';
  static String stepName(WizardStep step) => switch (step) {
    WizardStep.type => 'Tür',
    WizardStep.details => 'Detaylar',
    WizardStep.time => 'Zaman',
    WizardStep.people => 'Katılımcılar',
    WizardStep.tasks => 'Görevler',
    WizardStep.summary => 'Özet',
  };
  static String stepTitle(WizardStep step) => switch (step) {
    WizardStep.type => 'Ne tür bir etkinlik?',
    WizardStep.details => 'Etkinliğin detayları',
    WizardStep.time => 'Ne zaman?',
    WizardStep.people => 'Kimler gelecek?',
    WizardStep.tasks => 'Görevler ve bütçe',
    WizardStep.summary => 'Son kontrol',
  };
  static String progressLabel(WizardStep step) =>
      'Adım ${step.index + 1} / ${WizardStep.values.length}: ${stepName(step)}';
  static const closeTitle = 'Oluşturmadan çıkılsın mı?';
  static const closeBody =
      'Taslağını saklarsan Oluştur sekmesinden devam edebilirsin.';
  static const closeKeep = 'Taslağı sakla';
  static const closeDiscard = 'Taslağı sil';
  static const closeStay = 'Devam et';
  static const created = 'Etkinlik oluşturuldu!';

  static String issue(WizardIssue issue) => switch (issue) {
    WizardIssue.titleRequired => 'Etkinliğe bir ad ver.',
    WizardIssue.titleTooShort => 'Ad en az 3 karakter olmalı.',
    WizardIssue.titleTooLong => 'Ad en fazla 60 karakter olabilir.',
    WizardIssue.descriptionTooLong =>
      'Açıklama en fazla 500 karakter olabilir.',
    WizardIssue.locationTooLong => 'Yer en fazla 100 karakter olabilir.',
    WizardIssue.noTimeOptions =>
      'En az bir saat seçeneği ekle ya da oylamayı kapat.',
    WizardIssue.pastTimeOptions => 'Geçmişte kalan saat seçeneklerini kaldır.',
    WizardIssue.participantsOutOfRange =>
      'Kişi sayısı 1 ile 100 arasında olmalı.',
    WizardIssue.invalidTask => 'İşaretli görevleri düzelt.',
    WizardIssue.budgetInvalid =>
      'Bütçeyi geçerli bir tutar olarak yaz (örn. 250 veya 1.250,50).',
  };

  // Step 1: Tür.
  static const blankStart = 'Boş başla';
  static const blankStartBody = 'Bir tür seç; sonraki adımları kendin doldur.';
  static const templateStart = 'Şablonla başla';
  static const templateStartBody =
      'Şablon seçmek detayları, saat önerilerini, görevleri ve bütçeyi doldurur.';
  static const selected = 'Seçili';

  // Step 2: Detaylar.
  static const titleLabel = 'Etkinlik adı';
  static const titleHint = 'Örn. Hafta sonu pikniği';
  static const descriptionLabel = 'Açıklama (isteğe bağlı)';
  static const descriptionHint = 'Ne yapacağız, neler getirelim?';
  static const locationLabel = 'Yer (isteğe bağlı)';
  static const locationHint = 'Örn. Belgrad Ormanı';
  static const commonLocations = [
    'Ev',
    'Park',
    'Kamp alanı',
    'Restoran',
    'Online',
  ];
  static const preview = 'Önizleme';

  // Step 3: Zaman.
  static const pollSwitch = 'Birden fazla saat öner ve oylatalım';
  static const pollExplain =
      'Eklediğin saatler oylamaya girer. Katılımcılar uyan saatleri '
      'işaretler; en çok oy alanı sen seçersin.';
  static const pollOff =
      'Saat daha sonra belirlenecek. Etkinlik sayfasındaki Zaman Oylaması '
      'kartından istediğin zaman saat ekleyebilirsin.';
  static const pollUnavailable = 'Saat oylaması bu modda kullanılamıyor.';
  static const quickTimes = 'Hızlı seçenekler';
  static const addCustomTime = 'Tarih ve saat ekle';
  static const yourOptions = 'Saat seçeneklerin';
  static String optionCount(int n, int max) => '$n/$max';
  static const noOptions = 'Henüz saat eklemedin.';
  static const removeOption = 'Saati kaldır';

  // Step 4: Katılımcılar.
  static const inviteCodeTitle = 'Davet kodu';
  static const inviteCodeBody =
      'Etkinlik oluşunca 6 karakterli bir davet kodu üretilecek; '
      'paylaşarak herkesi davet edebilirsin.';
  static const friendsTitle = 'Arkadaşlarını davet et';
  static const friendsBody =
      'Seçtiklerin etkinlik oluşunca davet edilir ve cevapları beklenir.';
  static const searchFriends = 'Arkadaş ara';
  static String chosenCount(int n) => '$n kişi seçildi';
  static const noFriendMatch = 'Bu isimde bir arkadaşın yok.';
  static const expectedTitle = 'Kaç kişi bekliyorsun?';
  static const expectedBody =
      'Yalnızca bütçe tahmini için; etkinliğe kaydedilmez.';
  static const fewer = 'Bir kişi azalt';
  static const more = 'Bir kişi artır';
  static String people(int n) => '$n kişi';

  // Step 5: Görevler ve bütçe.
  static const tasksTitle = 'Kim ne getiriyor?';
  static const tasksBody =
      'Görevler etkinlik oluşunca listeye eklenir; herkes üstlenebilir.';
  static const noTasks = 'Henüz görev yok. Aşağıdan ekleyebilirsin.';
  static const addTask = 'Görev ekle';
  static const editTask = 'Görevi düzenle';
  static const removeTask = 'Görevi kaldır';
  static const moveUp = 'Yukarı taşı';
  static const moveDown = 'Aşağı taşı';
  static const taskTitle = 'Görev';
  static const taskTitleHint = 'Örn. Mangal kömürü';
  static const taskNote = 'Not (isteğe bağlı)';
  static const taskNoteHint = 'Örn. 2 torba yeter';
  static const save = 'Kaydet';
  static const budgetTitle = 'Kişi başı bütçe (isteğe bağlı)';
  static const budgetHint = 'Örn. 250';
  static String estimate(String total, String perPerson, int people) =>
      'Tahmini toplam: $total ($perPerson × $people kişi)';
  static const noEstimate = 'Bütçe yazarsan toplam tahmin burada görünür.';

  // Step 6: Özet.
  static const summaryDetails = 'Detaylar';
  static const summaryTime = 'Zaman';
  static const summaryPeople = 'Davetliler';
  static const summaryTasks = 'Görevler';
  static const summaryBudget = 'Bütçe';
  static const noDescription = 'Açıklama yok';
  static const noLocation = 'Yer belirtilmedi';
  static const timeLater = 'Saat daha sonra belirlenecek';
  static const inviteByCode = 'Davet koduyla davet edeceksin';
  static const noBudget = 'Bütçe belirtilmedi';
  static const tasksUnavailable = 'Görevler bu modda eklenemiyor.';
  static String andMore(int n) => '+$n daha';

  // Create results.
  static const extrasFailed = 'Etkinlik oluşturuldu, ancak şunlar eklenemedi: ';
  static String failedTasks(int n) => '$n görev';
  static String failedSlots(int n) => '$n saat seçeneği';
  static const failedInvites = 'davetler';
}
