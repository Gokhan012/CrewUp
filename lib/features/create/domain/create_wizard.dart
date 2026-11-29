import '../../../core/money.dart';
import '../../events/domain/event.dart';
import '../../events/domain/event_draft.dart';
import '../../poll/domain/poll.dart';
import '../../poll/domain/time_option.dart';
import '../../tasks/domain/task.dart';
import 'create_prefill.dart';
import 'create_template.dart';

/// The steps of the create wizard, in order.
enum WizardStep { type, details, time, people, tasks, summary }

/// How the wizard was started (shown on the "Taslağım" card).
enum WizardSource { scratch, template, pastEvent, friends }

/// What keeps a step from moving on. The UI shows a Turkish message for
/// each; the step's fields mark themselves too.
enum WizardIssue {
  titleRequired,
  titleTooShort,
  titleTooLong,
  descriptionTooLong,
  locationTooLong,
  noTimeOptions,
  pastTimeOptions,
  participantsOutOfRange,
  invalidTask,
  budgetInvalid,
}

/// One task in the wizard's list, before the event exists. [id] is local
/// (list keys, edit and reorder); the task gets a real id when created.
class WizardTask {
  const WizardTask({
    required this.id,
    required this.title,
    required this.category,
    this.note,
  });

  final String id;
  final String title;
  final TaskCategory category;
  final String? note;

  TaskDraft toDraft() =>
      TaskDraft(title: title, category: category, note: note);

  bool get isValid => toDraft().validate().isEmpty;
}

/// Quick start-time suggestions of the time step, in this order; those in
/// the past are hidden.
const quickSlotRules = [
  SlotRule(DateTime.friday, 20),
  SlotRule(DateTime.saturday, 19),
  SlotRule(DateTime.sunday, 14),
  SlotRule(DateTime.friday, 20, nextWeek: true),
  SlotRule(DateTime.saturday, 19, nextWeek: true),
  SlotRule(DateTime.sunday, 14, nextWeek: true),
];

/// The quick suggestions for [now]: each rule with its date, future ones
/// only, soonest first.
List<(SlotRule, DateTime)> quickSlots(DateTime now) {
  final slots = [
    for (final rule in quickSlotRules)
      if (rule.resolve(now).isAfter(now)) (rule, rule.resolve(now)),
  ]..sort((a, b) => a.$2.compareTo(b.$2));
  return slots;
}

/// Everything the wizard collects, immutable. All rules of the steps live
/// here, so they are tested without widgets.
class WizardDraft {
  const WizardDraft({
    this.step = WizardStep.type,
    this.furthest = WizardStep.type,
    this.source = WizardSource.scratch,
    this.templateId,
    this.category = EventCategory.picnic,
    this.title = '',
    this.description = '',
    this.location = '',
    this.pollEnabled = true,
    this.options = const [],
    this.inviteIds = const [],
    this.expectedParticipants = defaultParticipants,
    this.tasks = const [],
    this.budgetText = '',
    this.nextTaskId = 1,
  });

  static const defaultParticipants = 4;
  static const minParticipants = 1;
  static const maxParticipants = 100;

  /// The step on screen.
  final WizardStep step;

  /// The furthest step reached: steps up to it can be jumped to.
  final WizardStep furthest;
  final WizardSource source;

  /// The "Hızlı başlat" template the later steps were filled from.
  final String? templateId;
  final EventCategory category;

  /// Raw field texts; trimmed when the event is created.
  final String title;
  final String description;
  final String location;

  /// "Birden fazla saat öner ve oylatalım"; off: the time is decided later.
  final bool pollEnabled;

  /// Poll options, minute precision, soonest first.
  final List<DateTime> options;

  /// Friends to add as pending members (fake mode only).
  final List<String> inviteIds;

  /// Only for the budget estimate: not stored with the event.
  final int expectedParticipants;
  final List<WizardTask> tasks;

  /// The per-person budget as typed (Turkish format, "1.250,50").
  final String budgetText;
  final int nextTaskId;

  /// A started-from-scratch wizard on its first step.
  static const scratch = WizardDraft();

  /// From an "Oluştur" prefill (template, past event or friends): the
  /// details, tasks and future suggested times, on [step].
  factory WizardDraft.fromPrefill(
    CreatePrefill prefill, {
    required DateTime now,
    required WizardSource source,
    String? templateId,
    WizardStep step = WizardStep.details,
  }) {
    final draft = WizardDraft(
      step: step,
      furthest: step,
      source: source,
      templateId: templateId,
      category: prefill.category,
      title: prefill.title,
      description: prefill.description ?? '',
      location: prefill.location ?? '',
      inviteIds: prefill.inviteIds,
      budgetText: prefill.budgetPerPerson?.toInput() ?? '',
    );
    return draft
        ._withTasks([for (final t in prefill.tasks) (t.title, t.category)])
        ._withSuggestedOptions(prefill.slots, now);
  }

