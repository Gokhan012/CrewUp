import '../../../core/widgets/snack.dart';

import 'dart:io';

import 'package:flutter/rendering.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/widgets/viewer_error_state.dart';

import '../../../app/theme/app_colors.dart';
import '../../../app/theme/app_text_styles.dart';
import '../../../core/clock.dart';
import '../../../core/motion.dart';
import '../../../core/widgets/story_controls.dart';
import '../domain/memory_stories_stats.dart';
import 'memory_stories_card_view.dart';
import 'memory_stories_export.dart';
import 'memory_stories_providers.dart';
import 'memory_stories_strings.dart';

/// Story-style memory stories viewer: [slideDuration] per card, then the next one
/// with the same transition as a tap; the viewer closes after the last
/// card. Tap left third = previous (restarted), elsewhere = next; press and
/// hold pauses, release resumes; swipe down closes. The timer also pauses
/// while the app is in the background and while sharing. Cards are shared
/// as 1080×1920 PNGs, rendered without the transition or progress bars.
class MemoryStoriesScreen extends ConsumerStatefulWidget {
  const MemoryStoriesScreen({super.key, required this.eventId});

  final String eventId;

  static const slideDuration = storySlideDuration;

  @override
  ConsumerState<MemoryStoriesScreen> createState() =>
      _MemoryStoriesScreenState();
}

