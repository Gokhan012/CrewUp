import 'package:image_picker/image_picker.dart';

enum AvatarSource { gallery, camera }

/// Picks one profile photo on the device. Tests replace it through
/// `avatarPickerProvider`.
abstract interface class AvatarPicker {
  /// The local file path; null if cancelled.
  Future<String?> pick(AvatarSource source);
}

/// image_picker, downscaled to avatar size. No extra permissions (see the
/// album's picker).
class ImagePickerAvatarPicker implements AvatarPicker {
  final _picker = ImagePicker();

  static const _maxWidth = 512.0;
  static const _quality = 80;

  @override
  Future<String?> pick(AvatarSource source) async {
    final file = await _picker.pickImage(
      source: switch (source) {
        AvatarSource.gallery => ImageSource.gallery,
        AvatarSource.camera => ImageSource.camera,
      },
      maxWidth: _maxWidth,
      imageQuality: _quality,
      preferredCameraDevice: CameraDevice.front,
    );
    return file?.path;
  }
}
