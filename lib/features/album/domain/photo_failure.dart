import '../../../core/domain_failure.dart';

sealed class PhotoFailure implements DomainFailure {
  const PhotoFailure();
}

final class PhotoNotFound extends PhotoFailure {
  const PhotoNotFound();
}

final class PhotoMembersOnly extends PhotoFailure {
  const PhotoMembersOnly();
}

final class PhotoDeclinedMember extends PhotoFailure {
  const PhotoDeclinedMember();
}

final class PhotoUploaderOnly extends PhotoFailure {
  const PhotoUploaderOnly();
}

final class TooManyPhotosInUpload extends PhotoFailure {
  const TooManyPhotosInUpload();
}

final class AlbumFull extends PhotoFailure {
  const AlbumFull();
}

final class PhotoNetworkFailure extends PhotoFailure {
  const PhotoNetworkFailure();
}

final class UnknownPhotoFailure extends PhotoFailure {
  const UnknownPhotoFailure([this.cause]);

  final Object? cause;
}
