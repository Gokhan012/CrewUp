import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

// Static checks of supabase/migrations/*.sql against the project's Supabase
// conventions. Nothing is executed.

const _eventErrors = 'lib/features/events/data/supabase_event_errors.dart';
const _pollErrors = 'lib/features/poll/data/supabase_poll_errors.dart';
const _taskErrors = 'lib/features/tasks/data/supabase_task_errors.dart';

/// Which Dart mapper handles the codes a migration's functions raise.
const _mapperByFile = {
  '0002_events.sql': _eventErrors,
  '0003_poll.sql': _pollErrors,
  '0004_tasks.sql': _taskErrors,
};

/// Functions that belong to another feature than the file they're in.
const _mapperByFunction = {'leave_event': _eventErrors};

/// Codes mapped in Dart before SQL raises them.
const _mappedAhead = {
  _eventErrors: {
    'NON_ZERO_BALANCE', // leave_event, step 7c
    // Owner checks of 0002 are RLS plus a Dart pre-check; no 0002
    // function raises it yet.
    'NOT_OWNER',
  },
};

class _Function {
  _Function(this.file, this.name, this.header, this.body);

  final String file;
  final String name;
  final String header;
  final String body;
}

String _stripComments(String sql) => sql.replaceAll(RegExp(r'--[^\n]*'), '');

void main() {
  final files =
      Directory('supabase/migrations')
          .listSync()
          .whereType<File>()
          .where((f) => f.path.endsWith('.sql'))
          .toList()
        ..sort((a, b) => a.path.compareTo(b.path));
  final sources = {
    for (final f in files)
      f.uri.pathSegments.last: _stripComments(f.readAsStringSync()),
  };
  final functionPattern = RegExp(
    r'create or replace function public\.(\w+)\(([^)]*)\)([\s\S]*?)\$\$([\s\S]*?)\$\$;',
  );
  final functions = [
    for (final MapEntry(key: file, value: sql) in sources.entries)
      for (final m in functionPattern.allMatches(sql))
        _Function(file, m[1]!, m[3]!, m[4]!),
  ];

  test('the migrations are found', () {
    expect(
      sources.keys,
      containsAll([
        '0001_profiles.sql',
        '0002_events.sql',
        '0003_poll.sql',
        '0004_tasks.sql',
      ]),
    );
    expect(functions.map((f) => f.name), contains('toggle_time_vote'));
    expect(functions.map((f) => f.name), contains('claim_task'));
  });

  test('every table enables row level security in its migration', () {
    final missing = <String>[];
    for (final MapEntry(key: file, value: sql) in sources.entries) {
      final tables = RegExp(r'create table (?:if not exists )?public\.(\w+)')
          .allMatches(sql);
      for (final t in tables) {
        if (!sql.contains(
          'alter table public.${t[1]} enable row level security',
        )) {
          missing.add('$file: ${t[1]}');
        }
      }
    }
    expect(missing, isEmpty);
  });

  test('auth.uid() is always written as (select auth.uid())', () {
    final bare = <String>[];
    for (final MapEntry(key: file, value: sql) in sources.entries) {
      final count = RegExp(r'(?<!\(select )auth\.uid\(\)').allMatches(sql);
      if (count.isNotEmpty) bare.add('$file: ${count.length}x');
    }
    expect(bare, isEmpty);
  });

  test('security definer functions set search_path = \'\'', () {
    final missing = [
      for (final f in functions)
        if (f.header.contains('security definer') &&
            !f.header.contains("set search_path = ''"))
          '${f.file}: ${f.name}',
    ];
    expect(missing, isEmpty);
  });

  test('every function is revoked from public, anon and granted to '
      'authenticated (or also revoked from it: trigger/internal)', () {
    final problems = <String>[];
    for (final f in functions) {
      final sql = sources[f.file]!;
      final revoke = RegExp(
        'revoke execute on function public\\.${f.name}\\([^)]*\\) '
        'from public, anon(, authenticated)?;',
      ).firstMatch(sql);
      if (revoke == null) {
        problems.add('${f.file}: ${f.name} not revoked from public, anon');
        continue;
      }
      final internal = revoke[1] != null;
      final granted = RegExp(
        'grant execute on function public\\.${f.name}\\([^)]*\\) '
        'to authenticated;',
      ).hasMatch(sql);
      if (!internal && !granted) {
        problems.add('${f.file}: ${f.name} not granted to authenticated');
      }
      if (internal && granted) {
        problems.add('${f.file}: ${f.name} both internal and granted');
      }
    }
    expect(problems, isEmpty);
  });

  test('nothing is granted to anon', () {
    final grants = [
      for (final MapEntry(key: file, value: sql) in sources.entries)
        for (final m in RegExp(
          r'\bgrant\b[^;]*\bto\b[^;]*\banon\b',
        ).allMatches(sql))
          '$file: ${m[0]}',
    ];
    expect(grants, isEmpty);
  });

  test('every raised error code is mapped in Dart and vice versa', () {
    final raised = <String, Set<String>>{};
    for (final f in functions) {
      final codes = RegExp(r"raise exception '([A-Z_]+)'")
          .allMatches(f.body)
          .map((m) => m[1]!)
          .toSet();
      if (codes.isEmpty) continue;
      final mapper = _mapperByFunction[f.name] ?? _mapperByFile[f.file];
      expect(mapper, isNotNull, reason: '${f.file}: ${f.name} has no mapper');
      raised.putIfAbsent(mapper!, () => {}).addAll(codes);
    }
    for (final mapper in _mapperByFile.values) {
      final dart = File(mapper).readAsStringSync();
      final mapped = RegExp(
        r"case '([A-Z][A-Z_]*[A-Z])'|\|\| '([A-Z][A-Z_]*[A-Z])'",
      ).allMatches(dart).map((m) => m[1] ?? m[2]!).toSet();
      final sql = raised[mapper] ?? {};
      expect(
        sql.difference(mapped),
        isEmpty,
        reason: 'raised in SQL but not mapped in $mapper',
      );
      expect(
        mapped.difference(sql).difference(_mappedAhead[mapper] ?? {}),
        isEmpty,
        reason: 'mapped in $mapper but never raised in SQL',
      );
    }
  });
}
