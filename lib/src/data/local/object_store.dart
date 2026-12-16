// The pinned Isar generator supplies these schema codecs. Keep the adapter
// separate from generated files and test before updating isar_community.
// ignore_for_file: invalid_use_of_protected_member, invalid_use_of_visible_for_testing_member
import 'dart:async';
import 'dart:convert';
import 'package:isar_community/isar.dart';
import 'package:sqlite3/sqlite3.dart' as sql;

part 'object_codec.dart';

/// SQLCipher-backed implementation of the collection operations PennyPilot
/// uses. Object fields are named so generated offset changes don't shuffle data.
class ObjectStore extends Isar {
  final sql.Database db;
  final _changes = StreamController<Set<String>>.broadcast();
  Future<void> _tail = Future.value();
  ObjectStore(this.db) : super('encrypted');
  final _tables = <Type, IsarCollection<dynamic>>{};
  Timer? _externalChanges;
  void finishRegistration() {
    attachCollections(_tables);
    // Workmanager writes through another connection. Its commits must
    // refresh subscription streams even when the dashboard stays mounted.
    int version() =>
        db.select('PRAGMA data_version').single.values.first as int;
    var current = version();
    _externalChanges = Timer.periodic(const Duration(seconds: 30), (_) {
      if (!_changes.hasListener) return;
      final next = version();
      if (current != next) {
        current = next;
        _changes.add(_tables.values.map((t) => t.name).toSet());
      }
    });
  }

  void register<T>(CollectionSchema<T> schema) {
    final table = _Table<T>(this, schema);
    _tables[T] = table;
    db.execute(
        'CREATE TABLE IF NOT EXISTS "${schema.name}" (id INTEGER PRIMARY KEY AUTOINCREMENT, data TEXT NOT NULL)');
    for (final index in schema.indexes.values) {
      final fields =
          index.properties.map((p) => table.column(p.name)).join(',');
      db.execute(
          'CREATE ${index.unique ? "UNIQUE" : ""} INDEX IF NOT EXISTS "${schema.name}_${index.name}" ON "${schema.name}" ($fields)');
    }
  }

  Future<void> verifyBatch<T>(List<T> batch) async {
    final table = this.collection<T>() as _Table<T>;
    final rows = await table.getAll(batch.map(table.schema.getId).toList());
    for (var i = 0; i < batch.length; i++) {
      if (rows[i] == null ||
          table.encode(rows[i] as T) != table.encode(batch[i])) {
        throw StateError('Failed to verify ${table.name}');
      }
    }
  }

  Set<String>? get _writing => Zone.current[this] as Set<String>?;
  Future<T> read<T>(T Function() operation) async {
    if (_writing == null) await _tail;
    return operation();
  }

  void changed(String table) {
    final pending = _writing;
    if (pending == null) throw StateError('Write requires a transaction');
    pending.add(table);
  }

  @override
  Future<T> writeTxn<T>(Future<T> Function() callback,
      {bool silent = false}) async {
    if (_writing != null) throw StateError('Nested transaction');
    final before = _tail;
    final done = Completer<void>();
    _tail = done.future;
    await before;
    try {
      db.execute('BEGIN IMMEDIATE');
      final pending = <String>{};
      try {
        final result = await runZoned(callback, zoneValues: {this: pending});
        db.execute('COMMIT');
        if (!silent && pending.isNotEmpty) _changes.add(pending);
        return result;
      } catch (_) {
        db.execute('ROLLBACK');
        rethrow;
      }
    } finally {
      done.complete();
    }
  }

  @override
  Future<bool> close({bool deleteFromDisk = false}) async {
    if (deleteFromDisk) {
      throw UnsupportedError('Use the transactional data wipe');
    }
    await _tail;
    _externalChanges?.cancel();
    await _changes.close();
    db.dispose();
    await super.close();
    return true;
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => throw UnsupportedError(
      'Unsupported object store operation ${invocation.memberName}');
}

class _Table<T> extends IsarCollection<T> {
  @override
  final ObjectStore isar;
  @override
  final CollectionSchema<T> schema;
  _Table(this.isar, this.schema);
  sql.Database get db => isar.db;
  late final offsets = List<int>.generate(schema.properties.length, (i) => i);
  late final fields = schema.properties.values.map((p) => p.name).toList();
  String column(String key) {
    if (key == 'id') return 'id';
    if (!schema.properties.containsKey(key)) {
      throw StateError('Unknown property');
    }
    return "json_extract(data, '\$.$key')";
  }

  T decode(sql.Row row) => schema.deserialize(
      row['id'] as int,
      _Codec(fields, jsonDecode(row['data'] as String) as Map<String, dynamic>),
      offsets, {});
  String encode(T object) {
    final codec = _Codec(fields, {});
    schema.serialize(object, codec, offsets, {});
    return jsonEncode(codec.values);
  }

  @override
  Future<List<int>> putAll(List<T> objects) async {
    isar.changed(name);
    final ids = <int>[];
    for (final item in objects) {
      var id = schema.getId(item);
      db.execute(
          'INSERT INTO "$name"(id,data) VALUES (?,?) ON CONFLICT(id) DO UPDATE SET data=excluded.data',
          [id == Isar.autoIncrement ? null : id, encode(item)]);
      if (id == Isar.autoIncrement) id = db.lastInsertRowId;
      schema.attach(this, id, item);
      ids.add(id);
    }
    return ids;
  }

