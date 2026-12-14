import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import '../../../localization/generated/app_localizations.dart';
import '../../providers/app_state_provider.dart';
import '../../providers/ledger_provider.dart';
import '../../widgets/categories_scroller.dart';
import '../../widgets/month_book.dart';
import '../../widgets/transaction_card.dart';
import '../transactions/transactions_screen.dart';

class InsightsScreen extends ConsumerStatefulWidget {
  const InsightsScreen({super.key});
  @override
  ConsumerState<InsightsScreen> createState() => _InsightsState();
}

class _InsightsState extends ConsumerState<InsightsScreen> {
  DateTime? selection;
  String? currency;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final l = AppLocalizations.of(context)!;
    final preferred = ref.watch(appStateProvider).currencyCode;
    final range = calendarMonth(selection ?? DateTime.now());
    return Scaffold(
        appBar: AppBar(title: Text(l.insights)),
        body: ref.watch(ledgerProvider).when(
            loading: () => const Center(child: CircularProgressIndicator()),
            error: (_, __) => Center(child: Text(l.failedToLoad)),
            data: (entries) {
              final start = range.start;
              final months = [
                for (int i = -5; i <= 0; i++)
                  DateUtils.addMonthsToMonthDate(start, i)
              ];
              final rows = selectEntries(entries,
                  income: false,
                  range: DateTimeRange(start: months.first, end: range.end));
              final codes = {for (final row in rows) row.currency};
              final code = activeCurrency(codes, currency, preferred);
              final expenses = rows.where((e) => e.currency == code);
              final month = selectEntries(expenses, range: range);
              final daily = <int, double>{};
              final merchants = <String, double>{};
              final trend = {for (final m in months) m: 0.0};
              for (final e in expenses) {
                final key = DateTime(e.date.year, e.date.month);
                trend[key] = trend[key]! + e.amount;
              }
              for (final e in month) {
                daily[e.date.day] = (daily[e.date.day] ?? 0) + e.amount;
                merchants[e.merchant] = (merchants[e.merchant] ?? 0) + e.amount;
              }
              final ranked = merchants.entries.toList()
                ..sort((a, b) => b.value.compareTo(a.value));
              final peak = trend.values.reduce(math.max);
              final now = DateTime.now();
              final days =
                  DateUtils.isSameMonth(now, start) ? now.day : range.end.day;
              return Align(
                  alignment: Alignment.topCenter,
                  child: ConstrainedBox(
                      constraints: const BoxConstraints(maxWidth: 720),
                      child: ListView(
                          padding: const EdgeInsets.fromLTRB(20, 0, 20, 36),
                          children: [
                            MonthPicker(
                                range: range,
                                onChanged: (date) =>
                                    setState(() => selection = date)),
                            if (codes.length > 1)
                              CurrencyTabs(
                                  codes: codes,
                                  code: code,
                                  onSelected: (c) =>
                                      setState(() => currency = c)),
                            Text('${l.monthlySpend}  ·  $code',
                                style: theme.textTheme.labelLarge),
                            Align(
                                alignment: Alignment.centerLeft,
                                child: FittedBox(
                                    fit: BoxFit.scaleDown,
                                    child: Text(
                                        money(context, trend[start]!, code),
                                        style: theme.textTheme.displaySmall
                                            ?.copyWith(
                                                fontWeight: FontWeight.w700,
                                                letterSpacing: -1.3)))),
                            if (peak > 0) ...[
                              const SizedBox(height: 14),
                              SectionTitle(l.monthlyTrend),
                              Row(
                                  crossAxisAlignment: CrossAxisAlignment.end,
                                  children: [
                                    for (final m in months)
                                      Expanded(
                                          child: Tooltip(
                                              message: money(
                                                  context, trend[m]!, code),
                                              child: InkWell(
                                                  onTap: () => setState(
                                                      () => selection = m),
                                                  child: Padding(
                                                      padding: const EdgeInsets
                                                          .symmetric(
                                                          horizontal: 4,
                                                          vertical: 10),
                                                      child: Column(children: [
                                                        Container(
                                                            height: 4 +
                                                                72 *
                                                                    trend[m]! /
                                                                    peak,
                                                            decoration: BoxDecoration(
                                                                color: m ==
                                                                        start
                                                                    ? theme
                                                                        .colorScheme
                                                                        .primary
                                                                    : theme
                                                                        .colorScheme
                                                                        .primaryContainer,
                                                                borderRadius:
                                                                    BorderRadius
                                                                        .circular(
                                                                            7))),
                                                        const SizedBox(
                                                            height: 6),
                                                        FittedBox(
                                                            child: Text(
                                                                DateFormat.MMM(l
                                                                        .localeName)
                                                                    .format(m),
                                                                style: theme
                                                                    .textTheme
                                                                    .labelMedium)),
                                                      ])))))
                                  ]),
                            ],
                            const SizedBox(height: 22),
                            if (month.isEmpty) ...[
                              Text(l.noSpending,
                                  style: theme.textTheme.titleLarge),
                              const SizedBox(height: 16),
                              Align(
                                  child: AddEntryButton(
                                      initialDate:
                                          DateUtils.isSameMonth(now, start)
                                              ? null
                                              : range.end,
                                      currency: code))
                            ] else ...[
                              SectionTitle(l.byDay),
                              Text(
                                  '${l.avgPerDay}  ·  ${money(context, trend[start]! / days, code)}',
                                  style: theme.textTheme.bodyMedium?.copyWith(
                                      color:
                                          theme.colorScheme.onSurfaceVariant)),
                              const SizedBox(height: 14),
                              _SpendingCalendar(
                                  range: range, daily: daily, code: code),
                              CategoryBreakdown(entries: month, range: range),
                              const SizedBox(height: 24),
                              SectionTitle(l.topMerchants),
                              for (final entry in ranked.take(6))
                                ListTile(
                                    contentPadding: EdgeInsets.zero,
                                    title: Text(entry.key,
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis),
                                    trailing: Text(
                                        money(context, entry.value, code),
                                        style: theme.textTheme.titleMedium),
                                    onTap: () => Navigator.push(
                                        context,
                                        MaterialPageRoute(
                                            builder: (_) => TransactionsScreen(
                                                merchant: entry.key,
                                                income: false,
                                                range: range,
                                                currency: code)))),
                            ],
                          ])));
            }));
  }
}

