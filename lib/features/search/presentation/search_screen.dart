import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../app/theme/app_spacing.dart';
import '../../../core/widgets/skeleton.dart';
import '../../../core/widgets/app_sheet.dart';
import '../../../core/widgets/section_header.dart';
import '../../../app/routes.dart';
import '../../../app/theme/app_colors.dart';
import '../../../app/theme/app_radii.dart';
import '../../../app/theme/app_text_styles.dart';
import '../../../core/clock.dart';
import '../../../core/widgets/empty_state.dart';
import '../../../core/widgets/gradient_button.dart';
import '../../auth/presentation/auth_providers.dart';
import '../../events/data/event_repository.dart';
import '../../events/domain/event.dart';
import '../../events/domain/invite_code.dart';
import '../../events/presentation/event_styles.dart';
import '../../events/presentation/events_providers.dart';
import '../../events/presentation/events_strings.dart';
import '../../events/presentation/widgets/event_widgets.dart';
import '../domain/event_search.dart';
import 'search_providers.dart';
import 'search_strings.dart';

class SearchScreen extends ConsumerStatefulWidget {
  const SearchScreen({super.key});

  @override
  ConsumerState<SearchScreen> createState() => _SearchScreenState();
}

class _SearchScreenState extends ConsumerState<SearchScreen> {
  final _controller = TextEditingController();
  Timer? _debounce;

  /// The query after the debounce.
  String _query = '';
  SearchFilters _filters = const SearchFilters();

  /// Event found by invite code for [_query]; null if none.
  EventInvitePreview? _codePreview;
  int _lookup = 0;

  @override
  void dispose() {
    _debounce?.cancel();
    _controller.dispose();
    super.dispose();
  }

  void _onChanged(String text) {
    _debounce?.cancel();
    _debounce = Timer(ref.read(searchDebounceProvider), () => _apply(text));
  }

  void _apply(String text) {
    if (!mounted) return;
    setState(() {
      _query = text.trim();
      _codePreview = null;
    });
    _lookUpCode(text);
  }

  /// Shows a card when the query is an existing invite code; unknown or
  /// malformed codes show nothing.
  Future<void> _lookUpCode(String text) async {
    final lookup = ++_lookup;
    String code;
    try {
      code = InviteCode.normalize(text);
    } on Object {
      return;
    }
    try {
      final preview = await ref
          .read(eventRepositoryProvider)
          .findByInviteCode(code);
      if (mounted && lookup == _lookup) setState(() => _codePreview = preview);
    } on Object {
      // Not found: nothing special.
    }
  }

  void _saveRecent([String? query]) {
    final userId = ref.read(currentUserProvider)?.id;
    final text = query ?? _query;
    if (userId != null && text.isNotEmpty) {
      ref.read(recentSearchesStoreProvider.notifier).add(userId, text);
    }
  }

  void _useRecent(String query) {
    _controller.text = query;
    _debounce?.cancel();
    _apply(query);
  }

  Future<void> _openFilters() async {
    final result = await showAppSheet<SearchFilters>(
      context: context,
      builder: (_) => _FilterSheet(initial: _filters),
    );
    if (result != null && mounted) setState(() => _filters = result);
  }

