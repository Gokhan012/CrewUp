import '../../../core/widgets/snack.dart';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/widgets/skeleton.dart';
import '../../../app/routes.dart';
import '../../../app/theme/app_colors.dart';
import '../../../app/theme/app_radii.dart';
import '../../../app/theme/app_text_styles.dart';
import '../../../app/theme/app_spacing.dart';
import '../../../core/clock.dart';
import '../../../core/motion.dart';
import '../../../core/widgets/empty_state.dart';
import '../../../core/widgets/fade_switcher.dart';
import '../../../core/widgets/user_avatar.dart';
import '../../auth/presentation/auth_providers.dart';
import '../../friends/presentation/friends_providers.dart';
import '../domain/message.dart';
import 'messages_providers.dart';
import 'messages_strings.dart';

/// One conversation: bubbles, day separators, the composer. Messages to
/// me are marked read while this screen is the visible route.
class ChatScreen extends ConsumerStatefulWidget {
  const ChatScreen({super.key, required this.conversationId});

  final String conversationId;

  @override
  ConsumerState<ChatScreen> createState() => _ChatScreenState();
}

class _ChatScreenState extends ConsumerState<ChatScreen> {
  final _text = TextEditingController();

  /// The (reversed) message list: offset 0 is the newest message.
  final _scroll = ScrollController();
  bool _sending = false;

  String get _me => ref.read(currentUserProvider)?.id ?? '';

  @override
  void dispose() {
    _text.dispose();
    _scroll.dispose();
    super.dispose();
  }

  /// After my own send: back to the newest message, also when I had
  /// scrolled up. Incoming messages never move the list.
  void _scrollToNewest() {
    if (!_scroll.hasClients || _scroll.offset == 0) return;
    final duration = Motion.duration(context, Motion.medium);
    if (duration == Duration.zero) {
      _scroll.jumpTo(0);
    } else {
      _scroll.animateTo(0, duration: duration, curve: Motion.enter);
    }
  }

