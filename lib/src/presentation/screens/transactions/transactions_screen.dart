import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import '../../../localization/generated/app_localizations.dart';
import '../../providers/ledger_provider.dart';
import '../../widgets/transaction_card.dart';
import '../../widgets/spending_summary_card.dart';
import 'add_transaction_sheet.dart';

class TransactionsScreen extends ConsumerStatefulWidget {
  final DateTimeRange? range;
  final String? category;
  final bool? income;
  final String? merchant;
  final String? currency;
  const TransactionsScreen(
      {super.key,
      this.range,
      this.category,
      this.currency,
      this.income,
      this.merchant});

  @override
  ConsumerState<TransactionsScreen> createState() => _TransactionsScreenState();
}

class _TransactionsScreenState extends ConsumerState<TransactionsScreen> {
  late DateTimeRange? range = widget.range;
  late String? category = widget.category;
  late String? currency = widget.currency;
  late bool? income = widget.category == null ? widget.income : false;
  late String? merchant = widget.merchant;
  OrderBy order = OrderBy.date;
  final search = TextEditingController();
  bool searching = false;

  @override
  void dispose() {
    search.dispose();
    super.dispose();
  }

  void clear() => setState(() {
        search.clear();
        searching = false;
        category = null;
        merchant = null;
        currency = null;
        range = null;
        income = null;
        order = OrderBy.date;
      });

