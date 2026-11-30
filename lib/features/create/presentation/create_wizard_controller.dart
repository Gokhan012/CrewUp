import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/capabilities.dart';
import '../../../core/clock.dart';
import '../../auth/presentation/auth_providers.dart';
import '../../events/data/event_repository.dart';
import '../../events/domain/event.dart';
import '../../events/presentation/events_providers.dart';
import '../../friends/data/friend_repository.dart';
import '../../friends/presentation/friends_providers.dart';
import '../../poll/data/poll_repository.dart';
import '../../poll/domain/poll.dart';
import '../../poll/presentation/poll_providers.dart';
import '../../tasks/data/task_repository.dart';
import '../../tasks/presentation/tasks_providers.dart';
import '../domain/create_prefill.dart';
import '../domain/create_template.dart';
import '../domain/create_wizard.dart';
import 'create_strings.dart';

final createWizardProvider =
    NotifierProvider<CreateWizardController, WizardDraft?>(
      CreateWizardController.new,
    );

class CreateWizardController extends Notifier<WizardDraft?> {
  @override
  WizardDraft? build() {
    ref.watch(currentUserProvider.select((user) => user?.id));
    return null;
  }

  DateTime get _now => ref.read(clockProvider)();

  WizardDraft get draft => state ?? WizardDraft.scratch;

  void startScratch() => state = WizardDraft.scratch;

  void startFromTemplate(CreateTemplate template) {
    state = WizardDraft.scratch
        .applyTemplate(template, _now)
        .copyWith(step: WizardStep.details, furthest: WizardStep.details);
  }

  void startFromPrefill(
    CreatePrefill prefill,
    WizardSource source, {
    WizardStep step = WizardStep.details,
  }) {
    state = WizardDraft.fromPrefill(
      prefill,
      now: _now,
      source: source,
      step: step,
    );
  }

  void update(WizardDraft Function(WizardDraft draft) change) =>
      state = change(draft);

  WizardDraft _fitted(WizardDraft draft) {
    final can = ref.read(capabilitiesProvider);
    return draft.copyWith(
      pollEnabled: can.poll ? null : false,
      tasks: can.tasks ? null : const [],
      inviteIds: can.friends ? null : const [],
    );
  }

  List<WizardIssue> next() {
    final (moved, issues) = _fitted(draft).next(now: _now);
    state = moved;
    return issues;
  }

  WizardStep? firstInvalidStep() {
    state = _fitted(draft);
    return draft.firstInvalidStep(now: _now);
  }

  void back() => state = draft.back();

  void goTo(WizardStep step) => state = draft.goTo(step);

  TimeOptionError? addOption(DateTime startsAt) {
    final (added, error) = draft.addOption(startsAt, now: _now);
    state = added;
    return error;
  }

  void discard() => state = null;
}

class CreatedEvent {
  const CreatedEvent(this.event, this.notAdded);

  final Event event;

  final List<String> notAdded;
}

Future<CreatedEvent> createFromDraft(
  WizardDraft draft, {
  required String userId,
  required DateTime now,
  required EventRepository events,
  TaskRepository? tasks,
  PollRepository? poll,
  FriendRepository? friends,
}) async {
  final event = await events.createEvent(draft.toEventDraft(), userId: userId);
  final notAdded = <String>[];

  if (tasks != null) {
    var failed = 0;
    for (final task in draft.tasks) {
      try {
        await tasks.addTask(event.id, task.toDraft(), userId: userId);
      } catch (_) {
        failed++;
      }
    }
    if (failed > 0) notAdded.add(CreateStrings.failedTasks(failed));
  }

  if (poll != null && draft.pollEnabled) {
    var failed = 0;
    for (final option in draft.futureOptions(now)) {
      try {
        await poll.addOption(event.id, option, userId: userId);
      } catch (_) {
        failed++;
      }
    }
    if (failed > 0) notAdded.add(CreateStrings.failedSlots(failed));
  }

  if (friends != null && draft.inviteIds.isNotEmpty) {
    try {
      await friends.inviteToEvent(event.id, draft.inviteIds, userId: userId);
    } catch (_) {
      notAdded.add(CreateStrings.failedInvites);
    }
  }
  return CreatedEvent(event, notAdded);
}

Future<CreatedEvent> createFromWizard(
  WidgetRef ref,
  WizardDraft draft, {
  required String userId,
}) {
  final can = ref.read(capabilitiesProvider);
  return createFromDraft(
    draft,
    userId: userId,
    now: ref.read(clockProvider)(),
    events: ref.read(eventRepositoryProvider),
    tasks: can.tasks ? ref.read(taskRepositoryProvider) : null,
    poll: can.poll ? ref.read(pollRepositoryProvider) : null,
    friends: can.friends ? ref.read(friendRepositoryProvider) : null,
  );
}
