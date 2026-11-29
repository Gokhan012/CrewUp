import 'package:etkinlik_organizatoru/core/money.dart';
import 'package:etkinlik_organizatoru/features/album/data/fake_photo_repository.dart';
import 'package:etkinlik_organizatoru/features/album/domain/photo.dart';
import 'package:etkinlik_organizatoru/features/auth/data/fake_auth_seed.dart';
import 'package:etkinlik_organizatoru/features/auth/data/fake_user_store.dart';
import 'package:etkinlik_organizatoru/features/events/data/fake_event_repository.dart';
import 'package:etkinlik_organizatoru/features/events/domain/event.dart';
import 'package:etkinlik_organizatoru/features/events/domain/event_member.dart';
import 'package:etkinlik_organizatoru/features/expenses/data/fake_expense_repository.dart';
import 'package:etkinlik_organizatoru/features/expenses/domain/expense.dart';
import 'package:etkinlik_organizatoru/features/poll/data/fake_poll_repository.dart';
import 'package:etkinlik_organizatoru/features/tasks/data/fake_task_repository.dart';
import 'package:etkinlik_organizatoru/features/memory_stories/domain/memory_stories_stats.dart';
import 'package:flutter_test/flutter_test.dart';

const ece = MemoryStoryPerson('user-1', 'Ece');
const mert = MemoryStoryPerson('user-2', 'Mert');
const selin = MemoryStoryPerson('user-3', 'Selin');
const berk = MemoryStoryPerson('user-4', 'Berk');

final now = DateTime(2026, 11, 23, 10);
final names = {
  for (final a in fakeSeedAccounts) a.user.id: a.user.fullName.split(' ').first,
};

/// Stats of a seeded event, read from the fakes.
Future<MemoryStoriesStats> seeded(String eventId) async {
  final events = FakeEventRepository(
    users: FakeUserStore(),
    delay: Duration.zero,
    clock: () => now,
  );
  final poll = FakePollRepository(events: events, delay: Duration.zero);
  final tasks = FakeTaskRepository(events: events, delay: Duration.zero);
  final expenses = FakeExpenseRepository(events: events, delay: Duration.zero);
  final photos = FakePhotoRepository(events: events, delay: Duration.zero);
  return buildMemoryStoriesStats(
    event: events.findEvent(eventId)!,
    members: events.membersOf(eventId),
    firstNames: names,
    options: await poll.watchOptions(eventId).first,
    votes: await poll.watchVotes(eventId).first,
    tasks: await tasks.watchTasks(eventId).first,
    expenses: await expenses.watchExpenses(eventId).first,
    settlements: await expenses.watchSettlements(eventId).first,
    photos: await photos.watchPhotos(eventId).first,
  );
}

T card<T extends MemoryStoryCard>(MemoryStoriesStats stats) =>
    stats.cards.whereType<T>().single;

List<String> namesOf(List<MemoryStoryPerson> people) => [
  for (final p in people) p.name,
];