  /// [template] fills the later steps (title, description, tasks, times,
  /// budget); who is invited and the expected count stay.
  WizardDraft applyTemplate(CreateTemplate template, DateTime now) {
    final prefill = CreatePrefill.fromTemplate(template, now);
    return copyWith(
          source: WizardSource.template,
          templateId: template.id,
          category: template.category,
          title: prefill.title,
          description: prefill.description ?? '',
          budgetText: prefill.budgetPerPerson?.toInput() ?? '',
          options: const [],
          tasks: const [],
        )
        ._withTasks([for (final t in prefill.tasks) (t.title, t.category)])
        ._withSuggestedOptions(prefill.slots, now);
  }

  /// "Boş başla" with [category]: what a template filled in is cleared;
  /// fields typed without a template stay.
  WizardDraft startBlank(EventCategory category) {
    if (templateId == null) {
      return copyWith(category: category, source: WizardSource.scratch);
    }
    return WizardDraft(
      step: step,
      furthest: furthest,
      category: category,
      location: location,
      inviteIds: inviteIds,
      expectedParticipants: expectedParticipants,
      nextTaskId: nextTaskId,
    );
  }

  WizardDraft _withTasks(List<(String, TaskCategory)> items) {
    var id = nextTaskId;
    return copyWith(
      tasks: [
        ...tasks,
        for (final (title, category) in items)
          WizardTask(id: 't${id++}', title: title, category: category),
      ],
      nextTaskId: id,
    );
  }

  /// Suggested start times: future ones, without duplicates, at most
  /// [PollRules.maxOptions].
  WizardDraft _withSuggestedOptions(List<DateTime> slots, DateTime now) {
    var draft = this;
    for (final slot in slots) {
      draft = draft.addOption(slot, now: now).$1;
    }
    return draft;
  }

  /// Adds a poll option with the poll's own rules (future, no duplicate,
  /// at most 10). Returns the draft unchanged and the reason when not.
  (WizardDraft, TimeOptionError?) addOption(
    DateTime startsAt, {
    required DateTime now,
  }) {
    final error = PollRules.validateNewOption(startsAt, [
      for (final o in options)
        TimeOption(
          id: '',
          eventId: '',
          startsAt: o,
          createdBy: '',
          createdAt: now,
        ),
    ], now: now);
    if (error != null) return (this, error);
    final added = [...options, TimeOption.toMinute(startsAt)]..sort();
    return (copyWith(options: added), null);
  }

  WizardDraft removeOption(DateTime startsAt) => copyWith(
    options: [
      for (final o in options)
        if (o != TimeOption.toMinute(startsAt)) o,
    ],
  );

  WizardDraft addTask(String title, TaskCategory category, {String? note}) =>
      copyWith(
        tasks: [
          ...tasks,
          WizardTask(
            id: 't$nextTaskId',
            title: title.trim(),
            category: category,
            note: _blankToNull(note),
          ),
        ],
        nextTaskId: nextTaskId + 1,
      );

  WizardDraft updateTask(
    String id,
    String title,
    TaskCategory category, {
    String? note,
  }) => copyWith(
    tasks: [
      for (final t in tasks)
        t.id == id
            ? WizardTask(
                id: id,
                title: title.trim(),
                category: category,
                note: _blankToNull(note),
              )
            : t,
    ],
  );

  WizardDraft removeTask(String id) => copyWith(
    tasks: [
      for (final t in tasks)
        if (t.id != id) t,
    ],
  );

  /// Moves the task [id] by [delta] places (-1 up, 1 down), within the
  /// list.
  WizardDraft moveTask(String id, int delta) {
    final from = tasks.indexWhere((t) => t.id == id);
    if (from < 0) return this;
    final to = (from + delta).clamp(0, tasks.length - 1);
    if (to == from) return this;
    final list = [...tasks];
    final task = list.removeAt(from);
    list.insert(to, task);
    return copyWith(tasks: list);
  }

  WizardDraft toggleInvite(String userId) => copyWith(
    inviteIds: inviteIds.contains(userId)
        ? [
            for (final id in inviteIds)
              if (id != userId) id,
          ]
        : [...inviteIds, userId],
  );

  /// "Gruba göre seç": everyone in [userIds] is invited (those already
  /// chosen stay, order kept).
  WizardDraft addInvites(Iterable<String> userIds) => copyWith(
    inviteIds: [
      ...inviteIds,
      for (final id in userIds.toSet())
        if (!inviteIds.contains(id)) id,
    ],
  );

  WizardDraft withParticipants(int count) => copyWith(
    expectedParticipants: count.clamp(minParticipants, maxParticipants),
  );

  /// The per-person budget in kuruş; null when empty or not a valid amount.
  Money? get budget {
    final text = budgetText.trim();
    return text.isEmpty ? null : Money.tryParse(text);
  }