  @override
  Widget build(BuildContext context) {
    final userId =
        ref.watch(currentUserProvider.select((user) => user?.id)) ?? '';
    final now = ref.watch(clockProvider)();
    final showResults = _query.isNotEmpty || !_filters.isEmpty;

    return Scaffold(
      appBar: AppBar(title: const Text(SearchStrings.title)),
      body: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 4, 20, 12),
            child: Row(
              children: [
                Expanded(
                  child: TextField(
                    controller: _controller,
                    autofocus: true,
                    textInputAction: TextInputAction.search,
                    decoration: InputDecoration(
                      hintText: SearchStrings.hint,
                      prefixIcon: const Icon(Icons.search_rounded),
                      suffixIcon: _controller.text.isEmpty
                          ? null
                          : IconButton(
                              tooltip: SearchStrings.clearQuery,
                              icon: const Icon(Icons.close_rounded),
                              onPressed: () {
                                _controller.clear();
                                _debounce?.cancel();
                                _apply('');
                              },
                            ),
                    ),
                    onChanged: (text) {
                      setState(() {}); // clear button
                      _onChanged(text);
                    },
                    onSubmitted: (text) {
                      _debounce?.cancel();
                      _apply(text);
                      _saveRecent(text.trim());
                    },
                  ),
                ),
                const SizedBox(width: 10),
                Material(
                  color: _filters.isEmpty ? AppColors.card : AppColors.accent,
                  shape: const CircleBorder(),
                  child: IconButton(
                    tooltip: SearchStrings.filters,
                    icon: Icon(
                      Icons.tune_rounded,
                      color: _filters.isEmpty
                          ? AppColors.textPrimary
                          : Colors.white,
                    ),
                    onPressed: _openFilters,
                  ),
                ),
              ],
            ),
          ),
          Expanded(
            child: SingleChildScrollView(
              // Scrolling the results hides the keyboard.
              keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
              padding: EdgeInsets.fromLTRB(
                20,
                0,
                20,
                AppSpacing.scrollBottom(context),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: showResults ? _results(now) : _start(userId),
              ),
            ),
          ),
        ],
      ),
    );
  }

  List<Widget> _start(String userId) {
    final recents = ref.watch(recentSearchesProvider);
    return [
      if (recents.isNotEmpty) ...[
        SectionHeader(
          icon: Icons.history_rounded,
          title: SearchStrings.recents,
          action: SearchStrings.clearAll,
          onAction: () =>
              ref.read(recentSearchesStoreProvider.notifier).clear(userId),
        ),
        for (final q in recents)
          ListTile(
            key: ValueKey('recent-$q'),
            contentPadding: EdgeInsets.zero,
            leading: const CircleAvatar(
              backgroundColor: AppColors.accentSoft,
              child: Icon(Icons.search_rounded, color: AppColors.accent),
            ),
            title: Text(q, style: AppTextStyles.body),
            trailing: IconButton(
              tooltip: SearchStrings.removeRecent,
              icon: const Icon(Icons.close_rounded),
              onPressed: () => ref
                  .read(recentSearchesStoreProvider.notifier)
                  .remove(userId, q),
            ),
            onTap: () => _useRecent(q),
          ),
        const SizedBox(height: 16),
      ],
      const SectionHeader(
        icon: Icons.category_outlined,
        title: SearchStrings.categories,
      ),
      Wrap(
        spacing: 8,
        runSpacing: 8,
        children: [
          for (final c in EventCategory.values)
            ActionChip(
              avatar: Icon(c.icon, size: 18, color: c.color),
              label: Text(EventsStrings.category(c)),
              onPressed: () => setState(
                () => _filters = SearchFilters(
                  categories: {c},
                  status: _filters.status,
                  role: _filters.role,
                ),
              ),
            ),
        ],
      ),
    ];
  }

  List<Widget> _results(DateTime now) {
    final events = ref.watch(myEventsProvider);
    if (events.hasError && !events.hasValue) {
      return [
        EmptyState(
          icon: Icons.cloud_off_rounded,
          message: EventsStrings.loadError,
          actions: [
            OutlinedButton(
              onPressed: () => ref.invalidate(myEventsProvider),
              child: const Text(SearchStrings.retry),
            ),
          ],
        ),
      ];
    }
    if (!events.hasValue) {
      return const [
        SkeletonList(count: 3, shrinkWrap: true, padding: EdgeInsets.zero),
      ];
    }
    final myEvents = events.value!;
    final results = searchEvents(myEvents, _query, _filters, now);
    final preview = _codePreview;
    return [
      if (preview != null) ...[
        _CodeCard(
          preview: preview,
          isMine:
              preview.eventId != null &&
              myEvents.any((e) => e.event.id == preview.eventId),
          onOpen: () => context.push(AppRoutes.event(preview.eventId!)),
          onJoin: () => context.push(
            AppRoutes.joinWithCode(InviteCode.normalize(_query)),
          ),
        ),
        const SizedBox(height: 16),
      ],
      if (results.isEmpty && preview == null)
        EmptyState(
          icon: Icons.search_off_rounded,
          title: SearchStrings.noResults,
          message: SearchStrings.noResultsHint,
          actions: [
            OutlinedButton.icon(
              onPressed: () => context.push(AppRoutes.joinEvent),
              icon: const Icon(Icons.vpn_key_outlined),
              label: const Text(EventsStrings.joinTitle),
            ),
          ],
        ),
      for (final r in results) ...[
        EventCard(
          key: ValueKey('result-${r.item.event.id}'),
          event: r.item.event,
          titleHighlight: r.titleMatch,
          trailing: RsvpChip(rsvp: r.item.membership.rsvp),
          onTap: () {
            _saveRecent();
            context.push(AppRoutes.event(r.item.event.id));
          },
        ),
        const SizedBox(height: 12),
      ],
    ];
  }
}

