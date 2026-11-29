import '../domain/time_option.dart';

/// Time poll of an event. Every method throws a `PollFailure` on error.
/// `userId` parameters are the acting, signed-in user (auth.uid() in the
/// backend).
abstract interface class PollRepository {
  /// Options of the event, oldest first; updates live.
  Stream<List<TimeOption>> watchOptions(String eventId);

  /// Votes on the event's options; updates live.
  Stream<List<TimeVote>> watchVotes(String eventId);

  /// Owner only, open poll only; see `PollRules.validateNewOption`.
  Future<TimeOption> addOption(
    String eventId,
    DateTime startsAt, {
    required String userId,
  });

  /// Owner only, open poll only; deletes the option's votes too.
  Future<void> deleteOption(String optionId, {required String userId});

  /// Members only, open poll only: adds the vote, or removes it if present.
  Future<void> toggleVote(String optionId, {required String userId});

  /// Owner only, open poll only: closes the poll and sets the event's
  /// chosen option and time.
  Future<void> chooseOption(
    String eventId,
    String optionId, {
    required String userId,
  });

  /// Owner only: reopens the poll and clears the event's chosen time.
  Future<void> clearChoice(String eventId, {required String userId});
}