class _SpendingCalendar extends StatelessWidget {
  final DateTimeRange range;
  final Map<int, double> daily;
  final String code;
  const _SpendingCalendar(
      {required this.range, required this.daily, required this.code});

  @override
  Widget build(BuildContext context) {
    final m = MaterialLocalizations.of(context);
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final offset = (range.start.weekday - m.firstDayOfWeekIndex) % 7;
    final peak = daily.values.reduce(math.max);
    Widget cell(int day) {
      if (day < 1 || day > range.end.day) return const SizedBox.shrink();
      final date = DateTime(range.start.year, range.start.month, day);
      final value = daily[day] ?? 0;
      final intensity = peak > 0 ? math.sqrt(value / peak) : 0.0;
      final fill = value == 0
          ? colors.surfaceContainer
          : Color.lerp(colors.primaryContainer, colors.primary, intensity)!;
      return Semantics(
          label: '${m.formatFullDate(date)}, ${money(context, value, code)}',
          child: Material(
              color: fill,
              borderRadius: BorderRadius.circular(9),
              clipBehavior: Clip.antiAlias,
              child: InkWell(
                  onTap: value == 0
                      ? null
                      : () => Navigator.push(
                          context,
                          MaterialPageRoute(
                              builder: (_) => TransactionsScreen(
                                  range: DateTimeRange(start: date, end: date),
                                  currency: code,
                                  income: false))),
                  child: Center(
                      child: ExcludeSemantics(
                          child: Text('$day',
                              style: theme.textTheme.labelLarge?.copyWith(
                                  color: fill.computeLuminance() > .18
                                      ? Colors.black
                                      : Colors.white)))))));
    }

    return Column(children: [
      Row(children: [
        for (int i = 0; i < 7; i++)
          Expanded(
              child: Center(
                  child: Text(m.narrowWeekdays[(m.firstDayOfWeekIndex + i) % 7],
                      style: theme.textTheme.labelSmall)))
      ]),
      const SizedBox(height: 6),
      for (int i = 1 - offset; i <= range.end.day; i += 7)
        Row(children: [
          for (int j = 0; j < 7; j++)
            Expanded(
                child: Padding(
                    padding: const EdgeInsets.all(2),
                    child: SizedBox(height: 40, child: cell(i + j))))
        ]),
    ]);
  }
}
