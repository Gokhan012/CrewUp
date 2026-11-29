import '../../../core/money.dart';
import '../../../core/turkish_text.dart';
import '../../events/domain/event.dart';
import '../../tasks/domain/task.dart';
import '../../tasks/domain/task_templates.dart';

/// A relative start time such as "Bu cumartesi 19:00" or "Gelecek cuma
/// 20:00". [weekday] uses DateTime.monday..DateTime.sunday.
class SlotRule {
  const SlotRule(
    this.weekday,
    this.hour, {
    this.minute = 0,
    this.nextWeek = false,
  });

  final int weekday;
  final int hour;
  final int minute;

  /// "Gelecek ...": one week after the "Bu ..." date.
  final bool nextWeek;

  /// The date for [now]: "Bu X" is the next X from today on (today counts,
  /// even if the hour has passed: such past slots are skipped when the
  /// event is created). Deterministic for a given [now].
  DateTime resolve(DateTime now) {
    final daysAhead = (weekday - now.weekday) % 7 + (nextWeek ? 7 : 0);
    return DateTime(now.year, now.month, now.day + daysAhead, hour, minute);
  }
}

/// A "Hızlı başlat" template: everything the create form and the first
/// tasks / poll options need. Pure data; Turkish content is user-visible.
class CreateTemplate {
  const CreateTemplate({
    required this.id,
    required this.title,
    required this.category,
    required this.description,
    required this.duration,
    required this.budgetPerPerson,
    required this.tasks,
    required this.slots,
  });

  final String id;

  /// Suggested event title.
  final String title;
  final EventCategory category;
  final String description;

  /// Typical length of such an event.
  final Duration duration;
  final Money budgetPerPerson;
  final List<TemplateTask> tasks;
  final List<SlotRule> slots;

  /// The same tasks as the per-category templates use, so the existing
  /// task repository applies them (owner check, duplicate titles skipped).
  EventTemplate get taskTemplate => EventTemplate(
    category: category,
    budgetPerPerson: budgetPerPerson,
    tasks: tasks,
  );
}

/// Templates matching [query] (title or description, Turkish
/// case-insensitive) and [category] (null: all), in list order.
List<CreateTemplate> filterTemplates(
  List<CreateTemplate> templates, {
  String query = '',
  EventCategory? category,
}) {
  final q = turkishLowerCase(query.trim());
  return [
    for (final t in templates)
      if ((category == null || t.category == category) &&
          (q.isEmpty ||
              turkishLowerCase(t.title).contains(q) ||
              turkishLowerCase(t.description).contains(q)))
        t,
  ];
}

const _sat = DateTime.saturday;
const _sun = DateTime.sunday;
const _fri = DateTime.friday;
const _thu = DateTime.thursday;
const _wed = DateTime.wednesday;

