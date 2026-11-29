import '../domain/photo.dart';

/// Event photo albums. Every method throws a `PhotoFailure` on error.
/// `userId` parameters are the acting, signed-in user (auth.uid() in the
/// backend).
abstract interface class PhotoRepository {
  /// Photos of the event, newest first; updates live.
  Stream<List<Photo>> watchPhotos(String eventId);

  /// Photos of every event the user is a member of, newest first; updates
  /// live (also when the user joins or leaves an event).
  Stream<List<Photo>> watchRecentPhotosForUser(String userId);

  /// Members whose rsvp is not "no" (the event owner always); at most
  /// `PhotoRules.maxPerUpload` per call and `PhotoRules.maxPerEvent` per
  /// event. The Supabase implementation uploads the files to Storage.
  Future<List<Photo>> addPhotos(
    String eventId,
    List<PickedPhoto> files, {
    required String userId,
  });

  /// Only the uploader.
  Future<void> deletePhoto(String photoId, {required String userId});
}
