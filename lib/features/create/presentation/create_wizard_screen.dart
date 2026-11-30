import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../app/routes.dart';
import '../../../app/theme/app_colors.dart';
import '../../../app/theme/app_spacing.dart';
import '../../../app/theme/app_text_styles.dart';
import '../../../core/motion.dart';
import '../../../core/widgets/fade_switcher.dart';
import '../../../core/widgets/gradient_button.dart';
import '../../auth/presentation/auth_providers.dart';
import '../../events/presentation/widgets/event_widgets.dart';
import '../domain/create_wizard.dart';
import 'create_strings.dart';
import 'create_wizard_controller.dart';
import 'wizard_basics_steps.dart';
import 'wizard_plan_steps.dart';
import 'wizard_widgets.dart';

enum _CloseChoice { keep, discard }

class CreateWizardScreen extends ConsumerStatefulWidget {
  const CreateWizardScreen({super.key});

  static const successDuration = Duration(milliseconds: 700);

  @override
  ConsumerState<CreateWizardScreen> createState() => _CreateWizardScreenState();
}

class _CreateWizardScreenState extends ConsumerState<CreateWizardScreen> {
  bool _showErrors = false;
  bool _submitting = false;
  bool _succeeded = false;

  CreateWizardController get _controller =>
      ref.read(createWizardProvider.notifier);

  WizardDraft get _draft => _controller.draft;

  void _onStepChanged() {
    FocusScope.of(context).unfocus();
    setState(() => _showErrors = false);
  }

  void _next() {
    final issues = _controller.next();
    if (issues.isEmpty) return _onStepChanged();
    setState(() => _showErrors = true);
  }

  void _back() {
    _controller.back();
    _onStepChanged();
  }

  void _goTo(WizardStep step) {
    _controller.goTo(step);
    _onStepChanged();
  }

  Future<void> _close() async {
    if (!_draft.hasContent) {
      _controller.discard();
      if (mounted) context.pop();
      return;
    }
    final choice = await showDialog<_CloseChoice>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text(CreateStrings.closeTitle),
        content: const Text(CreateStrings.closeBody),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text(CreateStrings.closeStay),
          ),
          TextButton(
            onPressed: () => Navigator.pop(context, _CloseChoice.discard),
            style: TextButton.styleFrom(foregroundColor: AppColors.error),
            child: const Text(CreateStrings.closeDiscard),
          ),
          TextButton(
            onPressed: () => Navigator.pop(context, _CloseChoice.keep),
            child: const Text(CreateStrings.closeKeep),
          ),
        ],
      ),
    );
    if (choice == null || !mounted) return;
    if (choice == _CloseChoice.discard) _controller.discard();
    context.pop();
  }

  void _onBack() {
    if (_submitting || _succeeded) return;
    _draft.step == WizardStep.type ? _close() : _back();
  }

  Future<void> _create() async {
    if (_submitting) return;
    final invalid = _controller.firstInvalidStep();
    if (invalid != null) {
      _controller.goTo(invalid);
      setState(() => _showErrors = true);
      return;
    }
    final user = ref.read(currentUserProvider);
    if (user == null) return;
    setState(() => _submitting = true);
    final controller = _controller;
    final messenger = ScaffoldMessenger.of(context);
    try {
      final created = await createFromWizard(ref, _draft, userId: user.id);
      if (!mounted) return;
      setState(() => _succeeded = true);
      await Future<void>.delayed(
        Motion.duration(context, CreateWizardScreen.successDuration),
      );
      if (!mounted) return;
      context.pushReplacement(AppRoutes.event(created.event.id));
      controller.discard();
      if (created.notAdded.isNotEmpty) {
        messenger.showSnackBar(
          SnackBar(
            content: Text(
              '${CreateStrings.extrasFailed}${created.notAdded.join(', ')}.',
            ),
          ),
        );
      }
    } catch (error) {
      if (mounted) {
        setState(() => _submitting = false);
        showEventError(context, error);
      }
    }
  }

  Widget _stepBody(WizardDraft draft) => switch (draft.step) {
    WizardStep.type => const TypeStep(),
    WizardStep.details => DetailsStep(showErrors: _showErrors),
    WizardStep.time => TimeStep(showErrors: _showErrors),
    WizardStep.people => PeopleStep(showErrors: _showErrors),
    WizardStep.tasks => TasksStep(showErrors: _showErrors),
    WizardStep.summary => const SummaryStep(),
  };

  @override
  Widget build(BuildContext context) {
    final draft = ref.watch(createWizardProvider) ?? WizardDraft.scratch;
    final last = draft.step == WizardStep.summary;
    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) _onBack();
      },
      child: Scaffold(
        appBar: AppBar(
          leading: IconButton(
            key: const ValueKey('wizard-close'),
            tooltip: CreateStrings.close,
            icon: const Icon(Icons.close_rounded),
            onPressed: _submitting ? null : _close,
          ),
          title: const Text(CreateStrings.wizardTitle),
        ),
        body: Stack(
          children: [
            Column(
              children: [
                Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: AppSpacing.lg,
                  ),
                  child: StepProgress(draft: draft, onTap: _goTo),
                ),
                Expanded(
                  child: FadeSwitcher(
                    child: KeyedSubtree(
                      key: ValueKey(draft.step),
                      child: _stepBody(draft),
                    ),
                  ),
                ),
                _NavBar(
                  showBack: draft.step != WizardStep.type,
                  last: last,
                  busy: _submitting,
                  onBack: _back,
                  onNext: last ? _create : _next,
                ),
              ],
            ),
            if (_succeeded) const Positioned.fill(child: _Success()),
          ],
        ),
      ),
    );
  }
}

