import 'dart:ui' as ui;

import 'package:image_picker/image_picker.dart';

import '../domain/photo.dart';

abstract interface class PhotoPicker {
  Future<List<PickedPhoto>> pickFromGallery();

  Future<List<PickedPhoto>> pickFromCamera();
}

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
