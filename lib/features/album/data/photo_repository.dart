import '../domain/photo.dart';

abstract interface class PhotoRepository {
  Stream<List<Photo>> watchPhotos(String eventId);

  Stream<List<Photo>> watchRecentPhotosForUser(String userId);

  Future<List<Photo>> addPhotos(
    String eventId,
    List<PickedPhoto> files, {
    required String userId,
  });

  Future<void> deletePhoto(String photoId, {required String userId});
}