  void _markReadIfVisible(List<Message> messages) {
    final me = _me;
    if (!messages.any((m) => m.isUnreadFor(me))) return;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || !(ModalRoute.of(context)?.isCurrent ?? false)) return;
      ref
          .read(messageRepositoryProvider)
          .markRead(widget.conversationId, userId: me)
          .ignore();
    });
  }

  Future<void> _send() async {
    final text = _text.text;
    // _sending is set before the first await: a second tap does nothing.
    if (_sending || MessageRules.validate(text) != null) return;
    final repository = ref.read(messageRepositoryProvider);
    final me = _me;
    setState(() => _sending = true);
    // Cleared now, so anything typed while sending is kept.
    _text.clear();
    try {
      await repository.send(widget.conversationId, text, userId: me);
      if (mounted) _scrollToNewest();
    } catch (error) {
      if (!mounted) return;
      // Give the text back, unless something new was typed meanwhile.
      if (_text.text.isEmpty) _text.text = text;
      final failure = error is MessageFailure
          ? error
          : UnknownMessageFailure(error);
      showMessage(context, MessagesStrings.failure(failure));
    } finally {
      if (mounted) setState(() => _sending = false);
    }
  }

  /// The other person: the conversation id names both users.
  String _otherId() {
    final me = _me;
    final rest = widget.conversationId.replaceFirst('conv-', '');
    if (rest.startsWith('$me-')) return rest.substring(me.length + 1);
    if (rest.endsWith('-$me')) {
      return rest.substring(0, rest.length - me.length - 1);
    }
    return '';
  }

  @override
  Widget build(BuildContext context) {
    final messages = ref.watch(chatMessagesProvider(widget.conversationId));
    final overview = ref.watch(friendsOverviewProvider).value;
    final otherId = _otherId();
    final friend = overview?.friend(otherId);
    final profile = ref.watch(profileProvider(otherId)).value;
    final name = friend?.profile.fullName ?? profile?.fullName ?? '';
    final avatarUrl = friend?.profile.avatarUrl ?? profile?.avatarUrl;
    // Null while the friends list loads: no composer and no warning yet.
    final canSend = overview == null ? null : friend != null;
    messages.whenData(_markReadIfVisible);

    return Scaffold(
      appBar: AppBar(
        titleSpacing: 0,
        title: InkWell(
          onTap: friend == null
              ? null
              : () => context.push(AppRoutes.friend(otherId)),
          child: Row(
            children: [
              UserAvatar(
                userId: otherId,
                name: name,
                avatarUrl: avatarUrl,
                size: 36,
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Text(name, maxLines: 1, overflow: TextOverflow.ellipsis),
              ),
            ],
          ),
        ),
      ),
      body: Column(
        children: [
          Expanded(
            child: FadeSwitcher(
              child: messages.when(
                skipLoadingOnReload: true,
                loading: () =>
                    const SkeletonList(key: ValueKey('chat-loading'), count: 3),
                error: (_, _) => const Padding(
                  key: ValueKey('chat-error'),
                  padding: EdgeInsets.all(20),
                  child: EmptyState(
                    icon: Icons.cloud_off_rounded,
                    message: MessagesStrings.loadError,
                  ),
                ),
                data: (list) => list.isEmpty
                    ? const Center(
                        key: ValueKey('chat-empty'),
                        child: Padding(
                          padding: EdgeInsets.all(32),
                          child: Text(
                            MessagesStrings.noMessagesYet,
                            textAlign: TextAlign.center,
                            style: AppTextStyles.bodySecondary,
                          ),
                        ),
                      )
                    : _MessageList(
                        key: const ValueKey('chat-list'),
                        messages: list,
                        me: _me,
                        controller: _scroll,
                      ),
              ),
            ),
          ),
          if (canSend == null)
            const SizedBox.shrink()
          else if (canSend)
            _Composer(controller: _text, sending: _sending, onSend: _send)
          else
            const SafeArea(
              top: false,
              child: Padding(
                padding: EdgeInsets.all(16),
                child: Text(
                  MessagesStrings.cannotMessage,
                  key: ValueKey('chat-cannot-send'),
                  textAlign: TextAlign.center,
                  style: AppTextStyles.bodySecondary,
                ),
              ),
            ),
        ],
      ),
    );
  }
}

class _MessageList extends ConsumerWidget {
  const _MessageList({
    super.key,
    required this.messages,
    required this.me,
    required this.controller,
  });

  final List<Message> messages;
  final String me;
  final ScrollController controller;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final now = ref.watch(clockProvider)();
    // Newest at the bottom: a reversed list opens there, and a message
    // arriving while I read older ones does not pull me down.
    final items = chatItems(messages).reversed.toList();
    final delivery = myLastDelivery(oldestFirst(messages), me);
    return ListView.builder(
      controller: controller,
      reverse: true,
      keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
      padding: const EdgeInsets.fromLTRB(12, 12, 12, 12),
      itemCount: items.length,
      itemBuilder: (_, i) => switch (items[i]) {
        DaySeparator(:final day) => _DayLabel(day: day, now: now),
        MessageItem(:final message) => _Bubble(
          key: ValueKey('message-${message.id}'),
          message: message,
          mine: message.senderId == me,
          delivery: delivery?.messageId == message.id ? delivery!.state : null,
        ),
      },
    );
  }
}

class _DayLabel extends StatelessWidget {
  const _DayLabel({required this.day, required this.now});

  final DateTime day;
  final DateTime now;

  @override
  Widget build(BuildContext context) {
    final today = DateTime(now.year, now.month, now.day);
    final days = today.difference(day).inDays;
    final text = days == 0
        ? MessagesStrings.today
        : days == 1
        ? MessagesStrings.yesterday
        : DateFormat('d MMMM y', 'tr_TR').format(day);
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 10),
      child: Center(
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
          decoration: BoxDecoration(
            color: AppColors.border,
            borderRadius: AppRadii.pillRadius,
          ),
          child: Text(text, style: AppTextStyles.label),
        ),
      ),
    );
  }
}

