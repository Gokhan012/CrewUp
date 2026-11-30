import 'dart:async';
import 'dart:io';

import 'package:supabase_flutter/supabase_flutter.dart';

const networkHint = 'NETWORK: emulator has no internet or URL is wrong';

class ErrorDescription {
  const ErrorDescription({
    required this.type,
    this.fields = const {},
    this.hint,
    this.stackFrames = const [],
  });

  final String type;
  final Map<String, String> fields;
  final String? hint;
  final List<String> stackFrames;

  String get summary => [
    ?hint,
    type,
    for (final MapEntry(:key, :value) in fields.entries) '$key=$value',
  ].join(' ');
}

ErrorDescription describeError(Object error, [StackTrace? stack]) {
  final type = error.runtimeType.toString();
  Map<String, String> pick(Map<String, Object?> all) => {
    for (final MapEntry(:key, :value) in all.entries)
      if (value != null && '$value'.isNotEmpty) key: '$value',
  };

  switch (error) {
    case AuthRetryableFetchException():
      return ErrorDescription(
        type: type,
        hint: networkHint,
        fields: pick({
          'message': error.message,
          'statusCode': error.statusCode,
        }),
      );
    case AuthWeakPasswordException():
      return ErrorDescription(
        type: type,
        fields: pick({
          'statusCode': error.statusCode,
          'code': error.code,
          'message': error.message,
          'reasons': error.reasons.join(','),
        }),
      );
    case AuthUnknownException():
      return ErrorDescription(
        type: type,
        fields: pick({
          'statusCode': error.statusCode,
          'message': error.message,
          'originalError': error.originalError.runtimeType,
        }),
      );
    case AuthException():
      return ErrorDescription(
        type: type,
        fields: pick({
          'statusCode': error.statusCode,
          'code': error.code,
          'message': error.message,
        }),
      );
    case PostgrestException():
      return ErrorDescription(
        type: type,
        fields: pick({
          'code': error.code,
          'message': error.message,
          'details': error.details,
          'hint': error.hint,
        }),
      );
    case StorageException():
      return ErrorDescription(
        type: type,
        fields: pick({
          'statusCode': error.statusCode,
          'error': error.error,
          'message': error.message,
        }),
      );
    case SocketException():
      return ErrorDescription(
        type: type,
        hint: networkHint,
        fields: pick({'message': error.message, 'osError': error.osError}),
      );
    case TlsException():
      return ErrorDescription(
        type: type,
        hint: '$networkHint (TLS handshake failed)',
        fields: pick({
          'type': error.type,
          'message': error.message,
          'osError': error.osError,
        }),
      );
    case TimeoutException():
      return ErrorDescription(
        type: type,
        hint: networkHint,
        fields: pick({'message': error.message, 'duration': error.duration}),
      );
  }
  if (type == 'ClientException') {
    return ErrorDescription(
      type: type,
      hint: networkHint,
      fields: {'message': '$error'},
    );
  }
  return ErrorDescription(
    type: type,
    fields: {'error': '$error'},
    stackFrames: stack == null
        ? const []
        : stack
              .toString()
              .split('\n')
              .where((line) => line.trim().isNotEmpty)
              .take(8)
              .toList(),
  );
}
