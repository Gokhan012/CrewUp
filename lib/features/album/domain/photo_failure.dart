import '../../../core/domain_failure.dart';

/// Errors a `PhotoRepository` can throw. The Supabase implementation maps
/// its errors to the same set.
sealed class PhotoFailure implements DomainFailure {
  const PhotoFailure();
}

/// The event or photo doesn't exist (or isn't visible).
final class PhotoNotFound extends PhotoFailure {
  const PhotoNotFound();
}

final class PhotoMembersOnly extends PhotoFailure {
  const PhotoMembersOnly();
}

/// A member who answered "no" can't upload (the event owner can).
final class PhotoDeclinedMember extends PhotoFailure {
  const PhotoDeclinedMember();
}

/// Only the uploader deletes a photo.
final class PhotoUploaderOnly extends PhotoFailure {
  const PhotoUploaderOnly();
}

/// More than `PhotoRules.maxPerUpload` photos in one upload.
final class TooManyPhotosInUpload extends PhotoFailure {
  const TooManyPhotosInUpload();
}

/// The album would exceed `PhotoRules.maxPerEvent` photos.
final class AlbumFull extends PhotoFailure {
  const AlbumFull();
}

final class PhotoNetworkFailure extends PhotoFailure {
  const PhotoNetworkFailure();
}

final class UnknownPhotoFailure extends PhotoFailure {
  const UnknownPhotoFailure([this.cause]);

  /// Original error, for debugging only; never shown to the user.
  final Object? cause;
}
