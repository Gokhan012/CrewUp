import 'dart:async';
import 'dart:io';

import 'package:supabase_flutter/supabase_flutter.dart';

bool isSupabaseNetworkError(Object error) => switch (error) {
  SocketException() ||
  TimeoutException() ||
  AuthRetryableFetchException() => true,
  StorageException(:final statusCode) =>
    statusCode != null && int.tryParse(statusCode) == null,
  _ => false,
};
