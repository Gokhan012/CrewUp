import '../../../core/widgets/snack.dart';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/widgets/app_card.dart';
import '../../../core/widgets/app_sheet.dart';
import '../../../core/widgets/skeleton.dart';
import '../../../app/routes.dart';
import '../../../app/theme/app_colors.dart';
import '../../../app/theme/app_radii.dart';
import '../../../app/theme/app_text_styles.dart';
import '../../../core/widgets/empty_state.dart';
import '../../auth/presentation/auth_providers.dart';
import '../../events/domain/event_member.dart';
import '../../events/presentation/events_providers.dart';
import '../../events/presentation/events_strings.dart';
import '../domain/photo.dart';
import '../domain/photo_failure.dart';
import 'album_providers.dart';
import 'album_strings.dart';
import 'photo_image.dart';
import 'photo_viewer_screen.dart';

/// Opens the viewer on [photos] starting at [index].
void openViewer(
  BuildContext context,
  String eventId,
  List<Photo> photos,
  int index,
) => context.push(
  AppRoutes.eventViewer(eventId),
  extra: PhotoViewerArgs(
    photoIds: [for (final p in photos) p.id],
    initialIndex: index,
  ),
);

/// Row of up to [max] square thumbnails; tapping opens the album.
class PhotoStrip extends StatelessWidget {
  const PhotoStrip({super.key, required this.photos, required this.max});

  final List<Photo> photos;
  final int max;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        for (final (i, photo) in photos.take(max).indexed) ...[
          if (i > 0) const SizedBox(width: 6),
          Expanded(
            child: AspectRatio(
              aspectRatio: 1,
              child: ClipRRect(
                key: ValueKey('strip-${photo.id}'),
                borderRadius: AppRadii.smallRadius,
                child: PhotoImage(photo: photo, thumbnail: true),
              ),
            ),
          ),
        ],
        // Keep thumbnails the same size when there are fewer photos.
        for (var i = photos.length; i < max; i++) ...[
          const SizedBox(width: 6),
          const Expanded(child: SizedBox()),
        ],
      ],
    );
  }
}

/// "Albüm" card on the event detail.
class AlbumSummaryCard extends ConsumerWidget {
  const AlbumSummaryCard({super.key, required this.eventId});

  final String eventId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final photos = ref.watch(eventPhotosProvider(eventId)).value ?? const [];
    return AppCard(
      onTap: () => context.push(AppRoutes.eventAlbum(eventId)),
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              const Icon(
                Icons.photo_library_outlined,
                size: 32,
                color: AppColors.accent,
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(AlbumStrings.album, style: AppTextStyles.title),
                    const SizedBox(height: 4),
                    Text(
                      photos.isEmpty
                          ? AlbumStrings.noPhotos
                          : AlbumStrings.photoCount(photos.length),
                      style: AppTextStyles.bodySecondary,
                    ),
                  ],
                ),
              ),
              const Icon(Icons.chevron_right_rounded, color: AppColors.accent),
            ],
          ),
          if (photos.isNotEmpty) ...[
            const SizedBox(height: 12),
            PhotoStrip(photos: photos, max: 4),
          ],
        ],
      ),
    );
  }
}

enum _Filter { all, mine }

class AlbumScreen extends ConsumerStatefulWidget {
  const AlbumScreen({super.key, required this.eventId});

  final String eventId;

  @override
  ConsumerState<AlbumScreen> createState() => _AlbumScreenState();
}

class _AlbumScreenState extends ConsumerState<AlbumScreen> {
  _Filter _filter = _Filter.all;

  /// Number of photos being uploaded; 0 when idle.
  int _uploading = 0;

