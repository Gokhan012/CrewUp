import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../app/routes.dart';
import '../../../app/theme/app_colors.dart';
import '../../../app/theme/app_radii.dart';
import '../../../app/theme/app_text_styles.dart';
import '../../../core/widgets/failure_text.dart';
import '../../../core/widgets/gradient_button.dart';
import '../../auth/presentation/auth_providers.dart';
import '../data/event_repository.dart';
import '../domain/event_failure.dart';
import '../domain/invite_code.dart';
import 'events_providers.dart';
import 'events_strings.dart';
import 'widgets/event_widgets.dart';

class JoinEventScreen extends ConsumerStatefulWidget {
  const JoinEventScreen({super.key, this.initialCode});

  /// Prefilled and checked right away (e.g. from search).
  final String? initialCode;

  @override
  ConsumerState<JoinEventScreen> createState() => _JoinEventScreenState();
}

class _JoinEventScreenState extends ConsumerState<JoinEventScreen> {
  late final _code = TextEditingController(text: widget.initialCode);

  @override
  void initState() {
    super.initState();
    if ((widget.initialCode ?? '').isNotEmpty) {
      WidgetsBinding.instance.addPostFrameCallback((_) => _check());
    }
  }

  EventInvitePreview? _preview;
  String? _error;
  bool _errorUnknown = false;
  bool _busy = false;

  @override
  void dispose() {
    _code.dispose();
    super.dispose();
  }

  void _onChanged(String _) {
    if (_preview != null || _error != null) {
      setState(() {
        _preview = null;
        _error = null;
      });
    }
  }

  String _messageFor(Object error) {
    _errorUnknown = error is! EventFailure || error is UnknownEventFailure;
    return _message(error);
  }

  String _message(Object error) => switch (error) {
    EventNotFound() => EventsStrings.codeNotFound,
    EventFailure() => EventsStrings.failure(error),
    _ => EventsStrings.failure(UnknownEventFailure(error)),
  };

  Future<void> _check() async {
    if (_busy) return;
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      final preview = await ref
          .read(eventRepositoryProvider)
          .findByInviteCode(_code.text);
      if (mounted) setState(() => _preview = preview);
    } catch (error) {
      if (mounted) setState(() => _error = _messageFor(error));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _join() async {
    final user = ref.read(currentUserProvider);
    if (_busy || user == null) return;
    setState(() => _busy = true);
    try {
      final member = await ref
          .read(eventRepositoryProvider)
          .joinByCode(_code.text, userId: user.id);
      if (mounted) context.pushReplacement(AppRoutes.event(member.eventId));
    } catch (error) {
      if (mounted) {
        setState(() {
          _preview = null;
          _error = _messageFor(error);
        });
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final preview = _preview;
    return Scaffold(
      appBar: AppBar(title: const Text(EventsStrings.joinTitle)),
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(20, 8, 20, 32),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const Text(EventsStrings.joinBody, style: AppTextStyles.body),
              const SizedBox(height: 20),
              TextField(
                controller: _code,
                autofocus: true,
                textAlign: TextAlign.center,
                textCapitalization: TextCapitalization.characters,
                autocorrect: false,
                enableSuggestions: false,
                inputFormatters: [
                  _InviteCodeFormatter(),
                  LengthLimitingTextInputFormatter(InviteCode.length),
                ],
                style: AppTextStyles.display.copyWith(letterSpacing: 8),
                decoration: InputDecoration(
                  hintText: EventsStrings.codeHint,
                  hintStyle: AppTextStyles.display.copyWith(
                    letterSpacing: 8,
                    color: AppColors.border,
                  ),
                  errorText: _error,
                ),
                onChanged: _onChanged,
                onSubmitted: (_) => _check(),
              ),
              if (_error != null && _errorUnknown) const DebugErrorDetail(),
              const SizedBox(height: 20),
              if (preview == null)
                GradientButton(
                  label: EventsStrings.checkCode,
                  isLoading: _busy,
                  onPressed: _check,
                )
              else ...[
                _PreviewCard(preview: preview),
                const SizedBox(height: 20),
                GradientButton(
                  label: EventsStrings.join,
                  isLoading: _busy,
                  onPressed: _join,
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

/// Shows the code in upper case while typing: ASCII letters only (no
/// toUpperCase on Turkish letters) and no whitespace.
class _InviteCodeFormatter extends TextInputFormatter {
  @override
  TextEditingValue formatEditUpdate(
    TextEditingValue oldValue,
    TextEditingValue newValue,
  ) {
    final text = String.fromCharCodes([
      for (final unit in newValue.text.codeUnits)
        if (unit != 0x20) (unit >= 0x61 && unit <= 0x7A) ? unit - 0x20 : unit,
    ]);
    return TextEditingValue(
      text: text,
      selection: TextSelection.collapsed(offset: text.length),
    );
  }
}

class _PreviewCard extends StatelessWidget {
  const _PreviewCard({required this.preview});

  final EventInvitePreview preview;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: AppColors.card,
        borderRadius: AppRadii.cardRadius,
        boxShadow: AppShadows.soft,
      ),
      child: Row(
        children: [
          CategoryBadge(category: preview.category),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  preview.title,
                  style: AppTextStyles.title.copyWith(fontSize: 16),
                ),
                const SizedBox(height: 2),
                Text(
                  EventsStrings.category(preview.category),
                  style: AppTextStyles.label.copyWith(color: AppColors.accent),
                ),
                const SizedBox(height: 6),
                IconLine(
                  icon: Icons.person_outline_rounded,
                  text: EventsStrings.organizedBy(preview.ownerName),
                ),
                const SizedBox(height: 2),
                IconLine(
                  icon: Icons.groups_outlined,
                  text: EventsStrings.memberCount(preview.memberCount),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