class _NavBar extends StatelessWidget {
  const _NavBar({
    required this.showBack,
    required this.last,
    required this.busy,
    required this.onBack,
    required this.onNext,
  });

  final bool showBack;
  final bool last;
  final bool busy;
  final VoidCallback onBack;
  final VoidCallback onNext;

  @override
  Widget build(BuildContext context) {
    return DecoratedBox(
      decoration: const BoxDecoration(
        color: AppColors.card,
        border: Border(top: BorderSide(color: AppColors.border)),
      ),
      child: SafeArea(
        top: false,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(
            AppSpacing.lg,
            AppSpacing.md,
            AppSpacing.lg,
            AppSpacing.md,
          ),
          child: Row(
            children: [
              if (showBack) ...[
                OutlinedButton.icon(
                  key: const ValueKey('wizard-back'),
                  onPressed: busy ? null : onBack,
                  icon: const Icon(Icons.arrow_back_rounded),
                  label: const Text(CreateStrings.back),
                ),
                const SizedBox(width: AppSpacing.md),
              ],
              Expanded(
                child: GradientButton(
                  key: const ValueKey('wizard-next'),
                  label: last ? CreateStrings.create : CreateStrings.next,
                  showArrow: !last,
                  isLoading: busy,
                  onPressed: onNext,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _Success extends StatelessWidget {
  const _Success();

  @override
  Widget build(BuildContext context) {
    return ColoredBox(
      key: const ValueKey('wizard-success'),
      color: AppColors.background.withValues(alpha: 0.94),
      child: Center(
        child: TweenAnimationBuilder<double>(
          tween: Tween(begin: 0, end: 1),
          duration: Motion.duration(context, Motion.long),
          curve: Motion.enter,
          builder: (context, t, child) => Opacity(
            opacity: t,
            child: Transform.scale(scale: 0.6 + 0.4 * t, child: child),
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: 96,
                height: 96,
                decoration: const BoxDecoration(
                  gradient: AppGradients.primary,
                  shape: BoxShape.circle,
                ),
                child: const Icon(
                  Icons.check_rounded,
                  color: Colors.white,
                  size: 56,
                ),
              ),
              const SizedBox(height: AppSpacing.lg),
              const Text(CreateStrings.created, style: AppTextStyles.title),
            ],
          ),
        ),
      ),
    );
  }
}
