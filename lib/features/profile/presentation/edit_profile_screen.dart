import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../app/theme/app_spacing.dart';
import '../../../core/capabilities.dart';
import '../../../core/logging/app_logger.dart';
import '../../../core/widgets/app_sheet.dart';
import '../../../core/widgets/confirm_dialog.dart';
import '../../../core/widgets/form_label.dart';
import '../../../core/widgets/gradient_button.dart';
import '../../../core/widgets/snack.dart';
import '../../auth/domain/app_user.dart';
import '../../auth/presentation/auth_providers.dart';
import '../../auth/presentation/widgets/auth_layout.dart';
import '../domain/profile_name.dart';
import 'avatar_picker.dart';
import 'profile_providers.dart';
import 'profile_strings.dart';
import 'widgets/profile_hero.dart';

/// Edits my name and, where photos can be stored, my profile photo.
class EditProfileScreen extends ConsumerWidget {
  const EditProfileScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final user = ref.watch(currentUserProvider);
    // Signed out: the router is leaving this page.
    if (user == null) return const Scaffold();
    return _EditForm(key: ValueKey(user.id), user: user);
  }
}

enum _PhotoChoice { gallery, camera, remove }

class _EditForm extends ConsumerStatefulWidget {
  const _EditForm({super.key, required this.user});

  final AppUser user;

  @override
  ConsumerState<_EditForm> createState() => _EditFormState();
}

class _EditFormState extends ConsumerState<_EditForm> {
  late final _original = widget.user;
  late final _name = TextEditingController(text: _original.fullName);
  late String? _avatarUrl = _original.avatarUrl;
  bool _picking = false;
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    _name.addListener(() => setState(() {}));
  }

  @override
  void dispose() {
    _name.dispose();
    super.dispose();
  }

  bool get _photoChanged => _avatarUrl != _original.avatarUrl;

  bool get _dirty =>
      _photoChanged || _name.text.trim() != _original.fullName.trim();

  bool get _valid => ProfileName.validate(_name.text) == null;

  Future<void> _changePhoto() async {
    final choice = await showAppSheet<_PhotoChoice>(
      context: context,
      builder: (_) => _PhotoSheet(hasPhoto: _avatarUrl != null),
    );
    if (choice == null || !mounted) return;
    if (choice == _PhotoChoice.remove) {
      setState(() => _avatarUrl = null);
      return;
    }
    setState(() => _picking = true);
    try {
      final path = await ref
          .read(avatarPickerProvider)
          .pick(
            choice == _PhotoChoice.camera
                ? AvatarSource.camera
                : AvatarSource.gallery,
          );
      if (path != null && mounted) setState(() => _avatarUrl = path);
    } catch (error, stack) {
      AppLogger.error('PROFILE', 'profile.pickPhoto', error, stack);
      if (mounted) showMessage(context, ProfileStrings.pickFailed);
    } finally {
      if (mounted) setState(() => _picking = false);
    }
  }

  Future<void> _save() async {
    if (_saving || _picking || !_dirty || !_valid) return;
    setState(() => _saving = true);
    try {
      final avatarUrl = _avatarUrl;
      await ref
          .read(currentUserProvider.notifier)
          .updateProfile(
            fullName: _name.text,
            avatarUrl: _photoChanged ? () => avatarUrl : null,
          );
      if (!mounted) return;
      showMessage(context, ProfileStrings.saved);
      context.pop();
    } catch (error) {
      if (!mounted) return;
      setState(() => _saving = false);
      showAuthError(context, error);
    }
  }

  Future<void> _askDiscard() async {
    if (_saving) return;
    final discard = await showConfirmDialog(
      context,
      title: ProfileStrings.discardTitle,
      body: ProfileStrings.discardBody,
      action: ProfileStrings.discard,
      cancel: ProfileStrings.keepEditing,
    );
    if (discard && mounted) context.pop();
  }

  @override
  Widget build(BuildContext context) {
    final can = ref.watch(capabilitiesProvider);
    final error = ProfileName.validate(_name.text);
    return PopScope(
      canPop: !_dirty && !_saving,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) _askDiscard();
      },
      child: Scaffold(
        appBar: AppBar(title: const Text(ProfileStrings.edit)),
        body: SafeArea(
          child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(
              AppSpacing.screen,
              AppSpacing.lg,
              AppSpacing.screen,
              AppSpacing.xxxl,
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Center(
                  child: RingedAvatar(
                    key: const ValueKey('edit-avatar'),
                    user: widget.user,
                    avatarUrl: _avatarUrl,
                    size: ProfileHero.avatarSize,
                  ),
                ),
                if (can.avatarPhotos)
                  Center(
                    child: TextButton.icon(
                      key: const ValueKey('edit-photo'),
                      style: TextButton.styleFrom(
                        minimumSize: const Size(48, 48),
                      ),
                      onPressed: _picking || _saving ? null : _changePhoto,
                      icon: const Icon(Icons.photo_camera_outlined),
                      label: Text(
                        _avatarUrl == null
                            ? ProfileStrings.addPhoto
                            : ProfileStrings.changePhoto,
                      ),
                    ),
                  ),
                const FormLabel(ProfileStrings.nameLabel),
                TextField(
                  key: const ValueKey('edit-name'),
                  controller: _name,
                  enabled: !_saving,
                  keyboardType: TextInputType.name,
                  textCapitalization: TextCapitalization.words,
                  textInputAction: TextInputAction.done,
                  autofillHints: const [AutofillHints.name],
                  onSubmitted: (_) => _save(),
                  decoration: InputDecoration(
                    hintText: ProfileStrings.nameHint,
                    prefixIcon: const Icon(Icons.person_outline_rounded),
                    counterText: ProfileStrings.nameCounter(
                      ProfileName.length(_name.text),
                    ),
                    errorText: error == null
                        ? null
                        : ProfileStrings.nameError(error),
                  ),
                ),
                const SizedBox(height: AppSpacing.xxl),
                GradientButton(
                  key: const ValueKey('edit-save'),
                  label: ProfileStrings.save,
                  showArrow: false,
                  isLoading: _saving,
                  onPressed: _dirty && _valid && !_picking ? _save : null,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _PhotoSheet extends StatelessWidget {
  const _PhotoSheet({required this.hasPhoto});

  final bool hasPhoto;

  @override
  Widget build(BuildContext context) {
    Widget tile(IconData icon, String label, _PhotoChoice choice) => ListTile(
      leading: Icon(icon),
      title: Text(label),
      onTap: () => Navigator.pop(context, choice),
    );
    return SafeArea(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          tile(
            Icons.photo_library_outlined,
            ProfileStrings.fromGallery,
            _PhotoChoice.gallery,
          ),
          tile(
            Icons.photo_camera_outlined,
            ProfileStrings.fromCamera,
            _PhotoChoice.camera,
          ),
          if (hasPhoto)
            tile(
              Icons.delete_outline_rounded,
              ProfileStrings.removePhoto,
              _PhotoChoice.remove,
            ),
        ],
      ),
    );
  }
}
