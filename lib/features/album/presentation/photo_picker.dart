import 'dart:ui' as ui;

import 'package:image_picker/image_picker.dart';

import '../domain/photo.dart';

/// Picks photos on the device. Tests replace it through
/// `photoPickerProvider`.
abstract interface class PhotoPicker {
  /// Several photos from the gallery (Android photo picker); [] if cancelled.
  Future<List<PickedPhoto>> pickFromGallery();

  /// One photo from the camera; [] if cancelled.
  Future<List<PickedPhoto>> pickFromCamera();
}

/// image_picker with the album's sizes: max 1600 px wide, quality 80.
/// No extra permissions: the Android photo picker and the camera app's
/// capture intent are used.
class ImagePickerPhotoPicker implements PhotoPicker {
  final _picker = ImagePicker();

  static const _maxWidth = 1600.0;
  static const _quality = 80;

  @override
  Future<List<PickedPhoto>> pickFromGallery() async {
    final files = await _picker.pickMultiImage(
      maxWidth: _maxWidth,
      imageQuality: _quality,
      limit: PhotoRules.maxPerUpload,
    );
    return [for (final file in files) await _describe(file.path)];
  }

  @override
  Future<List<PickedPhoto>> pickFromCamera() async {
    final file = await _picker.pickImage(
      source: ImageSource.camera,
      maxWidth: _maxWidth,
      imageQuality: _quality,
    );
    return file == null ? const [] : [await _describe(file.path)];
  }

  /// Reads the pixel size from the file header without decoding the image.
  Future<PickedPhoto> _describe(String path) async {
    final buffer = await ui.ImmutableBuffer.fromFilePath(path);
    final descriptor = await ui.ImageDescriptor.encoded(buffer);
    final photo = PickedPhoto(
      path: path,
      width: descriptor.width,
      height: descriptor.height,
    );
    descriptor.dispose();
    buffer.dispose();
    return photo;
  }
}
