import 'package:image_picker/image_picker.dart';

enum AvatarSource { gallery, camera }

abstract interface class AvatarPicker {
  Future<String?> pick(AvatarSource source);
}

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