  /// Budget × expected participants (integer kuruş); null without budget.
  Money? get estimatedTotal =>
      budget == null ? null : budget! * expectedParticipants;

  /// The options still in the future at [now] (only these are added).
  List<DateTime> futureOptions(DateTime now) => [
    for (final o in options)
      if (o.isAfter(now)) o,
  ];

  /// Whether the user put anything in: closing then asks first, and the
  /// hub shows the draft.
  bool get hasContent =>
      templateId != null ||
      title.trim().isNotEmpty ||
      description.trim().isNotEmpty ||
      location.trim().isNotEmpty ||
      options.isNotEmpty ||
      inviteIds.isNotEmpty ||
      tasks.isNotEmpty ||
      budgetText.trim().isNotEmpty;

  /// What keeps [of] from moving on at [now].
  List<WizardIssue> issues(WizardStep of, {required DateTime now}) =>
      switch (of) {
        WizardStep.type => const [],
        WizardStep.details => [
          ?switch (EventDraft.validateTitle(title)) {
            EventFieldError.titleRequired => WizardIssue.titleRequired,
            EventFieldError.titleTooShort => WizardIssue.titleTooShort,
            EventFieldError.titleTooLong => WizardIssue.titleTooLong,
            _ => null,
          },
          if (EventDraft.validateDescription(description) != null)
            WizardIssue.descriptionTooLong,
          if (EventDraft.validateLocation(location) != null)
            WizardIssue.locationTooLong,
        ],
        WizardStep.time => [
          if (pollEnabled && options.isEmpty) WizardIssue.noTimeOptions,
          if (pollEnabled && options.any((o) => !o.isAfter(now)))
            WizardIssue.pastTimeOptions,
        ],
        WizardStep.people => [
          if (expectedParticipants < minParticipants ||
              expectedParticipants > maxParticipants)
            WizardIssue.participantsOutOfRange,
        ],
        WizardStep.tasks => [
          if (tasks.any((t) => !t.isValid)) WizardIssue.invalidTask,
          if (budgetText.trim().isNotEmpty && budget == null)
            WizardIssue.budgetInvalid,
        ],
        WizardStep.summary => [
          for (final s in WizardStep.values)
            if (s != WizardStep.summary) ...issues(s, now: now),
        ],
      };

  /// The first step with an issue, or null when everything is valid.
  WizardStep? firstInvalidStep({required DateTime now}) {
    for (final s in WizardStep.values) {
      if (s != WizardStep.summary && issues(s, now: now).isNotEmpty) return s;
    }
    return null;
  }

  /// [step] → the next one (marking it reached), when [step] has no issue.
  /// Returns the issues otherwise, with the draft unchanged.
  (WizardDraft, List<WizardIssue>) next({required DateTime now}) {
    final found = issues(step, now: now);
    if (found.isNotEmpty || step == WizardStep.summary) return (this, found);
    final to = WizardStep.values[step.index + 1];
    return (
      copyWith(step: to, furthest: to.index > furthest.index ? to : furthest),
      const [],
    );
  }

  WizardDraft back() => step == WizardStep.type
      ? this
      : copyWith(step: WizardStep.values[step.index - 1]);

  /// Jumps to [to] if it was reached before (the summary's "Düzenle", the
  /// progress bar).
  WizardDraft goTo(WizardStep to) =>
      to.index <= furthest.index ? copyWith(step: to) : this;

  /// What the event repository creates.
  EventDraft toEventDraft() => EventDraft(
    title: title,
    description: description,
    location: location,
    category: category,
    budgetPerPerson: budget,
  );

  WizardDraft copyWith({
    WizardStep? step,
    WizardStep? furthest,
    WizardSource? source,
    String? templateId,
    EventCategory? category,
    String? title,
    String? description,
    String? location,
    bool? pollEnabled,
    List<DateTime>? options,
    List<String>? inviteIds,
    int? expectedParticipants,
    List<WizardTask>? tasks,
    String? budgetText,
    int? nextTaskId,
  }) => WizardDraft(
    step: step ?? this.step,
    furthest: furthest ?? this.furthest,
    source: source ?? this.source,
    templateId: templateId ?? this.templateId,
    category: category ?? this.category,
    title: title ?? this.title,
    description: description ?? this.description,
    location: location ?? this.location,
    pollEnabled: pollEnabled ?? this.pollEnabled,
    options: options ?? this.options,
    inviteIds: inviteIds ?? this.inviteIds,
    expectedParticipants: expectedParticipants ?? this.expectedParticipants,
    tasks: tasks ?? this.tasks,
    budgetText: budgetText ?? this.budgetText,
    nextTaskId: nextTaskId ?? this.nextTaskId,
  );

  static String? _blankToNull(String? s) =>
      (s == null || s.trim().isEmpty) ? null : s.trim();
}
