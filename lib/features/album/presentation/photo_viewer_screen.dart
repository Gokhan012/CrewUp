import '../../../core/widgets/snack.dart';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../app/theme/app_colors.dart';
import '../../../app/theme/app_radii.dart';
import '../../../app/theme/app_spacing.dart';
import '../../../app/theme/app_text_styles.dart';
import '../../../core/clock.dart';
import '../../../core/relative_time.dart';
import '../../../core/widgets/confirm_dialog.dart';
import '../../../core/widgets/story_controls.dart';
import '../../../core/widgets/viewer_error_state.dart';
import '../../auth/presentation/auth_providers.dart';
import '../../events/presentation/event_styles.dart';
import '../../events/presentation/events_providers.dart';
import '../../events/presentation/widgets/event_widgets.dart';
import '../domain/photo.dart';
import '../domain/photo_failure.dart';
import 'album_providers.dart';
import 'album_strings.dart';
import 'photo_image.dart';

/// Which photos the viewer shows, in order, and where it starts.
class PhotoViewerArgs {
  const PhotoViewerArgs({required this.photoIds, this.initialIndex = 0});

  final List<String> photoIds;
  final int initialIndex;
}

/// Full-screen story-style viewer: progress bars, auto-advance every
/// 5 seconds, tap right/left for next/previous, long-press pauses, swipe
/// down closes. No likes, comments, share or save (out of scope).
class PhotoViewerScreen extends ConsumerStatefulWidget {
  const PhotoViewerScreen({super.key, required this.eventId, this.args});

  final String eventId;

  /// Null: every photo of the event, newest first.
  final PhotoViewerArgs? args;

  static const slideDuration = Duration(seconds: 5);

  @override
  ConsumerState<PhotoViewerScreen> createState() => _PhotoViewerScreenState();
}