class _Bubble extends StatelessWidget {
  const _Bubble({
    super.key,
    required this.message,
    required this.mine,
    this.delivery,
  });

  final Message message;
  final bool mine;

  /// Set on my last message only: "Gönderildi" / "Görüldü" below it.
  final DeliveryState? delivery;

  @override
  Widget build(BuildContext context) {
    final color = mine ? Colors.white : AppColors.textPrimary;
    final bubble = Align(
      alignment: mine ? Alignment.centerRight : Alignment.centerLeft,
      child: ConstrainedBox(
        constraints: BoxConstraints(
          maxWidth: MediaQuery.sizeOf(context).width * 0.75,
        ),
        child: Container(
          margin: const EdgeInsets.symmetric(vertical: 3),
          padding: const EdgeInsets.fromLTRB(12, 8, 12, 6),
          decoration: BoxDecoration(
            color: mine ? AppColors.accent : AppColors.card,
            boxShadow: AppShadows.soft,
            borderRadius: BorderRadius.only(
              topLeft: const Radius.circular(16),
              topRight: const Radius.circular(16),
              bottomLeft: Radius.circular(mine ? 16 : 4),
              bottomRight: Radius.circular(mine ? 4 : 16),
            ),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              SelectableText(
                message.text,
                style: AppTextStyles.body.copyWith(color: color),
              ),
              const SizedBox(height: 2),
              Text(
                DateFormat.Hm('tr_TR').format(message.sentAt),
                style: AppTextStyles.label.copyWith(
                  fontSize: 11,
                  color: color.withValues(alpha: 0.75),
                ),
              ),
            ],
          ),
        ),
      ),
    );
    final state = delivery;
    if (state == null) return bubble;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.end,
      children: [
        bubble,
        Padding(
          padding: const EdgeInsets.only(right: AppSpacing.xs),
          child: Text(
            state == DeliveryState.seen
                ? MessagesStrings.seen
                : MessagesStrings.sent,
            key: const ValueKey('chat-delivery'),
            style: AppTextStyles.label.copyWith(fontSize: 11),
          ),
        ),
      ],
    );
  }
}

class _Composer extends StatelessWidget {
  const _Composer({
    required this.controller,
    required this.sending,
    required this.onSend,
  });

  final TextEditingController controller;
  final bool sending;
  final VoidCallback onSend;

  @override
  Widget build(BuildContext context) {
    return DecoratedBox(
      decoration: const BoxDecoration(
        color: AppColors.card,
        boxShadow: AppShadows.soft,
      ),
      child: SafeArea(
        top: false,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(12, 8, 8, 8),
          child: ValueListenableBuilder<TextEditingValue>(
            valueListenable: controller,
            builder: (context, value, _) {
              final length = value.text.trim().runes.length;
              final valid = MessageRules.validate(value.text) == null;
              return Row(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.end,
                      children: [
                        TextField(
                          key: const ValueKey('chat-input'),
                          controller: controller,
                          minLines: 1,
                          maxLines: 4,
                          textCapitalization: TextCapitalization.sentences,
                          decoration: const InputDecoration(
                            hintText: MessagesStrings.hint,
                          ),
                        ),
                        if (length >= MessageRules.counterFrom)
                          Padding(
                            padding: const EdgeInsets.only(top: 4, right: 12),
                            child: Text(
                              MessagesStrings.counter(length),
                              key: const ValueKey('chat-counter'),
                              style: AppTextStyles.label.copyWith(
                                color: length > MessageRules.maxLength
                                    ? AppColors.error
                                    : AppColors.textSecondary,
                              ),
                            ),
                          ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 4),
                  IconButton.filled(
                    tooltip: MessagesStrings.send,
                    onPressed: valid && !sending ? onSend : null,
                    icon: const Icon(Icons.send_rounded),
                  ),
                ],
              );
            },
          ),
        ),
      ),
    );
  }
}
