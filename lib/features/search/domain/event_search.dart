import '../../../core/turkish_text.dart';
import '../../events/domain/event.dart';
import '../../events/domain/event_member.dart';

enum StatusFilter { all, planned, finished }

enum RoleFilter { all, owned, joined }

class SearchFilters {
  const SearchFilters({
    this.categories = const {},
    this.status = StatusFilter.all,
    this.role = RoleFilter.all,
  });

  final Set<EventCategory> categories;
  final StatusFilter status;
  final RoleFilter role;

  bool get isEmpty =>
      categories.isEmpty &&
      status == StatusFilter.all &&
      role == RoleFilter.all;

  bool matches(MyEvent item, DateTime now) {
    final event = item.event;
    if (categories.isNotEmpty && !categories.contains(event.category)) {
      return false;
    }
    final finished = event.isFinished(now);
    if (status == StatusFilter.planned && finished) return false;
    if (status == StatusFilter.finished && !finished) return false;
    if (role == RoleFilter.owned && !item.membership.isOwner) return false;
    if (role == RoleFilter.joined && item.membership.isOwner) return false;
    return true;
  }

  @override
  bool operator ==(Object other) =>
      other is SearchFilters &&
      other.status == status &&
      other.role == role &&
      other.categories.length == categories.length &&
      other.categories.containsAll(categories);

  @override
  int get hashCode =>
      Object.hash(status, role, Object.hashAllUnordered(categories));
}

class SearchResult {
  const SearchResult(this.item, this.titleMatch);

  final MyEvent item;
  final (int, int)? titleMatch;
}

List<SearchResult> searchEvents(
  List<MyEvent> events,
  String query,
  SearchFilters filters,
  DateTime now,
) {
  final q = turkishLowerCase(query.trim());
  final ranked = <(int, SearchResult)>[];
  for (final item in events) {
    if (!filters.matches(item, now)) continue;
    final event = item.event;
    if (q.isEmpty) {
      ranked.add((0, SearchResult(item, null)));
      continue;
    }
    final index = turkishLowerCase(event.title).indexOf(q);
    if (index >= 0) {
      ranked.add((
        index == 0 ? 0 : 1,
        SearchResult(item, (index, index + q.length)),
      ));
    } else if ([
      event.location,
      event.description,
    ].any((text) => text != null && turkishLowerCase(text).contains(q))) {
      ranked.add((2, SearchResult(item, null)));
    }
  }
  ranked.sort((a, b) {
    final byRank = a.$1.compareTo(b.$1);
    if (byRank != 0) return byRank;
    final x = a.$2.item.event;
    final y = b.$2.item.event;
    final xt = x.chosenTime;
    final yt = y.chosenTime;
    if (xt != null && yt != null && xt != yt) return xt.compareTo(yt);
    if (xt != null && yt == null) return -1;
    if (xt == null && yt != null) return 1;
    return compareTurkish(x.title, y.title);
  });
  return [for (final r in ranked) r.$2];
}
