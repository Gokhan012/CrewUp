import '../../../core/money.dart';
import '../../../core/turkish_text.dart';
import '../../album/domain/memories.dart';
import '../../album/domain/photo.dart';
import '../../events/domain/event.dart';
import '../../events/domain/event_member.dart';
import '../../expenses/domain/expense.dart';
import '../../expenses/domain/settle_up.dart';
import '../../poll/domain/time_option.dart';
import '../../tasks/domain/task.dart';

/// A member shown on a card: id (for the avatar color) and first name.
class MemoryStoryPerson {
  const MemoryStoryPerson(this.userId, this.name);

  final String userId;
  final String name;

  @override
  bool operator ==(Object other) =>
      other is MemoryStoryPerson &&
      other.userId == userId &&
      other.name == name;

  @override
  int get hashCode => Object.hash(userId, name);

  @override
  String toString() => 'MemoryStoryPerson($userId, $name)';
}

sealed class MemoryStoryCard {
  const MemoryStoryCard();
}

/// 1. Kapak.
final class CoverCard extends MemoryStoryCard {
  const CoverCard({
    required this.title,
    required this.category,
    required this.date,
    required this.location,
    required this.participantCount,
  });

  final String title;
  final EventCategory category;
  final DateTime? date;
  final String? location;
  final int participantCount;
}

/// 2. Kazanan zaman.
final class WinningTimeCard extends MemoryStoryCard {
  const WinningTimeCard({
    required this.time,
    required this.optionCount,
    required this.voteCount,
    required this.memberCount,
  });

  final DateTime time;
  final int optionCount;
  final int voteCount;
  final int memberCount;
}

/// 3. Toplam harcama.
final class TotalSpendCard extends MemoryStoryCard {
  const TotalSpendCard({
    required this.total,
    required this.expenseCount,
    required this.averagePerParticipant,
    required this.biggestTitle,
    required this.biggestAmount,
    required this.biggestPayer,
  });

  final Money total;
  final int expenseCount;
  final Money averagePerParticipant;
  final String biggestTitle;
  final Money biggestAmount;
  final MemoryStoryPerson biggestPayer;
}

/// 4. En cömert: everyone tied for the most paid.
final class GenerousCard extends MemoryStoryCard {
  const GenerousCard({required this.people, required this.amount});

  final List<MemoryStoryPerson> people;
  final Money amount;
}

/// 5. Fotoğraf ustası: everyone tied for the most uploads.
final class PhotoCard extends MemoryStoryCard {
  const PhotoCard({
    required this.people,
    required this.count,
    required this.totalPhotos,
    required this.collage,
  });

  final List<MemoryStoryPerson> people;

  /// Uploads of each top person.
  final int count;
  final int totalPhotos;

  /// Up to 3 of their newest photos.
  final List<Photo> collage;
}

class BroughtEntry {
  const BroughtEntry(this.person, this.count, {required this.isTop});

  final MemoryStoryPerson person;
  final int count;
  final bool isTop;
}

/// 6. Kim ne getirdi.
final class BroughtCard extends MemoryStoryCard {
  const BroughtCard({required this.entries, required this.totalDone});

  /// Count descending, then name.
  final List<BroughtEntry> entries;
  final int totalDone;
}

/// 7. Kapanış.
final class ClosingCard extends MemoryStoryCard {
  const ClosingCard({
    required this.title,
    required this.participants,
    required this.pendingTransfers,
  });

  final String title;
  final List<MemoryStoryPerson> participants;

  /// Suggested payments still open (0 when every balance is zero).
  final int pendingTransfers;

  bool get settled => pendingTransfers == 0;
}

class MemoryStoriesStats {
  const MemoryStoriesStats({required this.event, required this.cards});

  final Event event;

  /// In display order; cards without data are left out.
  final List<MemoryStoryCard> cards;
}

