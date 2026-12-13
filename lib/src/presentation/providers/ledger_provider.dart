import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../data/database/app_database.dart' as db;
import '../../data/models/transaction_model.dart';
import 'data_providers.dart' as local;
import 'transactions_provider.dart' as receipts;

// Keep each record attached to its own store. Both stores allocate IDs from 1.
class Entry {
  final TransactionModel? model;
  final db.Transaction? receipt;
  final String? category;

  Entry.local(TransactionModel transaction, String? name)
      : model = transaction,
        receipt = null,
        category = name ?? transaction.category;
  Entry.scanned(db.Transaction transaction, String? name)
      : receipt = transaction,
        model = null,
        category = name;

  String get merchant => model?.merchantName ?? receipt!.merchantName;
  String? get notes => model?.notes ?? receipt?.notes;
  String get currency => model?.currency ?? receipt!.currency;
  DateTime get date => (model?.date ?? receipt!.date).toLocal();
  bool get income => model != null
      ? model!.kind == TransactionKind.income
      : receipt!.kind == 0;
  double get amount => model?.amount ?? receipt!.amount;
}

final _receiptCategories = StreamProvider.autoDispose((ref) {
  final database = ref.watch(local.appDatabaseProvider);
  return database.select(database.categories).watch();
});

final ledgerProvider = Provider.autoDispose<AsyncValue<List<Entry>>>((ref) {
  final localRows = ref.watch(local.transactionsProvider);
  final scans = ref.watch(receipts.transactionsProvider);
  final names = <int, String>{
    for (final c in ref.watch(local.categoriesProvider).valueOrNull ?? [])
      c.id: c.name
  };
  final scanNames = <int, String>{
    for (final c in ref.watch(_receiptCategories).valueOrNull ?? [])
      c.id: c.name
  };
  return localRows.when(
    loading: () => const AsyncLoading(),
    error: AsyncError.new,
    data: (rows) =>
        scans.whenData((items) => mergeEntries(rows, items, names, scanNames)),
  );
});

List<Entry> mergeEntries(
        List<TransactionModel> rows,
        List<db.Transaction> items,
        Map<int, String> names,
        Map<int, String> scanNames) =>
    [
      for (final t in rows) Entry.local(t, names[t.categoryId]),
      for (final t in items) Entry.scanned(t, scanNames[t.categoryId]),
    ]..sort((a, b) => b.date.compareTo(a.date));

enum OrderBy { date, amount, merchant }

DateTimeRange calendarMonth(DateTime day) => DateTimeRange(
      start: DateTime(day.year, day.month),
      end: DateTime(day.year, day.month + 1, 0),
    );

List<Entry> selectEntries(Iterable<Entry> entries,
    {String query = '',
    bool? income,
    DateTimeRange? range,
    OrderBy order = OrderBy.date,
    String? category,
    String? currency}) {
  final words = query.trim().toLowerCase().split(RegExp(r'\s+'));
  final results = entries.where((t) {
    if (income != null && t.income != income) return false;
    if (currency != null && currency != t.currency) return false;
    if (category != null && category != (t.category ?? '')) return false;
    if (range != null) {
      final day = DateUtils.dateOnly(t.date);
      if (day.isBefore(range.start) || day.isAfter(range.end)) return false;
    }
    if (query.trim().isEmpty) return true;
    final text = [t.merchant, t.category, t.notes, t.amount]
        .whereType<Object>()
        .join(' ')
        .toLowerCase();
    return words.every(text.contains);
  }).toList();
  if (order != OrderBy.date) {
    results.sort((a, b) {
      final rank = order == OrderBy.amount
          ? b.amount.compareTo(a.amount)
          : a.merchant.toLowerCase().compareTo(b.merchant.toLowerCase());
      return rank == 0 ? b.date.compareTo(a.date) : rank;
    });
  }
  return results;
}

class Totals {
  double income = 0;
  double expenses = 0;
  double get net => income - expenses;
  final byCategory = <String, double>{};

  static Map<String, Totals> group(Iterable<Entry> entries) {
    final groups = <String, Totals>{};
    for (final t in entries) {
      final total = groups.putIfAbsent(t.currency, Totals.new);
      if (t.income) {
        total.income += t.amount;
      } else {
        total.expenses += t.amount;
        total.byCategory.update(t.category ?? '', (v) => v + t.amount,
            ifAbsent: () => t.amount);
      }
    }
    return groups;
  }
}
