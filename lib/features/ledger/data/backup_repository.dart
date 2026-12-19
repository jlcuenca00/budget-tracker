import 'dart:convert';
import 'dart:io';

import 'package:drift/native.dart';

import '../domain/budget.dart';
import 'budget_repository.dart';
import 'database.dart';

class BackupRepository {
  BackupRepository(this.db);
  final AppDatabase db;

  static const maxBytes = 16 * 1024 * 1024;
  static const _columns = {
    'wallets': ['id', 'name', 'currency', 'archived'],
    'categories': ['id', 'name', 'kind', 'parent_id', 'archived'],
    'entries': [
      'id',
      'kind',
      'wallet_id',
      'destination_id',
      'amount',
      'title',
      'occurred_at',
      'created_at',
      'deleted_at',
    ],
    'entry_items': ['id', 'entry_id', 'name', 'amount', 'category_id'],
    'local_changes': [
      'sequence',
      'mutation_id',
      'entity_id',
      'operation',
      'created_at',
    ],
    'quick_expense_presets': [
      'id',
      'name',
      'amount',
      'wallet_id',
      'category_id',
    ],
    'app_settings': ['key', 'value'],
  };
  static const _integers = {
    'archived',
    'amount',
    'occurred_at',
    'created_at',
    'deleted_at',
    'sequence',
  };
  static const _nullable = {
    'parent_id',
    'destination_id',
    'category_id',
    'deleted_at',
  };

  Future<String> exportBackup() => db.transaction(() => _snapshot(db));

  Future<String> _snapshot(AppDatabase target) async {
    final data = {
      for (final table in _columns.keys)
        table: (await target.customSelect('SELECT * FROM "$table"').get())
            .map((row) => row.data)
            .toList(),
    };
    final result = jsonEncode({
      'format': 'money-tracker-backup',
      'version': 1,
      'schema': db.schemaVersion,
      'tables': data,
    });
    if (utf8.encode(result).length > maxBytes) {
      throw const FormatException('Backup exceeds the size limit.');
    }
    return result;
  }

  Map<String, List<Map<String, Object?>>> _decode(String content) {
    if (utf8.encode(content).length > maxBytes) {
      throw const FormatException('Backup exceeds the size limit.');
    }
    final value = jsonDecode(content);
    if (value is! Map ||
        value['format'] != 'money-tracker-backup' ||
        value['version'] != 1 ||
        value['schema'] != db.schemaVersion ||
        value['tables'] is! Map) {
      throw const FormatException('Unsupported backup format or version.');
    }
    final tables = value['tables'] as Map;
    if (tables.length != _columns.length) {
      throw const FormatException('Backup tables are incomplete.');
    }
    return _columns.map((table, columns) {
      final rows = tables[table];
      if (rows is! List) throw const FormatException('Missing backup table.');
      return MapEntry(
        table,
        rows.map((row) {
          if (row is! Map || row.length != columns.length) {
            throw const FormatException('Invalid backup row.');
          }
          return <String, Object?>{
            for (final column in columns) column: _field(row, column),
          };
        }).toList(),
      );
    });
  }

  Object? _field(Map<dynamic, dynamic> row, String column) {
    final value = row[column];
    if (row.containsKey(column) &&
        ((value == null && _nullable.contains(column)) ||
            (_integers.contains(column) ? value is int : value is String))) {
      return value;
    }
    throw const FormatException('Invalid backup field.');
  }

  Future<int> inspect(String content) async {
    final data = _decode(content);
    final scratch = AppDatabase.forTesting(NativeDatabase.memory());
    try {
      await scratch.transaction(() => _replace(scratch, data));
      return data['entries']!.where((row) => row['deleted_at'] == null).length;
    } finally {
      await scratch.close();
    }
  }

  Future<void> restore(String content, File recovery) async {
    final data = _decode(content);
    await db.transaction(() async {
      final previous = await _snapshot(db);
      final pending = File('${recovery.path}.tmp');
      await pending.writeAsString(previous, flush: true);
      await pending.rename(recovery.path);
      await _replace(db, data);
      db.markTablesUpdated(db.allTables);
    });
  }

  Future<void> _replace(
    AppDatabase target,
    Map<String, List<Map<String, Object?>>> data,
  ) async {
    await target.customStatement('PRAGMA defer_foreign_keys = ON');
    for (final table in _columns.keys.toList().reversed) {
      await target.customStatement('DELETE FROM "$table"');
    }
    for (final entry in _columns.entries) {
      final names = entry.value.map((name) => '"$name"').join(',');
      final placeholders = List.filled(entry.value.length, '?').join(',');
      for (final row in data[entry.key]!) {
        await target.customStatement(
          'INSERT INTO "${entry.key}" ($names) VALUES ($placeholders)',
          [for (final key in entry.value) row[key]],
        );
      }
    }
    final invalid = await target.customSelect('''
      SELECT id FROM entries e
      WHERE (kind = 'transfer' AND EXISTS
        (SELECT 1 FROM entry_items i WHERE i.entry_id = e.id))
      OR (kind <> 'transfer' AND amount <> COALESCE(
        (SELECT SUM(i.amount) FROM entry_items i WHERE i.entry_id = e.id), 0))
      UNION ALL
      SELECT i.id FROM entry_items i JOIN entries e ON e.id = i.entry_id
        JOIN categories c ON c.id = i.category_id WHERE c.kind <> e.kind
      UNION ALL
      SELECT p.id FROM quick_expense_presets p
        JOIN categories c ON c.id = p.category_id WHERE c.kind <> 'expense'
      LIMIT 1
    ''').get();
    final active = await target
        .customSelect('SELECT id FROM wallets WHERE archived = 0 LIMIT 1')
        .get();
    if (invalid.isNotEmpty ||
        active.isEmpty ||
        (await target.customSelect('PRAGMA foreign_key_check').get())
            .isNotEmpty) {
      throw const FormatException(
        'Backup contains inconsistent ledger records.',
      );
    }
    final settings = data['app_settings']!;
    for (final row in settings) {
      if (row['key'] == BudgetRepository.storageKey) {
        BudgetBook.fromJson(
          jsonDecode(row['value'] as String) as Map<String, dynamic>,
        );
      }
    }
  }

  Future<String> exportCsv() => db.transaction(() async {
    final rows = await db.customSelect('''
      SELECT e.occurred_at, e.kind, e.amount, w.name AS wallet,
        d.name AS destination, e.title
      FROM entries e JOIN wallets w ON w.id = e.wallet_id
      LEFT JOIN wallets d ON d.id = e.destination_id
      WHERE e.deleted_at IS NULL ORDER BY e.occurred_at DESC, e.id
    ''').get();
    final output = StringBuffer(
      'date_utc,type,amount,wallet,destination,title\r\n',
    );
    for (final row in rows) {
      final data = row.data;
      final amount = data['amount'] as int;
      final date = DateTime.fromMillisecondsSinceEpoch(
        data['occurred_at'] as int,
        isUtc: true,
      );
      output.writeln(
        [
              date.toIso8601String(),
              data['kind'],
              '${amount ~/ 100}.${(amount % 100).toString().padLeft(2, '0')}',
              _csvText(data['wallet']),
              _csvText(data['destination']),
              _csvText(data['title']),
            ].join(',') +
            '\r',
      );
    }
    return output.toString();
  });

  String _csvText(Object? value) {
    final text = value?.toString() ?? '';
    final safe = RegExp(r"^\s*[=+@-]|^[\t\r\n]").hasMatch(text)
        ? "'$text"
        : text;
    return '"${safe.replaceAll('"', '""')}"';
  }
}
