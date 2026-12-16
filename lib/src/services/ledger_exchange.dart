import 'dart:convert';
import 'dart:math';
import 'dart:typed_data';
import 'package:cryptography/cryptography.dart';
import 'package:isar_community/isar.dart';
import '../data/models/transaction_model.dart';
import '../presentation/providers/ledger_provider.dart';

/// Versioned, authenticated exchange. No account IDs, mailbox tokens or local
/// foreign keys leave the device. Match a multiset to retain repeated purchases.
abstract final class LedgerExchange {
  static const maxSize = 8 * 1024 * 1024;
  static const _header = [80, 80, 76, 1];
  static Future<SecretKey> _key(String password, List<int> salt) {
    if (password.trim().length < 12) throw const FormatException();
    return Pbkdf2(macAlgorithm: Hmac.sha256(), iterations: 600000, bits: 256)
        .deriveKeyFromPassword(password: password, nonce: salt);
  }

  static Future<Uint8List> seal(
      String password, List<Map<String, dynamic>> rows) async {
    final data = utf8.encode(jsonEncode(rows));
    if (data.length + 48 > maxSize || rows.length > 50000) {
      throw const FormatException();
    }
    final random = Random.secure();
    final salt = List.generate(16, (_) => random.nextInt(256));
    final box = await AesGcm.with256bits()
        .encrypt(data, secretKey: await _key(password, salt), aad: _header);
    return Uint8List.fromList([..._header, ...salt, ...box.concatenation()]);
  }

  static Future<List<TransactionModel>> open(
      String password, Uint8List file) async {
    if (file.length < 48 ||
        file.length > maxSize ||
        !_header.asMap().entries.every((e) => e.value == file[e.key])) {
      throw const FormatException();
    }
    final box = SecretBox.fromConcatenation(file.sublist(20),
        nonceLength: 12, macLength: 16);
    final plain = await AesGcm.with256bits().decrypt(box,
        secretKey: await _key(password, file.sublist(4, 20)), aad: _header);
    return decode(plain);
  }

  static List<TransactionModel> decode(List<int> plain) {
    final rows = jsonDecode(utf8.decode(plain)) as List;
    if (rows.length > 50000) throw const FormatException();
    return rows.map((r) {
      final t = TransactionModel()
        ..merchantName = r['merchant'] as String
        ..amount = (r['amount'] as num).toDouble()
        ..currency = r['currency'] as String
        ..date = DateTime.parse(r['date'] as String).toLocal()
        ..createdAt = DateTime.parse(r['created'] as String).toLocal()
        ..kind = (r['income'] as bool)
            ? TransactionKind.income
            : TransactionKind.expense
        ..category = r['category'] as String?
        ..notes = r['notes'] as String?
        ..originalEmailId = r['email'] as String?
        ..origin = TransactionOrigin.imported;
      if (!t.amount.isFinite ||
          t.merchantName.isEmpty ||
          !RegExp(r'^[A-Z]{3}$').hasMatch(t.currency)) {
        throw const FormatException();
      }
      return t;
    }).toList();
  }

  static Map<String, dynamic> row(Entry e) => {
        'merchant': e.merchant,
        'amount': e.amount,
        'income': e.income,
        'currency': e.currency,
        'date': e.date.toUtc().toIso8601String(),
        'created': (e.model?.createdAt ?? e.receipt!.createdAt)
            .toUtc()
            .toIso8601String(),
        'email': e.model?.originalEmailId ?? e.receipt?.originalEmailId,
        'category': e.category,
        'notes': e.notes,
      };

  static List<TransactionModel> additions(
      Iterable<Entry> existing, List<TransactionModel> incoming) {
    String signature(Entry e) {
      final data = row(e);
      return jsonEncode([
        data['created'],
        data['merchant'],
        data['amount'],
        data['currency'],
        data['income'],
        data['date']
      ]);
    }

    final seen = <String, int>{};
    final messages = <String>{};
    for (final e in existing) {
      final key = signature(e);
      seen[key] = (seen[key] ?? 0) + 1;
      final email = row(e)['email'] as String?;
      if (email != null && email.isNotEmpty) messages.add(email);
    }
    return incoming.where((t) {
      final email = t.originalEmailId;
      if (email != null && email.isNotEmpty && !messages.add(email)) {
        return false;
      }
      final key = signature(Entry.local(t, null));
      final n = seen[key] ?? 0;
      if (n == 0) return true;
      seen[key] = n - 1;
      return false;
    }).toList();
  }

  static Future<int> merge(
          Isar db, List<Entry> scans, List<TransactionModel> incoming) =>
      db.writeTxn(() async {
        final rows = await db.transactionModels.where().findAll();
        final fresh = additions([
          ...scans.where((e) => e.receipt != null),
          ...rows.map((t) => Entry.local(t, null))
        ], incoming);
        await db.transactionModels.putAll(fresh);
        return fresh.length;
      });
}
