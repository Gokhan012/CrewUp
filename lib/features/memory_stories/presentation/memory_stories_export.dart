import 'dart:ui' as ui;

import 'package:flutter/rendering.dart';
import 'package:share_plus/share_plus.dart';

import '../../../core/turkish_text.dart';
import 'memory_stories_providers.dart';

const memoryStoryExportWidth = 1080;
const memoryStoryExportHeight = 1920;

String memoryStoryFileName(String eventTitle, int index) =>
    '${asciiSlug(eventTitle)}-ani-hikayesi-${index + 1}.png';

Future<MemoryStoryImage> exportCard(
  RenderRepaintBoundary boundary, {
  required String fileName,
}) async {
  final ratio = memoryStoryExportWidth / boundary.size.width;
  final image = await boundary.toImage(pixelRatio: ratio);
  try {
    if (image.width != memoryStoryExportWidth ||
        image.height != memoryStoryExportHeight) {
      throw StateError('Unexpected size ${image.width}×${image.height}');
    }
    final data = await image.toByteData(format: ui.ImageByteFormat.png);
    if (data == null) throw StateError('PNG encoding failed');
    return MemoryStoryImage(
      XFile.fromData(
        data.buffer.asUint8List(),
        mimeType: 'image/png',
        name: fileName,
      ),
      fileName,
    );
  } finally {
    image.dispose();
  }
}
