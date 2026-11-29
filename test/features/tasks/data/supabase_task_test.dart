import 'dart:async';
import 'dart:io';

import 'package:etkinlik_organizatoru/features/tasks/data/supabase_task_errors.dart';
import 'package:etkinlik_organizatoru/features/tasks/data/task_rows.dart';
import 'package:etkinlik_organizatoru/features/tasks/domain/task.dart';
import 'package:etkinlik_organizatoru/features/tasks/domain/task_failure.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

void main() {
  group('task errors', () {
    TaskFailure raised(String code) =>
        mapTaskError(PostgrestException(message: code, code: 'P0001'));

    test('stable codes from the SQL functions', () {
      expect(raised('EVENT_NOT_FOUND'), isA<TaskNotFound>());
      expect(raised('TASK_NOT_FOUND'), isA<TaskNotFound>());
      expect(raised('NOT_MEMBER'), isA<TaskMembersOnly>());
      expect(raised('DECLINED_CANT_ADD'), isA<TaskDeclinedCantAdd>());
      expect(raised('DECLINED_CANT_CLAIM'), isA<TaskDeclinedMember>());
      expect(raised('NOT_CREATOR_OR_OWNER'), isA<TaskCreatorOrOwnerOnly>());
      expect(raised('TASK_ALREADY_CLAIMED'), isA<TaskAlreadyClaimed>());
      expect(raised('NOT_ASSIGNEE'), isA<TaskAssigneeOnly>());
      expect(raised('TASK_DONE'), isA<TaskDoneCantRelease>());
      expect(raised('NOT_ASSIGNEE_OR_OWNER'), isA<TaskAssigneeOrOwnerOnly>());
      expect(raised('INVALID_INPUT'), isA<InvalidTaskInput>());
      expect(raised('NOT_AUTHENTICATED'), isA<UnknownTaskFailure>());
      expect(raised('SOMETHING_NEW'), isA<UnknownTaskFailure>());
    });

    test('postgres and PostgREST codes', () {
      TaskFailure pg(String code) =>
          mapTaskError(PostgrestException(message: 'x', code: code));
      expect(pg('23514'), isA<InvalidTaskInput>());
      expect(pg('22001'), isA<InvalidTaskInput>());
      expect(pg('23502'), isA<InvalidTaskInput>());
      expect(pg('PGRST116'), isA<TaskNotFound>());
      expect(pg('XX000'), isA<UnknownTaskFailure>());
    });

    test('network, passthrough and unknown', () {
      expect(
        mapTaskError(const SocketException('offline')),
        isA<TaskNetworkFailure>(),
      );
      expect(mapTaskError(TimeoutException('slow')), isA<TaskNetworkFailure>());
      expect(
        mapTaskError(AuthRetryableFetchException()),
        isA<TaskNetworkFailure>(),
      );
      expect(
        mapTaskError(const TaskAlreadyClaimed()),
        isA<TaskAlreadyClaimed>(),
      );
      expect(mapTaskError(StateError('?')), isA<UnknownTaskFailure>());
    });
  });

  group('task rows', () {
    Map<String, dynamic> row({
      String category = 'drinks',
      Object? note,
      Object? assignee,
      bool done = false,
      Object? doneAt,
    }) => {
      'id': 't1',
      'event_id': 'e1',
      'title': 'Ayran',
      'category': category,
      'note': note,
      'created_by': 'u1',
      'assignee_id': assignee,
      'done': done,
      'done_at': doneAt,
      'created_at': '2026-11-20T07:30:00+00:00',
    };

    test('open task', () {
      final task = TaskRows.task(row());
      expect(task.title, 'Ayran');
      expect(task.category, TaskCategory.drinks);
      expect(task.note, isNull);
      expect(task.assigneeId, isNull);
      expect(task.done, isFalse);
      expect(task.doneAt, isNull);
      expect(task.createdAt, DateTime.utc(2026, 11, 20, 7, 30).toLocal());
    });

    test('claimed and done; unknown category falls back to other', () {
      final task = TaskRows.task(
        row(
          category: 'boats',
          note: '2 lt',
          assignee: 'u2',
          done: true,
          doneAt: '2026-11-22T09:00:00+00:00',
        ),
      );
      expect(task.category, TaskCategory.other);
      expect(task.note, '2 lt');
      expect(task.assigneeId, 'u2');
      expect(task.done, isTrue);
      expect(task.doneAt, DateTime.utc(2026, 11, 22, 9).toLocal());
    });

    test('draft parameters', () {
      expect(
        TaskRows.draftParams(
          TaskDraft(
            title: '  Mangal kömürü ',
            category: TaskCategory.equipment,
            note: ' ',
          ),
        ),
        {'p_title': 'Mangal kömürü', 'p_category': 'equipment', 'p_note': null},
      );
    });
  });
}