void main() {
  group('Ev Partisi', () {
    late MemoryStoriesStats stats;
    setUpAll(() async => stats = await seeded('event-5'));

    test('all seven cards in order', () {
      expect(stats.cards.map((c) => c.runtimeType), [
        CoverCard,
        WinningTimeCard,
        TotalSpendCard,
        GenerousCard,
        PhotoCard,
        BroughtCard,
        ClosingCard,
      ]);
    });

    test('cover and winning time', () {
      final cover = card<CoverCard>(stats);
      expect(cover.title, 'Ev Partisi');
      expect(cover.category, EventCategory.houseParty);
      expect(cover.location, 'Beşiktaş');
      expect(cover.date, DateTime(2026, 11, 3, 21));
      expect(cover.participantCount, 3);

      final time = card<WinningTimeCard>(stats);
      expect(time.time, DateTime(2026, 11, 3, 21));
      expect(time.optionCount, 1);
      expect(time.voteCount, 3);
      expect(time.memberCount, 3);
    });

    test(
      'money: ₺1.200 in 2 expenses, ₺400 per person, Mert most generous',
      () {
        final spend = card<TotalSpendCard>(stats);
        expect(spend.total, const Money.lira(1200));
        expect(spend.expenseCount, 2);
        expect(spend.averagePerParticipant, const Money.lira(400));
        expect(spend.biggestTitle, 'Pizza');
        expect(spend.biggestAmount, const Money.lira(900));
        expect(spend.biggestPayer, mert);

        final generous = card<GenerousCard>(stats);
        expect(generous.people, [mert]);
        expect(generous.amount, const Money.lira(900));
      },
    );

    test('photos: Mert uploaded 5 of 12', () {
      final photos = card<PhotoCard>(stats);
      expect(photos.people, [mert]);
      expect(photos.count, 5);
      expect(photos.totalPhotos, 12);
      expect(photos.collage, hasLength(3));
      expect(photos.collage.every((p) => p.uploaderId == mert.userId), isTrue);
    });

    test('brought: one each, sorted by name, all on top; settled', () {
      final brought = card<BroughtCard>(stats);
      expect(brought.totalDone, 3);
      expect(brought.entries.map((e) => (e.person.name, e.count, e.isTop)), [
        ('Berk', 1, true),
        ('Ece', 1, true),
        ('Mert', 1, true),
      ]);
      final closing = card<ClosingCard>(stats);
      expect(closing.settled, isTrue);
      expect(namesOf(closing.participants), ['Berk', 'Ece', 'Mert']);
    });
  });

  group('Belgrad Ormanı Pikniği', () {
    late MemoryStoriesStats stats;
    setUpAll(() async => stats = await seeded('event-1'));

    test('winning time: 3 options, 3 votes from 4 members', () {
      final time = card<WinningTimeCard>(stats);
      expect(time.time, DateTime(2026, 11, 27, 11));
      expect(time.optionCount, 3);
      expect(time.voteCount, 3);
      expect(time.memberCount, 4);
      // Selin only said "Bekliyor": 3 participants.
      expect(card<CoverCard>(stats).participantCount, 3);
    });

    test('money: ₺1.590 in 4 expenses, ₺530 per participant, Ece ₺900', () {
      final spend = card<TotalSpendCard>(stats);
      expect(spend.total, const Money.lira(1590));
      expect(spend.expenseCount, 4);
      expect(spend.averagePerParticipant, const Money.lira(530));
      expect(spend.biggestTitle, 'Market alışverişi');
      expect(spend.biggestPayer, ece);
      expect(card<GenerousCard>(stats).people, [ece]);
      expect(card<GenerousCard>(stats).amount, const Money.lira(900));
    });

    test('photos: Ece and Mert tie with 3 each', () {
      final photos = card<PhotoCard>(stats);
      expect(photos.people, [ece, mert]);
      expect(photos.count, 3);
      expect(photos.totalPhotos, 8);
      expect(photos.collage, hasLength(3));
    });

    test('brought and closing: 3 payments still open', () {
      final brought = card<BroughtCard>(stats);
      expect(brought.totalDone, 2);
      expect(brought.entries.map((e) => e.person), [berk, ece]);
      final closing = card<ClosingCard>(stats);
      expect(closing.settled, isFalse);
      expect(closing.pendingTransfers, 3);
      expect(namesOf(closing.participants), ['Berk', 'Ece', 'Mert']);
    });
  });

  group('skipping and edge cases', () {
    final created = DateTime(2026, 11, 1);
    final event = Event(
      id: 'e',
      ownerId: 'a',
      title: 'Boş',
      category: EventCategory.other,
      inviteCode: 'ABCDEF',
      createdAt: created,
    );
    EventMember member(String id, Rsvp rsvp) => EventMember(
      eventId: 'e',
      userId: id,
      role: id == 'a' ? MemberRole.owner : MemberRole.member,
      rsvp: rsvp,
      joinedAt: created,
    );
    MemoryStoriesStats build({
      List<EventMember>? members,
      List<ExpenseWithShares> expenses = const [],
      List<Photo> photos = const [],
    }) => buildMemoryStoriesStats(
      event: event,
      members: members ?? [member('a', Rsvp.yes), member('b', Rsvp.yes)],
      firstNames: const {'a': 'Ayşe', 'b': 'Can', 'c': 'Deniz'},
      options: const [],
      votes: const [],
      tasks: const [],
      expenses: expenses,
      settlements: const [],
      photos: photos,
    );
    ExpenseWithShares paid(String payer, int lira, {int minute = 0}) {
      final id = 'x$payer$lira$minute';
      return ExpenseWithShares(
        Expense(
          id: id,
          eventId: 'e',
          title: 'Harcama $lira',
          amount: Money.lira(lira),
          payerId: payer,
          splitType: SplitType.custom,
          createdBy: payer,
          createdAt: created.add(Duration(minutes: minute)),
        ),
        [ExpenseShare(expenseId: id, userId: payer, amount: Money.lira(lira))],
      );
    }

    Photo photo(String uploader, int n) => Photo(
      id: 'p$uploader$n',
      eventId: 'e',
      uploaderId: uploader,
      source: Photo.generatedSource(n),
      width: 1,
      height: 1,
      createdAt: created.add(Duration(minutes: n)),
    );

    test('no poll, expenses, photos or done tasks: Kapak and Kapanış only', () {
      final stats = build();
      expect(stats.cards.map((c) => c.runtimeType), [CoverCard, ClosingCard]);
      expect(card<CoverCard>(stats).date, isNull);
      expect(card<ClosingCard>(stats).settled, isTrue);
    });

    test('generous tie lists every tied name, by name', () {
      final stats = build(
        members: [
          member('a', Rsvp.yes),
          member('b', Rsvp.yes),
          member('c', Rsvp.yes),
        ],
        expenses: [
          paid('b', 100),
          paid('a', 60, minute: 1),
          paid('a', 40, minute: 2),
          paid('c', 99),
        ],
      );
      final generous = card<GenerousCard>(stats);
      expect(namesOf(generous.people), ['Ayşe', 'Can']);
      expect(generous.amount, const Money.lira(100));
      // Biggest single expense: ₺100 by Can.
      expect(card<TotalSpendCard>(stats).biggestPayer.name, 'Can');
    });

    test('photo tie: names by Turkish order, collage of the newest', () {
      final stats = build(
        photos: [
          photo('b', 1),
          photo('a', 2),
          photo('b', 3),
          photo('a', 4),
          photo('c', 5),
        ],
      );
      final card5 = card<PhotoCard>(stats);
      expect(namesOf(card5.people), ['Ayşe', 'Can']);
      expect(card5.count, 2);
      expect(card5.totalPhotos, 5);
      expect(card5.collage.map((p) => p.id), ['pa4', 'pb3', 'pa2']);
    });

    test('average with zero "yes" members divides by 1', () {
      final stats = build(
        members: [member('a', Rsvp.maybe), member('b', Rsvp.pending)],
        expenses: [paid('a', 300)],
      );
      expect(card<CoverCard>(stats).participantCount, 0);
      expect(
        card<TotalSpendCard>(stats).averagePerParticipant,
        const Money.lira(300),
      );
    });
  });
}