class _MemoryStoriesScreenState extends ConsumerState<MemoryStoriesScreen>
    with SingleTickerProviderStateMixin, WidgetsBindingObserver {
  late final _progress = AnimationController(
    vsync: this,
    duration: MemoryStoriesScreen.slideDuration,
  )..addStatusListener(_onStatus);
  final _boundaryKey = GlobalKey();
  int _index = 0;
  int _count = 0;

  /// The timer starts once the cards are there (not while loading).
  bool _started = false;

  /// Reasons to hold the timer; it runs only when all are false.
  bool _holding = false;
  bool _backgrounded = false;

  /// While rendering for export (share sheet included): cards are drawn
  /// in their final state, without the transition.
  bool _exporting = false;

  bool _closing = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _progress.dispose();
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    _backgrounded = state != AppLifecycleState.resumed;
    _backgrounded ? _progress.stop() : _resume();
  }

  void _onStatus(AnimationStatus status) {
    if (status == AnimationStatus.completed) _next();
  }

  /// Starts the timer the first time the cards are shown.
  void _startOnce() {
    if (_started) return;
    _started = true;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _resume();
    });
  }

  void _close() {
    _progress.stop();
    if (_closing || !mounted) return;
    _closing = true;
    if (context.canPop()) context.pop();
  }

  void _next() {
    if (_exporting || _count == 0) return;
    if (_index + 1 >= _count) return _close();
    setState(() => _index++);
    _restart();
  }

  void _previous() {
    if (_exporting || _count == 0) return;
    setState(() => _index = _index > 0 ? _index - 1 : 0);
    _restart();
  }

  /// The current card from the beginning (if nothing holds the timer).
  void _restart() {
    _progress.value = 0;
    _resume();
  }

  void _pause() {
    _holding = true;
    _progress.stop();
  }

  void _release() {
    _holding = false;
    _resume();
  }

  void _resume() {
    if (!mounted || !_started || _closing) return;
    if (_exporting || _holding || _backgrounded) return;
    if (_progress.value < 1) _progress.forward();
  }

  /// Waits until the card on screen is painted.
  Future<void> _settleFrame() async {
    await WidgetsBinding.instance.endOfFrame;
  }

  /// Loads file photos of [card] so they appear in the export.
  Future<void> _precache(MemoryStoryCard card) async {
    if (card is! PhotoCard) return;
    for (final photo in card.collage) {
      if (photo.isGenerated) continue;
      await precacheImage(FileImage(File(photo.source)), context);
    }
  }

  Future<MemoryStoryImage> _capture(MemoryStoriesStats stats, int index) async {
    await _precache(stats.cards[index]);
    final boundary =
        _boundaryKey.currentContext!.findRenderObject()!
            as RenderRepaintBoundary;
    return exportCard(
      boundary,
      fileName: memoryStoryFileName(stats.event.title, index),
    );
  }

  Future<void> _share(MemoryStoriesStats stats, {required bool all}) async {
    if (_exporting) return;
    final animations = ref.read(memoryStoryAnimationsProvider);
    final sharer = ref.read(memoryStorySharerProvider);
    final start = _index;
    _progress.stop();
    setState(() => _exporting = true);
    try {
      final files = <MemoryStoryImage>[];
      final indexes = all
          ? [for (var i = 0; i < stats.cards.length; i++) i]
          : [start];
      for (final i in indexes) {
        if (i != _index || animations) {
          // Show that card in its final state before capturing it.
          setState(() => _index = i);
          await _settleFrame();
        }
        if (!mounted) return;
        files.add(await _capture(stats, i));
      }
      if (_index != start) {
        setState(() => _index = start);
      }
      await sharer(files);
    } catch (_) {
      if (mounted) showMessage(context, MemoryStoriesStrings.shareFailed);
    } finally {
      if (mounted) {
        setState(() => _exporting = false);
        _resume();
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final stats = ref.watch(memoryStoriesStatsProvider(widget.eventId));
    final animations = ref.watch(memoryStoryAnimationsProvider);
    final now = ref.watch(clockProvider)();

    Widget body;
    if (ref.watch(memoryStoriesFailedProvider(widget.eventId))) {
      body = _withClose(
        ViewerErrorState(
          key: const ValueKey('stories-error'),
          message: MemoryStoriesStrings.loadError,
          onRetry: () => retryMemoryStories(ref, widget.eventId),
        ),
      );
    } else if (stats == null) {
      body = _withClose(
        const Center(child: CircularProgressIndicator(color: Colors.white)),
      );
    } else if (!stats.event.isFinished(now)) {
      body = _withClose(
        Center(
          child: Padding(
            padding: const EdgeInsets.all(32),
            child: Text(
              MemoryStoriesStrings.notReady,
              textAlign: TextAlign.center,
              style: AppTextStyles.body.copyWith(color: Colors.white),
            ),
          ),
        ),
      );
    } else {
      _count = stats.cards.length;
      if (_index >= _count) _index = _count - 1;
      _startOnce();
      body = _viewer(stats, animate: animations && !_exporting);
    }

    return Scaffold(
      backgroundColor: AppColors.viewerBackground,
      body: Stack(
        children: [
          SafeArea(child: body),
          if (_exporting)
            Positioned.fill(
              child: ColoredBox(
                color: Colors.black.withValues(alpha: 0.6),
                child: Center(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const CircularProgressIndicator(color: Colors.white),
                      const SizedBox(height: 16),
                      Text(
                        MemoryStoriesStrings.rendering,
                        style: AppTextStyles.body.copyWith(color: Colors.white),
                      ),
                    ],
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }

  /// [child] under a close button, for the states without cards (the
  /// viewer has its own), so the page can always be left without the
  /// system back gesture.
  Widget _withClose(Widget child) => Column(
    children: [
      Align(
        alignment: Alignment.centerLeft,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(4, 4, 4, 0),
          child: IconButton(
            tooltip: MemoryStoriesStrings.close,
            icon: const Icon(Icons.close_rounded, color: Colors.white),
            onPressed: _close,
          ),
        ),
      ),
      Expanded(child: child),
    ],
  );

  /// Next / previous / auto-advance all use this transition: a short
  /// fade with a slight slide. Not while exporting, so the captured image
  /// holds only the current card in its final state.
  Widget _cardTransition(Widget card) {
    if (_exporting) return card;
    return AnimatedSwitcher(
      duration: Motion.duration(context, Motion.medium),
      switchInCurve: Motion.enter,
      switchOutCurve: Motion.exit,
      transitionBuilder: (child, animation) => FadeTransition(
        opacity: animation,
        child: SlideTransition(
          position: Tween(
            begin: const Offset(0.08, 0),
            end: Offset.zero,
          ).animate(animation),
          child: child,
        ),
      ),
      child: card,
    );
  }

  Widget _viewer(MemoryStoriesStats stats, {required bool animate}) {
    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(12, 8, 12, 0),
          child: StoryProgressBars(
            count: _count,
            index: _index,
            progress: _progress,
          ),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(4, 4, 12, 0),
          child: Row(
            children: [
              IconButton(
                tooltip: MemoryStoriesStrings.close,
                icon: const Icon(Icons.close_rounded, color: Colors.white),
                onPressed: _close,
              ),
              Expanded(
                child: Text(
                  '${MemoryStoriesStrings.title} · ${stats.event.title}',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: AppTextStyles.title.copyWith(color: Colors.white),
                ),
              ),
            ],
          ),
        ),
        Expanded(
          child: StoryGestureLayer(
            onPrevious: _previous,
            onNext: _next,
            onPause: _pause,
            onResume: _release,
            onClose: _close,
            child: Center(
              child: Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: 16,
                  vertical: 8,
                ),
                child: AspectRatio(
                  aspectRatio: 9 / 16,
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(24),
                    // The card is laid out at 360×640 and scaled to fit the
                    // screen; the boundary keeps the unscaled size, so the
                    // export is always exactly 1080×1920.
                    child: FittedBox(
                      child: RepaintBoundary(
                        key: _boundaryKey,
                        child: _cardTransition(
                          MemoryStoryCardView(
                            key: ValueKey('story-card-$_index'),
                            card: stats.cards[_index],
                            index: _index,
                            animate: animate,
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 4, 16, 16),
          child: Row(
            children: [
              Expanded(
                child: FilledButton.icon(
                  onPressed: _exporting
                      ? null
                      : () => _share(stats, all: false),
                  style: FilledButton.styleFrom(
                    backgroundColor: Colors.white,
                    foregroundColor: AppColors.textPrimary,
                    shape: const StadiumBorder(),
                    padding: const EdgeInsets.symmetric(vertical: 14),
                  ),
                  icon: const Icon(Icons.share_rounded),
                  label: const _ButtonLabel(MemoryStoriesStrings.share),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: OutlinedButton.icon(
                  onPressed: _exporting ? null : () => _share(stats, all: true),
                  style: OutlinedButton.styleFrom(
                    foregroundColor: Colors.white,
                    side: const BorderSide(color: Colors.white54),
                    padding: const EdgeInsets.symmetric(vertical: 14),
                  ),
                  icon: const Icon(Icons.collections_outlined),
                  label: const _ButtonLabel(MemoryStoriesStrings.shareAll),
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

/// One-line button label that shrinks instead of wrapping (large text),
/// so both share buttons keep the same height.
class _ButtonLabel extends StatelessWidget {
  const _ButtonLabel(this.text);

  final String text;

  @override
  Widget build(BuildContext context) =>
      FittedBox(fit: BoxFit.scaleDown, child: Text(text, maxLines: 1));
}