/// Builds the memory story cards of [event] from plain lists. [firstNames] maps
/// user ids to first names (missing names show as empty).
MemoryStoriesStats buildMemoryStoriesStats({
  required Event event,
  required List<EventMember> members,
  required Map<String, String> firstNames,
  required List<TimeOption> options,
  required List<TimeVote> votes,
  required List<Task> tasks,
  required List<ExpenseWithShares> expenses,
  required List<Settlement> settlements,
  required List<Photo> photos,
}) {
  MemoryStoryPerson person(String id) =>
      MemoryStoryPerson(id, firstNames[id] ?? '');
  int byName(MemoryStoryPerson a, MemoryStoryPerson b) {
    final c = compareTurkish(a.name, b.name);
    return c != 0 ? c : a.userId.compareTo(b.userId);
  }

  final participants = [
    for (final m in members)
      if (m.rsvp == Rsvp.yes) person(m.userId),
  ]..sort(byName);

  final cards = <MemoryStoryCard>[
    CoverCard(
      title: event.title,
      category: event.category,
      date: event.chosenTime,
      location: event.location,
      participantCount: participants.length,
    ),
  ];

  // 2. Kazanan zaman.
  final chosenId = event.chosenOptionId;
  final chosen = options.where((o) => o.id == chosenId).firstOrNull;
  if (chosen != null) {
    cards.add(
      WinningTimeCard(
        time: chosen.startsAt,
        optionCount: options.length,
        voteCount: {
          for (final v in votes)
            if (v.optionId == chosen.id) v.userId,
        }.length,
        memberCount: members.length,
      ),
    );
  }

  // 3 and 4: expenses.
  if (expenses.isNotEmpty) {
    final total = expenses.fold(Money.zero, (a, e) => a + e.expense.amount);
    final biggest =
        ([...expenses]..sort((a, b) {
              final byAmount = b.expense.amount.compareTo(a.expense.amount);
              if (byAmount != 0) return byAmount;
              final byTime = a.expense.createdAt.compareTo(b.expense.createdAt);
              return byTime != 0
                  ? byTime
                  : a.expense.id.compareTo(b.expense.id);
            }))
            .first
            .expense;
    final divisor = participants.isEmpty ? 1 : participants.length;
    cards.add(
      TotalSpendCard(
        total: total,
        expenseCount: expenses.length,
        averagePerParticipant: Money(total.kurus ~/ divisor),
        biggestTitle: biggest.title,
        biggestAmount: biggest.amount,
        biggestPayer: person(biggest.payerId),
      ),
    );

    final paid = <String, Money>{};
    for (final e in expenses) {
      final id = e.expense.payerId;
      paid[id] = (paid[id] ?? Money.zero) + e.expense.amount;
    }
    final most = paid.values.reduce((a, b) => a > b ? a : b);
    cards.add(
      GenerousCard(
        people: [
          for (final e in paid.entries)
            if (e.value == most) person(e.key),
        ]..sort(byName),
        amount: most,
      ),
    );
  }

  // 5. Fotoğraf ustası.
  if (photos.isNotEmpty) {
    final counts = <String, int>{};
    for (final p in photos) {
      counts[p.uploaderId] = (counts[p.uploaderId] ?? 0) + 1;
    }
    final top = counts.values.reduce((a, b) => a > b ? a : b);
    final topIds = {
      for (final e in counts.entries)
        if (e.value == top) e.key,
    };
    cards.add(
      PhotoCard(
        people: [for (final id in topIds) person(id)]..sort(byName),
        count: top,
        totalPhotos: photos.length,
        collage: newestFirst(photos.where((p) => topIds.contains(p.uploaderId)))
            .take(3)
            .toList(),
      ),
    );
  }

  // 6. Kim ne getirdi.
  final done = tasks.where((t) => t.done).toList();
  final doneBy = <String, int>{};
  for (final t in done) {
    final id = t.assigneeId;
    if (id != null) doneBy[id] = (doneBy[id] ?? 0) + 1;
  }
  if (doneBy.isNotEmpty) {
    final top = doneBy.values.reduce((a, b) => a > b ? a : b);
    final entries =
        [
          for (final e in doneBy.entries)
            BroughtEntry(person(e.key), e.value, isTop: e.value == top),
        ]..sort((a, b) {
          final byCount = b.count.compareTo(a.count);
          return byCount != 0 ? byCount : byName(a.person, b.person);
        });
    cards.add(BroughtCard(entries: entries, totalDone: done.length));
  }

  // 7. Kapanış.
  final balances = computeBalances(
    memberIds: [for (final m in members) m.userId],
    expenses: expenses,
    settlements: settlements,
  );
  cards.add(
    ClosingCard(
      title: event.title,
      participants: participants,
      pendingTransfers: simplifyDebts(balances).length,
    ),
  );

  return MemoryStoriesStats(event: event, cards: cards);
}