  Future<void> _chooseSource() async {
    final fromCamera = await showAppSheet<bool>(
      context: context,
      builder: (context) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ListTile(
              leading: const Icon(Icons.photo_library_outlined),
              title: const Text(AlbumStrings.gallery),
              onTap: () => Navigator.pop(context, false),
            ),
            ListTile(
              leading: const Icon(Icons.photo_camera_outlined),
              title: const Text(AlbumStrings.camera),
              onTap: () => Navigator.pop(context, true),
            ),
          ],
        ),
      ),
    );
    if (fromCamera == null || !mounted) return;
    await _upload(fromCamera: fromCamera);
  }

  Future<void> _upload({required bool fromCamera}) async {
    final userId = ref.read(currentUserProvider)?.id;
    if (_uploading > 0 || userId == null) return;
    final picker = ref.read(photoPickerProvider);
    List<PickedPhoto> files;
    try {
      files = fromCamera
          ? await picker.pickFromCamera()
          : await picker.pickFromGallery();
    } catch (_) {
      if (mounted) showMessage(context, AlbumStrings.pickFailed);
      return;
    }
    if (files.isEmpty || !mounted) return;
    setState(() => _uploading = files.length);
    try {
      final added = await ref
          .read(photoRepositoryProvider)
          .addPhotos(widget.eventId, files, userId: userId);
      if (mounted) showMessage(context, AlbumStrings.uploaded(added.length));
    } catch (error) {
      final failure = error is PhotoFailure
          ? error
          : UnknownPhotoFailure(error);
      if (mounted) showMessage(context, AlbumStrings.failure(failure));
    } finally {
      if (mounted) setState(() => _uploading = 0);
    }
  }

  @override
  Widget build(BuildContext context) {
    final userId = ref.watch(currentUserProvider.select((user) => user?.id));
    final photos = ref.watch(eventPhotosProvider(widget.eventId));
    final members = ref.watch(eventMembersProvider(widget.eventId)).value;
    final me = members?.where((m) => m.userId == userId).firstOrNull;
    final canUpload = me != null && (me.rsvp != Rsvp.no || me.isOwner);

    final shown = (photos.value ?? const <Photo>[])
        .where((p) => _filter == _Filter.all || p.uploaderId == userId)
        .toList();

    return Scaffold(
      appBar: AppBar(title: const Text(AlbumStrings.album)),
      floatingActionButton: canUpload
          ? FloatingActionButton.extended(
              onPressed: _uploading > 0 ? null : _chooseSource,
              backgroundColor: AppColors.accent,
              foregroundColor: Colors.white,
              shape: const StadiumBorder(),
              icon: const Icon(Icons.add_a_photo_outlined),
              label: const Text(AlbumStrings.addPhotos),
            )
          : null,
      body: photos.hasError
          ? const Center(child: Text(EventsStrings.loadError))
          : !photos.hasValue || members == null
          ? const SkeletonList(count: 3)
          : me == null
          ? const Padding(
              padding: EdgeInsets.all(20),
              child: EmptyState(
                icon: Icons.event_busy_outlined,
                title: EventsStrings.notFound,
                message: EventsStrings.notFoundBody,
              ),
            )
          : Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Padding(
                  padding: const EdgeInsets.fromLTRB(20, 4, 20, 8),
                  child: Wrap(
                    spacing: 8,
                    children: [
                      for (final filter in _Filter.values)
                        ChoiceChip(
                          label: Text(
                            filter == _Filter.all
                                ? AlbumStrings.filterAll
                                : AlbumStrings.filterMine,
                          ),
                          selected: _filter == filter,
                          showCheckmark: false,
                          onSelected: (_) => setState(() => _filter = filter),
                        ),
                    ],
                  ),
                ),
                if (_uploading > 0)
                  Padding(
                    padding: const EdgeInsets.fromLTRB(20, 0, 20, 8),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Text(
                          AlbumStrings.uploading(_uploading),
                          style: AppTextStyles.bodySecondary,
                        ),
                        const SizedBox(height: 6),
                        const LinearProgressIndicator(),
                      ],
                    ),
                  ),
                Expanded(
                  child: shown.isEmpty
                      ? const Padding(
                          padding: EdgeInsets.all(20),
                          child: Align(
                            alignment: Alignment.topCenter,
                            child: EmptyState(
                              icon: Icons.photo_library_outlined,
                              title: AlbumStrings.noPhotos,
                              message: AlbumStrings.noPhotosHint,
                            ),
                          ),
                        )
                      : GridView.builder(
                          padding: const EdgeInsets.fromLTRB(20, 0, 20, 96),
                          gridDelegate:
                              const SliverGridDelegateWithFixedCrossAxisCount(
                                crossAxisCount: 3,
                                mainAxisSpacing: 6,
                                crossAxisSpacing: 6,
                              ),
                          itemCount: shown.length,
                          itemBuilder: (context, i) => _GridPhoto(
                            key: ValueKey('grid-${shown[i].id}'),
                            photo: shown[i],
                            number: i + 1,
                            onTap: () =>
                                openViewer(context, widget.eventId, shown, i),
                          ),
                        ),
                ),
              ],
            ),
    );
  }
}

/// A grid cell: the photo as a button that screen readers announce with
/// its number and uploader.
class _GridPhoto extends ConsumerWidget {
  const _GridPhoto({
    super.key,
    required this.photo,
    required this.number,
    required this.onTap,
  });

  final Photo photo;
  final int number;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final name =
        ref.watch(profileProvider(photo.uploaderId)).value?.firstName ?? '';
    return Semantics(
      button: true,
      label: AlbumStrings.photoSemantics(number, name),
      excludeSemantics: true,
      child: GestureDetector(
        onTap: onTap,
        child: ClipRRect(
          borderRadius: AppRadii.smallRadius,
          child: PhotoImage(photo: photo, thumbnail: true),
        ),
      ),
    );
  }
}