class _CodeCard extends StatelessWidget {
  const _CodeCard({
    required this.preview,
    required this.isMine,
    required this.onOpen,
    required this.onJoin,
  });

  final EventInvitePreview preview;
  final bool isMine;
  final VoidCallback onOpen;
  final VoidCallback onJoin;

  @override
  Widget build(BuildContext context) {
    return Container(
      key: const Key('code-card'),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: AppColors.card,
        borderRadius: AppRadii.cardRadius,
        boxShadow: AppShadows.soft,
        border: Border.all(color: AppColors.accent, width: 1.5),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            isMine ? SearchStrings.codeMine : SearchStrings.codeFound,
            style: AppTextStyles.label.copyWith(color: AppColors.accent),
          ),
          const SizedBox(height: 10),
          Row(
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
                    Text(
                      EventsStrings.category(preview.category),
                      style: AppTextStyles.label.copyWith(
                        color: AppColors.accent,
                      ),
                    ),
                    const SizedBox(height: 4),
                    IconLine(
                      icon: Icons.person_outline_rounded,
                      text: EventsStrings.organizedBy(preview.ownerName),
                    ),
                    IconLine(
                      icon: Icons.groups_outlined,
                      text: EventsStrings.memberCount(preview.memberCount),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),
          GradientButton(
            label: isMine ? SearchStrings.open : SearchStrings.join,
            showArrow: false,
            onPressed: isMine ? onOpen : onJoin,
          ),
        ],
      ),
    );
  }
}

class _FilterSheet extends StatefulWidget {
  const _FilterSheet({required this.initial});

  final SearchFilters initial;

  @override
  State<_FilterSheet> createState() => _FilterSheetState();
}

class _FilterSheetState extends State<_FilterSheet> {
  late Set<EventCategory> _categories = {...widget.initial.categories};
  late StatusFilter _status = widget.initial.status;
  late RoleFilter _role = widget.initial.role;

  @override
  Widget build(BuildContext context) {
    Widget label(String text) => Padding(
      padding: const EdgeInsets.only(top: 16, bottom: 8),
      child: Text(text, style: AppTextStyles.title),
    );
    return SafeArea(
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(20, 0, 20, 20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const Text(SearchStrings.filters, style: AppTextStyles.headline),
            label(SearchStrings.category),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                for (final c in EventCategory.values)
                  FilterChip(
                    avatar: Icon(c.icon, size: 18, color: c.color),
                    label: Text(EventsStrings.category(c)),
                    selected: _categories.contains(c),
                    showCheckmark: false,
                    onSelected: (on) => setState(
                      () => on ? _categories.add(c) : _categories.remove(c),
                    ),
                  ),
              ],
            ),
            label(SearchStrings.status),
            Wrap(
              spacing: 8,
              children: [
                for (final s in StatusFilter.values)
                  ChoiceChip(
                    key: ValueKey('status-${s.name}'),
                    label: Text(SearchStrings.statusLabel(s)),
                    selected: _status == s,
                    showCheckmark: false,
                    onSelected: (_) => setState(() => _status = s),
                  ),
              ],
            ),
            label(SearchStrings.role),
            Wrap(
              spacing: 8,
              children: [
                for (final r in RoleFilter.values)
                  ChoiceChip(
                    key: ValueKey('role-${r.name}'),
                    label: Text(SearchStrings.roleLabel(r)),
                    selected: _role == r,
                    showCheckmark: false,
                    onSelected: (_) => setState(() => _role = r),
                  ),
              ],
            ),
            const SizedBox(height: 24),
            Row(
              children: [
                Expanded(
                  child: OutlinedButton(
                    onPressed: () => setState(() {
                      _categories = {};
                      _status = StatusFilter.all;
                      _role = RoleFilter.all;
                    }),
                    child: const Text(SearchStrings.clear),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: GradientButton(
                    label: SearchStrings.apply,
                    showArrow: false,
                    onPressed: () => Navigator.pop(
                      context,
                      SearchFilters(
                        categories: _categories,
                        status: _status,
                        role: _role,
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
