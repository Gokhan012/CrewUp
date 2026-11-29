import '../../../core/widgets/form_label.dart';
import '../../../core/widgets/snack.dart';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/widgets/loading_scaffold.dart';
import '../../../app/theme/app_colors.dart';
import '../../../app/theme/app_theme.dart';
import '../../../core/widgets/gradient_button.dart';
import '../../../core/money.dart';
import '../../auth/presentation/auth_providers.dart';
import '../domain/event.dart';
import '../domain/event_draft.dart';
import 'event_styles.dart';
import 'events_providers.dart';
import 'events_strings.dart';
import 'widgets/event_widgets.dart';

/// Edits an event (owner only). New events are made in the create wizard
/// (features/create).
class EventFormScreen extends ConsumerWidget {
  const EventFormScreen({super.key, required this.eventId});

  final String eventId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return ref
        .watch(eventProvider(eventId))
        .when(
          data: (event) => event == null
              ? Scaffold(
                  appBar: AppBar(),
                  body: const Center(child: Text(EventsStrings.notFound)),
                )
              : _EventForm(initial: event),
          loading: () => const LoadingScaffold(),
          error: (_, _) => Scaffold(
            appBar: AppBar(),
            body: const Center(child: Text(EventsStrings.loadError)),
          ),
        );
  }
}

class _EventForm extends ConsumerStatefulWidget {
  const _EventForm({required this.initial});

  final Event initial;

  @override
  ConsumerState<_EventForm> createState() => _EventFormState();
}

class _EventFormState extends ConsumerState<_EventForm> {
  final _formKey = GlobalKey<FormState>();
  late final _title = TextEditingController(text: widget.initial.title);
  late final _description = TextEditingController(
    text: widget.initial.description,
  );
  late final _location = TextEditingController(text: widget.initial.location);
  late EventCategory _category = widget.initial.category;
  late final _budget = TextEditingController(
    text: widget.initial.budgetPerPerson?.toInput(),
  );

  bool _submitting = false;

  @override
  void dispose() {
    _title.dispose();
    _description.dispose();
    _location.dispose();
    _budget.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (_submitting || !_formKey.currentState!.validate()) return;
    final user = ref.read(currentUserProvider);
    if (user == null) return;
    setState(() => _submitting = true);
    final draft = EventDraft(
      title: _title.text,
      description: _description.text,
      location: _location.text,
      category: _category,
      budgetPerPerson: Money.tryParse(_budget.text),
    );
    try {
      await ref
          .read(eventRepositoryProvider)
          .updateEvent(widget.initial.id, draft, userId: user.id);
      if (!mounted) return;
      showMessage(context, EventsStrings.saved);
      context.pop();
    } catch (error) {
      if (mounted) showEventError(context, error);
    } finally {
      if (mounted) setState(() => _submitting = false);
    }
  }

  String? _message(EventFieldError? error) =>
      error == null ? null : EventsStrings.fieldError(error);

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text(EventsStrings.editTitle)),
      body: SafeArea(
        child: Form(
          key: _formKey,
          // Not a ListView: every field must stay built to be validated.
          child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(20, 8, 20, 32),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                const FormLabel(EventsStrings.titleLabel),
                TextFormField(
                  controller: _title,
                  textCapitalization: TextCapitalization.sentences,
                  textInputAction: TextInputAction.next,
                  decoration: const InputDecoration(
                    hintText: EventsStrings.titleHint,
                    prefixIcon: Icon(Icons.edit_outlined),
                  ),
                  validator: (v) => _message(EventDraft.validateTitle(v)),
                ),
                const FormLabel(EventsStrings.locationLabel),
                TextFormField(
                  controller: _location,
                  textCapitalization: TextCapitalization.sentences,
                  textInputAction: TextInputAction.next,
                  decoration: const InputDecoration(
                    hintText: EventsStrings.locationHint,
                    prefixIcon: Icon(Icons.place_outlined),
                  ),
                  validator: (v) => _message(EventDraft.validateLocation(v)),
                ),
                const FormLabel(EventsStrings.descriptionLabel),
                Theme(
                  data: AppTheme.multiline(Theme.of(context)),
                  child: TextFormField(
                    controller: _description,
                    textCapitalization: TextCapitalization.sentences,
                    minLines: 3,
                    maxLines: 6,
                    decoration: const InputDecoration(
                      hintText: EventsStrings.descriptionHint,
                    ),
                    validator: (v) =>
                        _message(EventDraft.validateDescription(v)),
                  ),
                ),
                const FormLabel(EventsStrings.categoryLabel),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    for (final category in EventCategory.values)
                      ChoiceChip(
                        avatar: Icon(
                          category.icon,
                          size: 18,
                          color: _category == category
                              ? category.color
                              : AppColors.textSecondary,
                        ),
                        showCheckmark: false,
                        label: Text(EventsStrings.category(category)),
                        selected: _category == category,
                        selectedColor: category.color.withValues(alpha: 0.15),
                        side: BorderSide(
                          color: _category == category
                              ? category.color
                              : AppColors.border,
                        ),
                        onSelected: (_) => setState(() => _category = category),
                      ),
                  ],
                ),
                const FormLabel(EventsStrings.budgetLabel),
                TextFormField(
                  controller: _budget,
                  keyboardType: const TextInputType.numberWithOptions(
                    decimal: true,
                  ),
                  decoration: const InputDecoration(
                    hintText: EventsStrings.budgetHint,
                    prefixIcon: Icon(Icons.account_balance_wallet_outlined),
                    suffixText: '₺',
                  ),
                  validator: (v) =>
                      (v ?? '').trim().isEmpty || Money.tryParse(v!) != null
                      ? null
                      : EventsStrings.budgetInvalid,
                ),
                const SizedBox(height: 28),
                GradientButton(
                  label: EventsStrings.saveButton,
                  isLoading: _submitting,
                  onPressed: _submit,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
