import 'package:supabase_flutter/supabase_flutter.dart';

import '../../../core/supabase_network.dart';
import '../domain/photo_failure.dart';

PhotoFailure mapPhotoError(Object error) {
  if (error is PhotoFailure) return error;
  if (error is PostgrestException) {
    switch (error.message.trim()) {
      case 'EVENT_NOT_FOUND' || 'PHOTO_NOT_FOUND':
        return const PhotoNotFound();
      case 'NOT_MEMBER':
        return const PhotoMembersOnly();
      case 'DECLINED_CANT_ADD':
        return const PhotoDeclinedMember();
      case 'NOT_UPLOADER':
        return const PhotoUploaderOnly();
      case 'TOO_MANY_PHOTOS':
        return const TooManyPhotosInUpload();
      case 'ALBUM_FULL':
        return const AlbumFull();
      case 'INVALID_INPUT' || 'NOT_AUTHENTICATED':
        return UnknownPhotoFailure(error);
    }
  }
  if (isSupabaseNetworkError(error)) return const PhotoNetworkFailure();
  return UnknownPhotoFailure(error);
}
