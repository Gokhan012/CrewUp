import 'dart:math';

import 'package:material_ui/material_ui.dart';

import '../../../app/theme/app_colors.dart';
import '../../../app/theme/app_radii.dart';
import '../../../app/theme/app_text_styles.dart';
import '../../../core/formatters.dart';
import '../../../core/money.dart';
import '../../../core/widgets/user_avatar.dart';
import '../../album/presentation/photo_image.dart';
import '../../events/presentation/event_styles.dart';
import '../domain/memory_stories_stats.dart';
import 'memory_stories_strings.dart';

/// Logical size of a card; exported at 3x = 1080×1920.
const memoryStoryCardSize = Size(360, 640);

/// One 9:16 memory story card at [memoryStoryCardSize]. With [animate] the content
/// fades and slides in and the main number counts up; without it the card
/// is drawn in its final state (tests, export).
class MemoryStoryCardView extends StatelessWidget {
  const MemoryStoryCardView({
    super.key,
    required this.card,
    required this.index,
    required this.animate,
  });

  final MemoryStoryCard card;
  final int index;
  final bool animate;

  @override
  Widget build(BuildContext context) {
    final gradient =
        AppGradients.memoryStories[index % AppGradients.memoryStories.length];
    final (kicker, content) = switch (card) {
      final CoverCard c => (MemoryStoriesStrings.coverKicker, _cover(c)),
      final WinningTimeCard c => (MemoryStoriesStrings.timeKicker, _time(c)),
      final TotalSpendCard c => (MemoryStoriesStrings.spendKicker, _spend(c)),
      final GenerousCard c => (
        MemoryStoriesStrings.generousKicker,
        _generous(c),
      ),
      final PhotoCard c => (MemoryStoriesStrings.photoKicker, _photo(c)),
      final BroughtCard c => (MemoryStoriesStrings.broughtKicker, _brought(c)),
      final ClosingCard c => (MemoryStoriesStrings.closingKicker, _closing(c)),
    };

    // A fixed 9:16 poster (exported as an image): laid out the same on
    // every device, so the system text scale doesn't apply inside it. The
    // whole card is scaled to the screen instead.
    return MediaQuery.withNoTextScaling(
      child: SizedBox.fromSize(
        size: memoryStoryCardSize,
        child: DecoratedBox(
          decoration: BoxDecoration(gradient: gradient),
          child: Stack(
            fit: StackFit.expand,
            children: [
              CustomPaint(painter: _DecorationPainter(index)),
              Padding(
                padding: const EdgeInsets.fromLTRB(28, 32, 28, 24),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    _Pill(kicker),
                    const SizedBox(height: 20),
                    Expanded(
                      // Scales down instead of overflowing on long texts.
                      child: FittedBox(
                        fit: BoxFit.scaleDown,
                        alignment: Alignment.topLeft,
                        child: SizedBox(
                          width: memoryStoryCardSize.width - 56,
                          child: _Entrance(
                            key: ValueKey(index),
                            animate: animate,
                            child: content,
                          ),
                        ),
                      ),
                    ),
                    const _Footer(),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _cover(CoverCard c) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    mainAxisSize: MainAxisSize.min,
    children: [
      Container(
        width: 88,
        height: 88,
        decoration: BoxDecoration(
          color: Colors.white.withValues(alpha: 0.2),
          shape: BoxShape.circle,
        ),
        child: Icon(c.category.icon, color: Colors.white, size: 46),
      ),
      const SizedBox(height: 24),
      Text(c.title, style: _Styles.title),
      const SizedBox(height: 14),
      _Line(
        Icons.calendar_today_outlined,
        c.date == null ? MemoryStoriesStrings.noDate : formatEventTime(c.date!),
      ),
      if (c.location != null) _Line(Icons.place_outlined, c.location!),
      const SizedBox(height: 40),
      _CountUp(
        value: c.participantCount,
        animate: animate,
        format: (v) => '$v',
        style: _Styles.huge,
      ),
      Text(MemoryStoriesStrings.people, style: _Styles.label),
      const SizedBox(height: 20),
      Text(
        MemoryStoriesStrings.coverDetail(c.participantCount),
        style: _Styles.body,
      ),
    ],
  );

  Widget _time(WinningTimeCard c) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    mainAxisSize: MainAxisSize.min,
    children: [
      const Icon(Icons.how_to_vote_outlined, color: Colors.white, size: 56),
      const SizedBox(height: 20),
      Text(MemoryStoriesStrings.timeHeadline, style: _Styles.headline),
      const SizedBox(height: 28),
      _Big(formatEventTime(c.time), size: 40),
      const SizedBox(height: 24),
      Text(
        MemoryStoriesStrings.timeDetail(c.optionCount, c.voteCount),
        style: _Styles.body,
      ),
      const SizedBox(height: 8),
      Text(
        MemoryStoriesStrings.timeFootnote(c.memberCount, c.voteCount),
        style: _Styles.small,
      ),
    ],
  );

  Widget _spend(TotalSpendCard c) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    mainAxisSize: MainAxisSize.min,
    children: [
      const Icon(
        Icons.account_balance_wallet_outlined,
        color: Colors.white,
        size: 56,
      ),
      const SizedBox(height: 20),
      Text(MemoryStoriesStrings.spendHeadline, style: _Styles.headline),
      const SizedBox(height: 28),
      _CountUp(
        value: c.total.kurus,
        animate: animate,
        format: (v) => Money(v).format(alwaysCents: true),
        style: _Styles.huge.copyWith(fontSize: 52),
      ),
      const SizedBox(height: 20),
      Text(
        MemoryStoriesStrings.spendDetail(
          c.expenseCount,
          c.averagePerParticipant.format(alwaysCents: true),
        ),
        style: _Styles.body,
      ),
      const SizedBox(height: 16),
      _Glass(
        child: Text(
          MemoryStoriesStrings.spendFootnote(
            c.biggestTitle,
            c.biggestAmount.format(alwaysCents: true),
            c.biggestPayer.name,
          ),
          style: _Styles.small,
        ),
      ),
    ],
  );

  Widget _generous(GenerousCard c) {
    final names = MemoryStoriesStrings.joinNames([
      for (final p in c.people) p.name,
    ]);
    final amount = c.amount.format(alwaysCents: true);
    final tie = c.people.length > 1;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(
          tie
              ? MemoryStoriesStrings.generousTieHeadline
              : MemoryStoriesStrings.generousHeadline,
          style: _Styles.headline,
        ),
        const SizedBox(height: 28),
        _Avatars(c.people, size: 84),
        const SizedBox(height: 20),
        _Big(names, size: 44),
        const SizedBox(height: 20),
        Text(
          tie
              ? MemoryStoriesStrings.generousTieDetail(names, amount)
              : MemoryStoriesStrings.generousDetail(amount),
          style: _Styles.body,
        ),
      ],
    );
  }

  Widget _photo(PhotoCard c) {
    final tie = c.people.length > 1;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(
          tie
              ? MemoryStoriesStrings.photoTieHeadline
              : MemoryStoriesStrings.photoHeadline,
          style: _Styles.headline,
        ),
        const SizedBox(height: 20),
        _Collage(c),
        const SizedBox(height: 20),
        _Big(
          MemoryStoriesStrings.joinNames([for (final p in c.people) p.name]),
          size: 40,
        ),
        const SizedBox(height: 12),
        Text(
          tie
              ? MemoryStoriesStrings.photoTieDetail(c.count, c.totalPhotos)
              : MemoryStoriesStrings.photoDetail(c.count, c.totalPhotos),
          style: _Styles.body,
        ),
      ],
    );
  }

