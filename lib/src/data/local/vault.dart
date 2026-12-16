import 'dart:ffi';
import 'dart:io';
import 'dart:math';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:sqlite3/open.dart';
import 'package:sqlite3/sqlite3.dart';

/// Keys live in a separate Keystore-backed namespace so disconnecting mail
/// accounts never removes the database key. Never regenerate a lost key.
abstract final class Vault {
  static const _storage = FlutterSecureStorage(
      aOptions: AndroidOptions(
          encryptedSharedPreferences: true,
          sharedPreferencesName: 'pilot_vault'));
  static Future<String>? _key;
  static Future<String> key(String dir) => _key ??= _load(dir);
  static Future<String> _load(String dir) async {
    open.overrideFor(
        OperatingSystem.android, () => DynamicLibrary.open('libsqlcipher.so'));
    final saved = await _storage.read(key: 'ledger');
    if (saved != null) return saved;
    if (File('$dir/objects.cipher').existsSync()) {
      throw StateError('Database key unavailable');
    }
    final random = Random.secure();
    final key = List.generate(
            32, (_) => random.nextInt(256).toRadixString(16).padLeft(2, '0'))
        .join();
    await _storage.write(key: 'ledger', value: key);
    if (await _storage.read(key: 'ledger') != key) {
      throw StateError('Key verification failed');
    }
    return key;
  }

  static String _raw(String key) {
    if (!RegExp(r'^[a-f0-9]{64}$').hasMatch(key)) throw const FormatException();
    return "\"x'$key'\"";
  }

  static void unlock(Database db, String key) {
    if (db.select('PRAGMA cipher_version').isEmpty) {
      throw StateError('SQLCipher required');
    }
    db.execute('PRAGMA key = ${_raw(key)}');
    db.execute('PRAGMA busy_timeout=5000');
    db.select('SELECT count(*) FROM sqlite_master');
  }

  static Database connect(String path, String key) {
    final db = sqlite3.open(path);
    try {
      unlock(db, key);
      return db;
    } catch (_) {
      db.dispose();
      rethrow;
    }
  }

  /// Convert an existing SQLite file using a sibling temporary database.
  /// Preserve the source until the encrypted file has been independently
  /// reopened and all tables, row counts and schema version verified.
  static void migrate(File file, String key) {
    if (!file.existsSync() || file.lengthSync() == 0) return;
    final handle = file.openSync();
    final header = handle.readSync(16);
    handle.closeSync();
    if (String.fromCharCodes(header) != 'SQLite format 3\x00') {
      connect(file.path, key).dispose();
      return;
    }
    final tmp = File('${file.path}.encrypting');
    if (tmp.existsSync()) tmp.deleteSync();
    final source = sqlite3.open(file.path);
    try {
      if (source.select('PRAGMA cipher_version').isEmpty) {
        throw StateError('SQLCipher required');
      }
      if (source.select('PRAGMA journal_mode=DELETE').first.values.first !=
          'delete') {
        throw StateError('Database busy');
      }
      source.execute('ATTACH DATABASE ? AS vault KEY ${_raw(key)}', [tmp.path]);
      source.select("SELECT sqlcipher_export('vault')");
      source.execute('PRAGMA vault.user_version=${source.userVersion}');
      source.execute('DETACH DATABASE vault');
      final copy = connect(tmp.path, key);
      try {
        if (copy.userVersion != source.userVersion ||
            copy.select('PRAGMA integrity_check').single.values.single !=
                'ok') {
          throw StateError('Invalid encrypted copy');
        }
        for (final row in source.select(
            "SELECT name FROM sqlite_master WHERE type='table' AND name NOT LIKE 'sqlite_%'")) {
          final table = (row['name'] as String).replaceAll('"', '""');
          final query = 'SELECT count(*) FROM "$table"';
          if (source.select(query).single.values.single !=
              copy.select(query).single.values.single) {
            throw StateError('Missing rows');
          }
        }
      } finally {
        copy.dispose();
      }
    } finally {
      source.dispose();
    }
    tmp.renameSync(file.path);
  }
}
