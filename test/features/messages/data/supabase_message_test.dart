import 'dart:io';

import 'package:etkinlik_organizatoru/features/friends/domain/friendship.dart';
import 'package:etkinlik_organizatoru/features/messages/data/message_rows.dart';
import 'package:etkinlik_organizatoru/features/messages/data/supabase_message_errors.dart';
import 'package:etkinlik_organizatoru/features/messages/domain/message.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

void main() {
  test('errors', () {
    MessageFailure raised(String code) =>
        mapMessageError(PostgrestException(message: code, code: 'P0001'));
    expect(raised('CONVERSATION_NOT_FOUND'), isA<ConversationNotFound>());
    expect(raised('CANNOT_MESSAGE'), isA<CannotMessage>());
    expect(
      (raised('MESSAGE_EMPTY') as InvalidMessage).error,
      MessageTextError.empty,
    );
    expect(
      (raised('MESSAGE_TOO_LONG') as InvalidMessage).error,
      MessageTextError.tooLong,
    );
    expect(raised('NEW'), isA<UnknownMessageFailure>());
    expect(
      mapMessageError(const SocketException('x')),
      isA<MessageNetworkFailure>(),
    );
  });

  test('rows', () {
    final previews = MessageRows.previews([
      {
        'conversation_id': 'conv-a-b',
        'other': {'id': 'b', 'full_name': 'Can', 'avatar_url': null},
        'last_message': {
          'id': 'm1',
          'conversation_id': 'conv-a-b',
          'sender_id': 'b',
          'body': 'Selam',
          'sent_at': '2026-11-20T07:30:00+00:00',
          'read_at': null,
        },
        'unread': 1,
      },
    ], (row) => PublicProfile(id: row['id'], fullName: row['full_name']));
    final preview = previews.single;
    expect(preview.other.fullName, 'Can');
    expect(preview.unread, 1);
    expect(preview.lastMessage!.text, 'Selam');
    expect(preview.lastMessage!.isUnreadFor('a'), isTrue);
    expect(
      preview.lastMessage!.sentAt,
      DateTime.utc(2026, 11, 20, 7, 30).toLocal(),
    );
  });

  test('the conversation id of the migration is the one Dart makes', () {
    const a = '0a000000-0000-4000-8000-000000000001';
    const b = 'f0000000-0000-4000-8000-000000000002';
    expect(Conversation.idFor(b, a), 'conv-$a-$b');
  });
}