  @override
  Future<List<T?>> getAll(List<int> ids) => isar.read(() => ids.map((id) {
        final row =
            db.select('SELECT * FROM "$name" WHERE id=?', [id]).firstOrNull;
        return row == null ? null : decode(row);
      }).toList());
  @override
  Future<int> deleteAll(List<int> ids) async {
    isar.changed(name);
    var n = 0;
    for (final id in ids) {
      db.execute('DELETE FROM "$name" WHERE id=?', [id]);
      n += db.updatedRows;
    }
    return n;
  }

  @override
  Future<int> count() => isar.read(
      () => db.select('SELECT count(*) AS n FROM "$name"').first['n'] as int);
  @override
  Future<void> clear() async {
    isar.changed(name);
    db.execute('DELETE FROM "$name"');
    db.execute('DELETE FROM sqlite_sequence WHERE name=?', [name]);
  }

  @override
  Query<R> buildQuery<R>(
      {List<WhereClause> whereClauses = const [],
      bool whereDistinct = false,
      Sort whereSort = Sort.asc,
      FilterOperation? filter,
      List<SortProperty> sortBy = const [],
      List<DistinctProperty> distinctBy = const [],
      int? offset,
      int? limit,
      String? property}) {
    if (whereClauses.isNotEmpty ||
        whereDistinct ||
        distinctBy.isNotEmpty ||
        property != null ||
        R != T) {
      throw UnsupportedError('Unsupported indexed or projected query on $name');
    }
    final args = <Object?>[];
    String bind(Object? value) {
      args.add(switch (value) {
        DateTime d => d.microsecondsSinceEpoch,
        Enum e => e.index,
        bool b => b ? 1 : 0,
        _ => value,
      });
      return '?';
    }

    String predicate(FilterOperation? op) {
      if (op == null) return '1';
      if (op is FilterGroup) {
        if (op.filters.isEmpty) return '1';
        final parts = op.filters.map(predicate);
        return switch (op.type) {
          FilterGroupType.and => '(${parts.join(" AND ")})',
          FilterGroupType.or => '(${parts.join(" OR ")})',
          FilterGroupType.not => 'NOT (${parts.single})',
          _ => throw UnsupportedError('Unsupported filter group'),
        };
      }
      final f = op as FilterCondition;
      final c = column(f.property) + (f.caseSensitive ? '' : ' COLLATE NOCASE');
      final lower = f.include1 ? '>=' : '>';
      final upper = f.include2 ? '<=' : '<';
      return switch (f.type) {
        FilterConditionType.isNull => '$c IS NULL',
        FilterConditionType.isNotNull => '$c IS NOT NULL',
        FilterConditionType.equalTo => '$c IS ${bind(f.value1)}',
        FilterConditionType.greaterThan => '$c $lower ${bind(f.value1)}',
        FilterConditionType.lessThan =>
          '$c ${f.include1 ? "<=" : "<"} ${bind(f.value1)}',
        FilterConditionType.between =>
          '($c $lower ${bind(f.value1)} AND $c $upper ${bind(f.value2)})',
        _ => throw UnsupportedError('Unsupported filter ${f.type}'),
      };
    }

    final order = [
      for (final s in sortBy) '${column(s.property)} ${s.sort.name}',
      'id ${whereSort.name}'
    ].join(',');
    final query =
        'FROM "$name" WHERE ${predicate(filter)} ORDER BY $order LIMIT ${limit ?? -1} OFFSET ${offset ?? 0}';
    return _Selection<T>(this, query, args) as Query<R>;
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => throw UnsupportedError(
      'Unsupported operation on $name: ${invocation.memberName}');
}

class _Selection<T> extends Query<T> {
  final _Table<T> table;
  final String query;
  final List<Object?> args;
  _Selection(this.table, this.query, this.args);
  @override
  ObjectStore get isar => table.isar;
  @override
  Future<List<T>> findAll() => isar.read(
      () => isar.db.select('SELECT * $query', args).map(table.decode).toList());
  @override
  Future<T?> findFirst() => isar.read(() {
        final row = isar.db
            .select('SELECT * FROM (SELECT * $query) LIMIT 1', args)
            .firstOrNull;
        return row == null ? null : table.decode(row);
      });
  @override
  Future<int> count() => isar.read(() => isar.db
      .select('SELECT count(*) AS n FROM (SELECT id $query)', args)
      .first['n'] as int);
  @override
  Future<int> deleteAll() => table.deleteAll(isar.db
      .select('SELECT id $query', args)
      .map((r) => r['id'] as int)
      .toList());
  @override
  Stream<List<T>> watch({bool fireImmediately = false}) {
    final events =
        isar._changes.stream.where((tables) => tables.contains(table.name));
    return Stream<void>.multi((sink) {
      final sub = events.listen((_) => sink.add(null), onDone: sink.close);
      sink.onCancel = sub.cancel;
      if (fireImmediately) sink.add(null);
    }).asyncMap((_) => findAll());
  }

  @override
  dynamic noSuchMethod(Invocation invocation) =>
      throw UnsupportedError('Unsupported selection ${invocation.memberName}');
}