/// The built-in templates. Budgets are rough 2026 prices per person.
const createTemplates = [
  CreateTemplate(
    id: 'forest-picnic',
    title: 'Orman pikniği',
    category: EventCategory.picnic,
    description:
        'Yeşillikte uzun bir gün: örtüler serilir, mangal yanar, akşama '
        'kadar oyun ve sohbet.',
    duration: Duration(hours: 5),
    budgetPerPerson: Money.lira(600),
    tasks: [
      TemplateTask('Piknik örtüsü', TaskCategory.equipment),
      TemplateTask('Köfte ve tavuk', TaskCategory.food),
      TemplateTask('Ekmek', TaskCategory.food),
      TemplateTask('Meyve', TaskCategory.food),
      TemplateTask('Ayran ve su', TaskCategory.drinks),
      TemplateTask('Çöp poşeti', TaskCategory.other),
    ],
    slots: [
      SlotRule(_sat, 11),
      SlotRule(_sun, 11),
      SlotRule(_sat, 11, nextWeek: true),
    ],
  ),
  CreateTemplate(
    id: 'mangal',
    title: 'Mangal keyfi',
    category: EventCategory.picnic,
    description: 'Mangal başında köz, közlenmiş biber ve bol çay.',
    duration: Duration(hours: 4),
    budgetPerPerson: Money.lira(750),
    tasks: [
      TemplateTask('Mangal ve mangal kömürü', TaskCategory.equipment),
      TemplateTask('Kuzu şiş ve sucuk', TaskCategory.food),
      TemplateTask('Közlemelik biber ve domates', TaskCategory.food),
      TemplateTask('Lavaş', TaskCategory.food),
      TemplateTask('Çay ve semaver', TaskCategory.drinks),
      TemplateTask('Maşa ve eldiven', TaskCategory.equipment),
    ],
    slots: [SlotRule(_sun, 13), SlotRule(_sat, 13, nextWeek: true)],
  ),
  CreateTemplate(
    id: 'backyard-bbq',
    title: 'Bahçede barbekü',
    category: EventCategory.houseParty,
    description: 'Evin bahçesinde barbekü, müzik ve serin içecekler.',
    duration: Duration(hours: 4),
    budgetPerPerson: Money.lira(650),
    tasks: [
      TemplateTask('Barbekü ızgarası', TaskCategory.equipment),
      TemplateTask('Hamburger köftesi', TaskCategory.food),
      TemplateTask('Hamburger ekmeği', TaskCategory.food),
      TemplateTask('Soslar', TaskCategory.food),
      TemplateTask('Limonata', TaskCategory.drinks),
      TemplateTask('Hoparlör', TaskCategory.equipment),
    ],
    slots: [
      SlotRule(_sat, 18),
      SlotRule(_sun, 17),
      SlotRule(_sat, 18, nextWeek: true),
    ],
  ),
  CreateTemplate(
    id: 'weekend-camp',
    title: 'Hafta sonu kampı',
    category: EventCategory.camp,
    description: 'Cumartesi sabahı yola çıkıp pazar dönen, çadırlı bir kamp.',
    duration: Duration(days: 2),
    budgetPerPerson: Money.lira(1500),
    tasks: [
      TemplateTask('Çadır', TaskCategory.equipment),
      TemplateTask('Uyku tulumu ve mat', TaskCategory.equipment),
      TemplateTask('Kamp ocağı ve tüp', TaskCategory.equipment),
      TemplateTask('Kahvaltılık', TaskCategory.food),
      TemplateTask('Su', TaskCategory.drinks),
      TemplateTask('İlk yardım çantası', TaskCategory.other),
      TemplateTask('Araç ve yakıt', TaskCategory.transport),
    ],
    slots: [SlotRule(_sat, 8), SlotRule(_sat, 8, nextWeek: true)],
  ),
  CreateTemplate(
    id: 'nature-hike',
    title: 'Doğa yürüyüşü',
    category: EventCategory.other,
    description: 'Orta zorlukta bir parkur, yolda kısa bir mola ve kahve.',
    duration: Duration(hours: 4),
    budgetPerPerson: Money.lira(250),
    tasks: [
      TemplateTask('Rota ve harita', TaskCategory.other),
      TemplateTask('Atıştırmalık', TaskCategory.food),
      TemplateTask('Su', TaskCategory.drinks),
      TemplateTask('Termosta kahve', TaskCategory.drinks),
      TemplateTask('Ulaşım', TaskCategory.transport),
    ],
    slots: [SlotRule(_sun, 9), SlotRule(_sat, 9, nextWeek: true)],
  ),
  CreateTemplate(
    id: 'birthday-party',
    title: 'Doğum günü partisi',
    category: EventCategory.birthday,
    description: 'Pasta, süsler, hediye ve mum üflerken çekilen fotoğraflar.',
    duration: Duration(hours: 4),
    budgetPerPerson: Money.lira(700),
    tasks: [
      TemplateTask('Pasta', TaskCategory.food),
      TemplateTask('Mum ve kibrit', TaskCategory.equipment),
      TemplateTask('Süsleme ve balon', TaskCategory.equipment),
      TemplateTask('Hediye', TaskCategory.other),
      TemplateTask('Meşrubat', TaskCategory.drinks),
    ],
    slots: [
      SlotRule(_sat, 19),
      SlotRule(_fri, 20),
      SlotRule(_sat, 19, nextWeek: true),
    ],
  ),
  CreateTemplate(
    id: 'surprise-birthday',
    title: 'Sürpriz doğum günü',
    category: EventCategory.birthday,
    description:
        'Doğum günü sahibine çaktırmadan planlanan bir sürpriz. Tarih ve '
        'mekânı yalnızca davetliler bilsin.',
    duration: Duration(hours: 3),
    budgetPerPerson: Money.lira(500),
    tasks: [
      TemplateTask('Pasta', TaskCategory.food),
      TemplateTask('Ortak hediye', TaskCategory.other),
      TemplateTask('Doğum günü sahibini getirmek', TaskCategory.transport),
      TemplateTask('Konfeti ve süs', TaskCategory.equipment),
    ],
    slots: [SlotRule(_fri, 20), SlotRule(_sat, 20)],
  ),
  CreateTemplate(
    id: 'house-party',
    title: 'Ev partisi',
    category: EventCategory.houseParty,
    description: 'Müzik, atıştırmalık ve iyi sohbetle dolu bir akşam.',
    duration: Duration(hours: 5),
    budgetPerPerson: Money.lira(500),
    tasks: [
      TemplateTask('Atıştırmalık', TaskCategory.food),
      TemplateTask('Pizza siparişi', TaskCategory.food),
      TemplateTask('Meşrubat', TaskCategory.drinks),
      TemplateTask('Buz', TaskCategory.drinks),
      TemplateTask('Çalma listesi', TaskCategory.other),
    ],
    slots: [
      SlotRule(_sat, 20),
      SlotRule(_fri, 21),
      SlotRule(_sat, 20, nextWeek: true),
    ],
  ),
  CreateTemplate(
    id: 'game-night',
    title: 'Kutu oyunu gecesi',
    category: EventCategory.houseParty,
    description: 'Masada kutu oyunları, kâğıt oyunları ve atıştırmalıklar.',
    duration: Duration(hours: 4),
    budgetPerPerson: Money.lira(300),
    tasks: [
      TemplateTask('Kutu oyunları', TaskCategory.equipment),
      TemplateTask('İskambil destesi', TaskCategory.equipment),
      TemplateTask('Cips ve kuruyemiş', TaskCategory.food),
      TemplateTask('Meşrubat', TaskCategory.drinks),
    ],
    slots: [
      SlotRule(_fri, 20),
      SlotRule(_sat, 20),
      SlotRule(_fri, 20, nextWeek: true),
    ],
  ),
  CreateTemplate(
    id: 'movie-night',
    title: 'Film gecesi',
    category: EventCategory.movieNight,
    description: 'Bir film seçilir, ışıklar kısılır, mısırlar patlar.',
    duration: Duration(hours: 3),
    budgetPerPerson: Money.lira(250),
    tasks: [
      TemplateTask('Patlamış mısır', TaskCategory.food),
      TemplateTask('İçecekler', TaskCategory.drinks),
      TemplateTask('Projeksiyon veya ekran', TaskCategory.equipment),
      TemplateTask('Film listesi', TaskCategory.other),
    ],
    slots: [
      SlotRule(_fri, 21),
      SlotRule(_sat, 21),
      SlotRule(_fri, 21, nextWeek: true),
    ],
  ),
  CreateTemplate(
    id: 'series-marathon',
    title: 'Dizi maratonu',
    category: EventCategory.movieNight,
    description: 'Bir sezonu tek oturuşta bitirmeye ne dersin?',
    duration: Duration(hours: 6),
    budgetPerPerson: Money.lira(200),
    tasks: [
      TemplateTask('Atıştırmalık', TaskCategory.food),
      TemplateTask('Battaniye ve minder', TaskCategory.equipment),
      TemplateTask('Çay ve kahve', TaskCategory.drinks),
    ],
    slots: [SlotRule(_sun, 14), SlotRule(_sat, 14, nextWeek: true)],
  ),
  CreateTemplate(
    id: 'sunday-brunch',
    title: 'Pazar brunch\'ı',
    category: EventCategory.other,
    description: 'Geç ve uzun bir kahvaltı: menemen, peynirler, bol çay.',
    duration: Duration(hours: 3),
    budgetPerPerson: Money.lira(450),
    tasks: [
      TemplateTask('Peynir ve zeytin', TaskCategory.food),
      TemplateTask('Menemen malzemeleri', TaskCategory.food),
      TemplateTask('Simit ve poğaça', TaskCategory.food),
      TemplateTask('Çay', TaskCategory.drinks),
      TemplateTask('Taze sıkılmış portakal suyu', TaskCategory.drinks),
    ],
    slots: [SlotRule(_sun, 11), SlotRule(_sun, 11, nextWeek: true)],
  ),
  CreateTemplate(
    id: 'book-club',
    title: 'Kitap kulübü buluşması',
    category: EventCategory.other,
    description: 'Ayın kitabı üzerine sohbet ve bir sonraki kitabın seçimi.',
    duration: Duration(hours: 2),
    budgetPerPerson: Money.lira(150),
    tasks: [
      TemplateTask('Tartışma soruları', TaskCategory.other),
      TemplateTask('Kurabiye', TaskCategory.food),
      TemplateTask('Çay ve kahve', TaskCategory.drinks),
    ],
    slots: [
      SlotRule(_wed, 19),
      SlotRule(_thu, 19),
      SlotRule(_wed, 19, nextWeek: true),
    ],
  ),
];