  Future<void> pickRange() async {
    final result = await showDateRangePicker(
        context: context,
        initialDateRange: range,
        firstDate: DateTime(1900),
        lastDate: DateTime(2200));
    if (mounted && result != null) setState(() => range = result);
  }

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context)!;
    final m = MaterialLocalizations.of(context);
    final theme = Theme.of(context);
    final data = ref.watch(ledgerProvider);
    final dates = range;
    final month = calendarMonth(DateTime.now());
    final labels = {
      OrderBy.date: l.date,
      OrderBy.amount: l.amount,
      OrderBy.merchant: l.merchant
    };
    final dirty = merchant != null ||
        dates != null ||
        category != null ||
        currency != null ||
        income != null ||
        search.text.isNotEmpty ||
        order != OrderBy.date;
    return Scaffold(
      appBar: AppBar(
        title: searching
            ? TextField(
                controller: search,
                autofocus: true,
                decoration: InputDecoration(
                    hintText: l.ledgerSearch,
                    border: InputBorder.none,
                    filled: false),
                onChanged: (_) => setState(() {}))
            : Text(l.activityLabel),
        actions: [
          IconButton(
              tooltip: searching ? l.closeSearch : l.search,
              icon: Icon(searching ? Icons.close : Icons.search),
              onPressed: () => setState(() {
                    searching = !searching;
                    search.clear();
                  })),
          if (!searching)
            IconButton(
                tooltip: l.addEntry,
                icon: const Icon(Icons.add_rounded),
                onPressed: () => showModalBottomSheet<void>(
                    context: context,
                    useRootNavigator: true,
                    isScrollControlled: true,
                    useSafeArea: true,
                    builder: (_) => AddTransactionSheet(currency: currency))),
          PopupMenuButton<OrderBy>(
              tooltip: l.filterAndSort,
              icon: const Icon(Icons.sort),
              initialValue: order,
              onSelected: (value) => setState(() => order = value),
              itemBuilder: (_) => [
                    for (final key in labels.keys)
                      CheckedPopupMenuItem(
                          value: key,
                          checked: order == key,
                          child: Text(labels[key]!))
                  ]),
        ],
      ),
      body: data.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (_, __) => Center(child: Text(l.failedToLoad)),
        data: (entries) {
          if (entries.isEmpty) {
            return Center(
                child: Column(mainAxisSize: MainAxisSize.min, children: [
              Text(l.noTransactionsYet),
              const SizedBox(height: 12),
              const AddEntryButton()
            ]));
          }
          final results = selectEntries(
              merchant == null
                  ? entries
                  : entries.where((e) => e.merchant == merchant),
              query: search.text,
              income: income,
              range: dates,
              category: category,
              currency: currency,
              order: order);
          return CustomScrollView(
              keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
              slivers: [
                SliverPadding(
                    padding: const EdgeInsets.symmetric(horizontal: 16),
                    sliver: SliverToBoxAdapter(
                        child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        SingleChildScrollView(
                            scrollDirection: Axis.horizontal,
                            child: Row(spacing: 8, children: [
                              if (dirty)
                                IconButton(
                                    tooltip: l.clearFilters,
                                    onPressed: clear,
                                    icon: const Icon(
                                        Icons.filter_alt_off_outlined)),
                              if (merchant != null)
                                InputChip(
                                    label: Text(merchant!),
                                    onDeleted: () =>
                                        setState(() => merchant = null)),
                              if (category != null)
                                InputChip(
                                    label: Text(category!.isEmpty
                                        ? l.other
                                        : category!),
                                    onDeleted: () =>
                                        setState(() => category = null)),
                              if (currency != null)
                                InputChip(
                                    label: Text(currency!),
                                    onDeleted: () =>
                                        setState(() => currency = null)),
                              if (dates != null && dates != month)
                                InputChip(
                                    label: Text(
                                        '${m.formatCompactDate(dates.start)} – ${m.formatCompactDate(dates.end)}'),
                                    onPressed: pickRange,
                                    onDeleted: () =>
                                        setState(() => range = null)),
                              FilterChip(
                                  label: Text(m.formatMonthYear(month.start)),
                                  selected: dates == month,
                                  onSelected: (on) => setState(
                                      () => range = on ? month : null)),
                              IconButton(
                                  tooltip: m.dateRangePickerHelpText,
                                  icon: const Icon(Icons.date_range_outlined),
                                  onPressed: pickRange),
                            ])),
                        const SizedBox(height: 8),
                        SegmentedButton<bool?>(
                            showSelectedIcon: false,
                            segments: [
                              ButtonSegment(value: null, label: Text(l.all)),
                              ButtonSegment(
                                  value: false, label: Text(l.expenses)),
                              ButtonSegment(value: true, label: Text(l.income))
                            ],
                            selected: {income},
                            onSelectionChanged: (v) =>
                                setState(() => income = v.single)),
                        const SizedBox(height: 16),
                        if (results.isNotEmpty)
                          SpendingSummaryCard(entries: results),
                        if (order != OrderBy.date)
                          Text(l.sortFilter(labels[order]!),
                              style: theme.textTheme.labelLarge),
                      ],
                    ))),
                if (results.isEmpty)
                  SliverFillRemaining(
                      hasScrollBody: false,
                      child: Center(
                          child: Column(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                            Text(l.noMatches),
                            TextButton(
                                onPressed: clear, child: Text(l.clearFilters))
                          ]))),
                SliverPadding(
                    padding: const EdgeInsets.fromLTRB(18, 0, 18, 32),
                    sliver: SliverList.builder(
                        itemCount: results.length,
                        itemBuilder: (context, index) {
                          final entry = results[index];
                          final row = TransactionCard(
                              entry: entry, showDate: order != OrderBy.date);
                          if (order != OrderBy.date ||
                              index > 0 &&
                                  DateUtils.isSameDay(
                                      results[index - 1].date, entry.date)) {
                            return row;
                          }
                          final now = DateTime.now();
                          final label = DateUtils.isSameDay(now, entry.date)
                              ? l.today
                              : DateUtils.isSameDay(
                                      DateUtils.addDaysToDate(now, -1),
                                      entry.date)
                                  ? l.yesterday
                                  : DateFormat.yMMMd(l.localeName)
                                      .format(entry.date);
                          return Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Padding(
                                    padding:
                                        const EdgeInsets.fromLTRB(8, 18, 8, 4),
                                    child: Text(label,
                                        style: theme.textTheme.labelLarge
                                            ?.copyWith(
                                                color: theme
                                                    .colorScheme.primary))),
                                row,
                              ]);
                        })),
              ]);
        },
      ),
    );
  }
}