class _PhotoViewerScreenState extends ConsumerState<PhotoViewerScreen>
    with SingleTickerProviderStateMixin {
  late final _progress = AnimationController(
    vsync: this,
    duration: PhotoViewerScreen.slideDuration,
  )..addStatusListener(_onStatus);
  late int _index = widget.args?.initialIndex ?? 0;
  int _count = 0;

  @override
  void initState() {
    super.initState();
    _progress.forward();
  }

  @override
  void dispose() {
    _progress.dispose();
    super.dispose();
  }

  void _onStatus(AnimationStatus status) {
    if (status == AnimationStatus.completed) _next();
  }

  void _close() {
    _progress.stop();
    if (mounted && context.canPop()) context.pop();
  }

  void _next() {
    if (_index + 1 >= _count) return _close();
    setState(() => _index++);
    _progress.forward(from: 0);
  }

  void _previous() {
    setState(() => _index = _index > 0 ? _index - 1 : 0);
    _progress.forward(from: 0);
  }

  void _pause() => _progress.stop();

  void _resume() {
    if (mounted) _progress.forward();
  }

  Future<void> _delete(Photo photo) async {
    _pause();
    final ok = await showConfirmDialog(
      context,
      title: AlbumStrings.deleteTitle,
      body: AlbumStrings.deleteBody,
      action: AlbumStrings.delete,
      cancel: AlbumStrings.cancel,
    );
    if (!ok || !mounted) return _resume();
    final userId = ref.read(currentUserProvider)?.id ?? '';
    final messenger = ScaffoldMessenger.of(context);
    try {
      await ref
          .read(photoRepositoryProvider)
          .deletePhoto(photo.id, userId: userId);
      messenger.showSnackBar(
        const SnackBar(content: Text(AlbumStrings.deleted)),
      );
      if (mounted) _progress.forward(from: 0);
    } catch (error) {
      final failure = error is PhotoFailure
          ? error
          : UnknownPhotoFailure(error);
      if (mounted) showMessage(context, AlbumStrings.failure(failure));
      _resume();
    }
  }

  @override
  Widget build(BuildContext context) {
    final allValue = ref.watch(eventPhotosProvider(widget.eventId));
    if (allValue.hasError && !allValue.hasValue) {
      // No slide is shown: don't let the timer close the viewer.
      if (_progress.isAnimating) _progress.stop();
      return _ViewerError(
        onClose: _close,
        onRetry: () {
          ref.invalidate(eventPhotosProvider(widget.eventId));
          _progress.forward(from: 0);
        },
      );
    }
    final all = allValue.value;
    final event = ref.watch(eventProvider(widget.eventId)).value;
    final userId = ref.watch(currentUserProvider.select((user) => user?.id));
    final now = ref.watch(clockProvider)();

    final ids = widget.args?.photoIds;
    final photos = all == null
        ? const <Photo>[]
        : ids == null
        ? all
        : [for (final id in ids) ?all.where((p) => p.id == id).firstOrNull];
    _count = photos.length;

    if (all != null && photos.isEmpty) {
      // Everything was deleted (or nothing to show).
      WidgetsBinding.instance.addPostFrameCallback((_) => _close());
    }
    if (photos.isEmpty) {
      return const Scaffold(backgroundColor: AppColors.viewerBackground);
    }
    if (_index >= photos.length) _index = photos.length - 1;
    final photo = photos[_index];
    final uploader = ref.watch(profileProvider(photo.uploaderId)).value;

    return Scaffold(
      backgroundColor: AppColors.viewerBackground,
      body: StoryGestureLayer(
        onPrevious: _previous,
        onNext: _next,
        onPause: _pause,
        onResume: _resume,
        onClose: _close,
        child: Stack(
          fit: StackFit.expand,
          children: [
            PhotoImage(key: ValueKey('viewer-${photo.id}'), photo: photo),
            // Darken top and bottom so the white text stays readable.
            const DecoratedBox(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  colors: [
                    Color(0x99000000),
                    Color(0x00000000),
                    Color(0x00000000),
                    Color(0xAA000000),
                  ],
                  stops: [0, 0.25, 0.65, 1],
                ),
              ),
            ),
            SafeArea(
              child: Column(
                children: [
                  Padding(
                    padding: const EdgeInsets.fromLTRB(12, 8, 12, 0),
                    child: StoryProgressBars(
                      count: photos.length,
                      index: _index,
                      progress: _progress,
                    ),
                  ),
                  Padding(
                    padding: const EdgeInsets.fromLTRB(8, 12, 4, 0),
                    child: Row(
                      children: [
                        _CircleIcon(
                          icon: Icons.arrow_back_rounded,
                          tooltip: AlbumStrings.back,
                          onTap: _close,
                        ),
                        const SizedBox(width: 10),
                        MemberAvatar(photo.uploaderId, size: 44, border: true),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                uploader?.fullName ?? '',
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: AppTextStyles.title.copyWith(
                                  color: Colors.white,
                                  fontSize: 16,
                                ),
                              ),
                              Text(
                                [
                                  relativeTime(photo.createdAt, now),
                                  ?event?.location,
                                ].join('  ·  '),
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: AppTextStyles.label.copyWith(
                                  color: Colors.white.withValues(alpha: 0.85),
                                ),
                              ),
                            ],
                          ),
                        ),
                        if (photo.uploaderId == userId)
                          PopupMenuButton<String>(
                            tooltip: AlbumStrings.menu,
                            icon: const Icon(
                              Icons.more_horiz_rounded,
                              color: Colors.white,
                            ),
                            onOpened: _pause,
                            onCanceled: _resume,
                            onSelected: (_) => _delete(photo),
                            itemBuilder: (_) => const [
                              PopupMenuItem(
                                value: 'delete',
                                child: Text(AlbumStrings.delete),
                              ),
                            ],
                          ),
                      ],
                    ),
                  ),
                  const Spacer(),
                  if (event != null)
                    Container(
                      width: double.infinity,
                      margin: const EdgeInsets.all(12),
                      padding: const EdgeInsets.fromLTRB(20, 16, 20, 18),
                      decoration: BoxDecoration(
                        color: Colors.black.withValues(alpha: 0.35),
                        borderRadius: AppRadii.cardRadius,
                        border: Border.all(
                          color: Colors.white.withValues(alpha: 0.12),
                        ),
                      ),
                      child: Row(
                        children: [
                          Expanded(
                            child: Text(
                              event.title,
                              style: AppTextStyles.headline.copyWith(
                                color: Colors.white,
                              ),
                            ),
                          ),
                          const SizedBox(width: 10),
                          Icon(
                            event.category.icon,
                            color: event.category.color,
                          ),
                        ],
                      ),
                    ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// The photos couldn't be loaded: a message with "Tekrar dene" and a
/// close button, in the viewer's dark style.
class _ViewerError extends StatelessWidget {
  const _ViewerError({required this.onClose, required this.onRetry});

  final VoidCallback onClose;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) => Scaffold(
    key: const ValueKey('viewer-error'),
    backgroundColor: AppColors.viewerBackground,
    body: SafeArea(
      child: Stack(
        children: [
          Positioned(
            top: AppSpacing.md,
            left: AppSpacing.sm,
            child: _CircleIcon(
              icon: Icons.close_rounded,
              tooltip: AlbumStrings.close,
              onTap: onClose,
            ),
          ),
          ViewerErrorState(message: AlbumStrings.loadError, onRetry: onRetry),
        ],
      ),
    ),
  );
}

class _CircleIcon extends StatelessWidget {
  const _CircleIcon({
    required this.icon,
    required this.tooltip,
    required this.onTap,
  });

  final IconData icon;
  final String tooltip;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Material(
    color: Colors.black.withValues(alpha: 0.25),
    shape: CircleBorder(
      side: BorderSide(color: Colors.white.withValues(alpha: 0.4)),
    ),
    child: IconButton(
      tooltip: tooltip,
      icon: Icon(icon, color: Colors.white),
      onPressed: onTap,
    ),
  );
}