  Widget _brought(BroughtCard c) {
    const max = 6;
    final shown = c.entries.take(max).toList();
    final topNames = MemoryStoriesStrings.joinNames([
      for (final e in c.entries)
        if (e.isTop) e.person.name,
    ]);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        const Icon(Icons.checklist_rounded, color: Colors.white, size: 56),
        const SizedBox(height: 16),
        Text(MemoryStoriesStrings.broughtHeadline, style: _Styles.headline),
        const SizedBox(height: 20),
        for (final e in shown)
          Container(
            margin: const EdgeInsets.only(bottom: 8),
            padding: const EdgeInsets.fromLTRB(8, 8, 14, 8),
            decoration: BoxDecoration(
              color: e.isTop
                  ? Colors.white
                  : Colors.white.withValues(alpha: 0.16),
              borderRadius: AppRadii.pillRadius,
            ),
            child: Row(
              children: [
                UserAvatar(
                  userId: e.person.userId,
                  name: e.person.name,
                  size: 36,
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    e.person.name,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: _Styles.body.copyWith(
                      fontWeight: FontWeight.w700,
                      color: e.isTop ? AppColors.textPrimary : Colors.white,
                    ),
                  ),
                ),
                Text(
                  MemoryStoriesStrings.taskCount(e.count),
                  style: _Styles.small.copyWith(
                    fontWeight: FontWeight.w700,
                    color: e.isTop ? AppColors.textPrimary : Colors.white,
                  ),
                ),
              ],
            ),
          ),
        if (c.entries.length > max)
          Text('+${c.entries.length - max}', style: _Styles.small),
        const SizedBox(height: 12),
        Text(
          MemoryStoriesStrings.broughtDetail(c.totalDone, topNames),
          style: _Styles.body,
        ),
      ],
    );
  }

  Widget _closing(ClosingCard c) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    mainAxisSize: MainAxisSize.min,
    children: [
      const Icon(Icons.favorite_border_rounded, color: Colors.white, size: 56),
      const SizedBox(height: 16),
      Text(MemoryStoriesStrings.closingHeadline, style: _Styles.title),
      const SizedBox(height: 28),
      if (c.participants.isNotEmpty) ...[
        _Avatars(c.participants.take(8).toList(), size: 52),
        const SizedBox(height: 24),
      ],
      _Glass(
        child: Text(
          c.settled
              ? MemoryStoriesStrings.settled
              : MemoryStoriesStrings.pending(c.pendingTransfers),
          style: _Styles.body.copyWith(fontWeight: FontWeight.w700),
        ),
      ),
      const SizedBox(height: 24),
      Text(MemoryStoriesStrings.thanks(c.title), style: _Styles.body),
    ],
  );
}

