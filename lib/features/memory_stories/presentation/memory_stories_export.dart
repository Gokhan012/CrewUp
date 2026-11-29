import 'dart:ui' as ui;

import 'package:flutter/rendering.dart';
import 'package:share_plus/share_plus.dart';

import '../../../core/turkish_text.dart';
import 'memory_stories_card_view.dart';
import 'memory_stories_providers.dart';

/// Exported card size in pixels.
const memoryStoryExportWidth = 1080;
const memoryStoryExportHeight = 1920;

/// "selinin-dogum-gunu-ani-hikayesi-1.png" ([index] starts at 0).
String memoryStoryFileName(String eventTitle, int index) =>
    '${asciiSlug(eventTitle)}-ani-hikayesi-${index + 1}.png';

/// Renders the card inside [boundary] to a 1080×1920 PNG. The boundary
/// holds a card laid out at [memoryStoryCardSize], so the pixel ratio follows
/// from its logical size, whatever the screen size.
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
