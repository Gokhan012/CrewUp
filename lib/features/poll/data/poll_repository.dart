import '../domain/time_option.dart';

abstract interface class PollRepository {
  Stream<List<TimeOption>> watchOptions(String eventId);

  Stream<List<TimeVote>> watchVotes(String eventId);

  Future<TimeOption> addOption(
    String eventId,
    DateTime startsAt, {
    required String userId,
  });

  Future<void> deleteOption(String optionId, {required String userId});

  Future<void> toggleVote(String optionId, {required String userId});

  Future<void> chooseOption(
    String eventId,
    String optionId, {
    required String userId,
  });

  Future<void> clearChoice(String eventId, {required String userId});
}
