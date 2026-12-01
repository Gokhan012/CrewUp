import 'dart:async';
import 'dart:io';
import 'dart:math';

import 'package:etkinlik_organizatoru/core/storage_files.dart';
import 'package:etkinlik_organizatoru/core/supabase_network.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

void main() {
  test('network errors', () {
    expect(isSupabaseNetworkError(const SocketException('x')), isTrue);
    expect(isSupabaseNetworkError(TimeoutException('x')), isTrue);
    expect(isSupabaseNetworkError(AuthRetryableFetchException()), isTrue);
    expect(
      isSupabaseNetworkError(
        const StorageException('x', statusCode: '_ClientSocketException'),
      ),
      isTrue,
    );
    expect(
      isSupabaseNetworkError(const StorageException('x', statusCode: '403')),
      isFalse,
    );
    expect(isSupabaseNetworkError(const StorageException('x')), isFalse);
    expect(
      isSupabaseNetworkError(const PostgrestException(message: 'x')),
      isFalse,
    );
  });

  test('storage names match the paths the migrations allow', () {
    final name = RegExp(r'^[0-9a-f]{32}\.(jpg|jpeg|png|webp|gif|heic|heif)$');
    for (final path in ['/a/b.JPG', r'C:\x\y.png', 'x.heic', 'x', 'x.exe']) {
      expect(StorageFiles.randomName(path), matches(name));
    }
    expect(StorageFiles.extensionOf('/a.b/c'), 'jpg');
    expect(StorageFiles.contentTypeOf('/a/b.JPG'), 'image/jpeg');
    expect(StorageFiles.contentTypeOf('/a/b.png'), 'image/png');
    expect(
      StorageFiles.randomName('a.jpg', Random(1)),
      isNot(StorageFiles.randomName('a.jpg', Random(2))),
    );
  });
}
