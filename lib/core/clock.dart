import 'package:flutter_riverpod/flutter_riverpod.dart';

/// "Now" for the UI (effective status, relative times). Tests override it.
final clockProvider = Provider<DateTime Function()>((ref) => DateTime.now);