abstract final class _Styles {
  static final huge = AppTextStyles.display.copyWith(
    color: Colors.white,
    fontSize: 72,
    height: 1,
  );
  static final title = AppTextStyles.display.copyWith(
    color: Colors.white,
    fontSize: 34,
  );
  static final headline = AppTextStyles.headline.copyWith(
    color: Colors.white,
    fontSize: 26,
  );
  static final body = AppTextStyles.body.copyWith(
    color: Colors.white,
    fontSize: 17,
  );
  static final small = AppTextStyles.bodySecondary.copyWith(
    color: Colors.white.withValues(alpha: 0.9),
  );
  static final label = AppTextStyles.title.copyWith(
    color: Colors.white.withValues(alpha: 0.9),
  );
}

class _Pill extends StatelessWidget {
  const _Pill(this.text);

  final String text;

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
    decoration: BoxDecoration(
      color: Colors.white.withValues(alpha: 0.2),
      borderRadius: AppRadii.pillRadius,
    ),
    child: Text(
      text,
      style: AppTextStyles.label.copyWith(color: Colors.white, fontSize: 13),
    ),
  );
}

class _Footer extends StatelessWidget {
  const _Footer();

  @override
  Widget build(BuildContext context) => Row(
    children: [
      Icon(
        Icons.groups_rounded,
        color: Colors.white.withValues(alpha: 0.85),
        size: 18,
      ),
      const SizedBox(width: 6),
      Text(
        MemoryStoriesStrings.appName,
        style: AppTextStyles.label.copyWith(
          color: Colors.white.withValues(alpha: 0.85),
        ),
      ),
    ],
  );
}

class _Line extends StatelessWidget {
  const _Line(this.icon, this.text);

  final IconData icon;
  final String text;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(bottom: 6),
    child: Row(
      children: [
        Icon(icon, color: Colors.white, size: 18),
        const SizedBox(width: 8),
        Expanded(child: Text(text, style: _Styles.body)),
      ],
    ),
  );
}

class _Big extends StatelessWidget {
  const _Big(this.text, {required this.size});

  final String text;
  final double size;

  @override
  Widget build(BuildContext context) =>
      Text(text, style: _Styles.huge.copyWith(fontSize: size, height: 1.1));
}

class _Glass extends StatelessWidget {
  const _Glass({required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) => Container(
    width: double.infinity,
    padding: const EdgeInsets.all(14),
    decoration: BoxDecoration(
      color: Colors.white.withValues(alpha: 0.16),
      borderRadius: AppRadii.tileRadius,
    ),
    child: child,
  );
}

class _Avatars extends StatelessWidget {
  const _Avatars(this.people, {required this.size});

  final List<MemoryStoryPerson> people;
  final double size;

  @override
  Widget build(BuildContext context) => Wrap(
    spacing: 10,
    runSpacing: 10,
    children: [
      for (final p in people)
        Container(
          decoration: const BoxDecoration(
            color: Colors.white,
            shape: BoxShape.circle,
          ),
          padding: const EdgeInsets.all(3),
          child: UserAvatar(userId: p.userId, name: p.name, size: size),
        ),
    ],
  );
}

/// Up to three tilted photos.
class _Collage extends StatelessWidget {
  const _Collage(this.card);

  final PhotoCard card;

  @override
  Widget build(BuildContext context) {
    const angles = [-0.08, 0.06, -0.03];
    const lefts = [0.0, 96.0, 186.0];
    return SizedBox(
      height: 190,
      width: double.infinity,
      child: Stack(
        children: [
          for (final (i, photo) in card.collage.indexed)
            Positioned(
              left: lefts[i],
              top: i.isOdd ? 0 : 16,
              child: Transform.rotate(
                angle: angles[i],
                child: Container(
                  width: 112,
                  height: 160,
                  padding: const EdgeInsets.all(4),
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: AppRadii.tileRadius,
                    boxShadow: AppShadows.soft,
                  ),
                  child: ClipRRect(
                    borderRadius: AppRadii.smallRadius,
                    child: PhotoImage(photo: photo, thumbnail: true),
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

/// Fade and slide in, once per card.
class _Entrance extends StatelessWidget {
  const _Entrance({super.key, required this.animate, required this.child});

  final bool animate;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    if (!animate) return child;
    return TweenAnimationBuilder<double>(
      tween: Tween(begin: 0, end: 1),
      duration: const Duration(milliseconds: 650),
      curve: Curves.easeOutCubic,
      builder: (context, t, child) => Opacity(
        opacity: t,
        child: Transform.translate(
          offset: Offset(0, 28 * (1 - t)),
          child: child,
        ),
      ),
      child: child,
    );
  }
}

/// The main number counting up from 0 (integers: people, kuruş).
class _CountUp extends StatelessWidget {
  const _CountUp({
    required this.value,
    required this.animate,
    required this.format,
    required this.style,
  });

  final int value;
  final bool animate;
  final String Function(int value) format;
  final TextStyle style;

  @override
  Widget build(BuildContext context) {
    Widget text(int v) => FittedBox(
      fit: BoxFit.scaleDown,
      alignment: Alignment.centerLeft,
      child: Text(format(v), style: style),
    );
    if (!animate) return text(value);
    return TweenAnimationBuilder<int>(
      tween: IntTween(begin: 0, end: value),
      duration: const Duration(milliseconds: 1100),
      curve: Curves.easeOutCubic,
      builder: (context, v, _) => text(v),
    );
  }
}

/// White decorations, different per card: confetti, circles or waves.
class _DecorationPainter extends CustomPainter {
  _DecorationPainter(this.index);

  final int index;

  @override
  void paint(Canvas canvas, Size size) {
    final random = Random(index * 7919 + 13);
    final w = size.width;
    final h = size.height;
    switch (index % 3) {
      case 0: // confetti
        const shades = [0.35, 0.25, 0.18];
        for (var i = 0; i < 46; i++) {
          final paint = Paint()
            ..color = Colors.white.withValues(
              alpha: shades[random.nextInt(shades.length)],
            );
          final center = Offset(
            random.nextDouble() * w,
            random.nextDouble() * h,
          );
          canvas.save();
          canvas.translate(center.dx, center.dy);
          canvas.rotate(random.nextDouble() * pi);
          canvas.drawRRect(
            RRect.fromRectAndRadius(
              Rect.fromCenter(center: Offset.zero, width: 10, height: 4),
              const Radius.circular(2),
            ),
            paint,
          );
          canvas.restore();
        }
      case 1: // circles
        final stroke = Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2
          ..color = Colors.white.withValues(alpha: 0.18);
        final fill = Paint()..color = Colors.white.withValues(alpha: 0.08);
        canvas.drawCircle(Offset(w * 0.9, h * 0.12), w * 0.35, fill);
        canvas.drawCircle(Offset(w * 0.05, h * 0.85), w * 0.45, fill);
        for (var i = 1; i <= 4; i++) {
          canvas.drawCircle(Offset(w * 0.85, h * 0.78), 30.0 * i, stroke);
        }
      default: // waves
        for (var layer = 0; layer < 3; layer++) {
          final base = h * (0.72 + layer * 0.09);
          final amplitude = 14.0 + layer * 6;
          final path = Path()..moveTo(0, base);
          for (var x = 0.0; x <= w; x += 8) {
            path.lineTo(x, base + sin(x / w * 2 * pi + layer) * amplitude);
          }
          path
            ..lineTo(w, h)
            ..lineTo(0, h)
            ..close();
          canvas.drawPath(
            path,
            Paint()
              ..color = Colors.white.withValues(alpha: 0.07 + layer * 0.03),
          );
        }
    }
  }

  @override
  bool shouldRepaint(_DecorationPainter oldDelegate) =>
      oldDelegate.index != index;
}
