import 'package:flutter/material.dart';
import '../../localization/generated/app_localizations.dart';
import '../providers/ledger_provider.dart';
import 'pilot_art.dart';
import 'transaction_card.dart';

String activeCurrency(Set<String> codes, String? selection, String preferred) {
  if (codes.contains(selection)) return selection!;
  return codes.isEmpty || codes.contains(preferred) ? preferred : codes.first;
}

class CurrencyTabs extends StatelessWidget {
  final Set<String> codes;
  final String code;
  final ValueChanged<String> onSelected;
  const CurrencyTabs(
      {super.key,
      required this.codes,
      required this.code,
      required this.onSelected});
  @override
  Widget build(BuildContext context) => Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Wrap(spacing: 8, children: [
        for (final c in codes)
          ChoiceChip(
              label: Text(c),
              selected: c == code,
              onSelected: (_) => onSelected(c)),
      ]));
}

class MonthPicker extends StatelessWidget {
  final DateTimeRange range;
  final ValueChanged<DateTime?> onChanged;
  const MonthPicker({super.key, required this.range, required this.onChanged});

  @override
  Widget build(BuildContext context) {
    final date = range.start;
    final l = AppLocalizations.of(context)!;
    final current = calendarMonth(DateTime.now());
    return Padding(
        padding: const EdgeInsets.only(bottom: 8),
        child: Row(children: [
          Expanded(
              child: Text(
                  MaterialLocalizations.of(context).formatMonthYear(date),
                  style: Theme.of(context).textTheme.titleMedium)),
          if (range != current)
            IconButton(
                tooltip: l.thisMonth,
                icon: const Icon(Icons.today_outlined),
                onPressed: () => onChanged(null)),
          IconButton(
              tooltip: l.lastMonth,
              icon: const Icon(Icons.chevron_left_rounded),
              onPressed: date.year <= 2000 && date.month == 1
                  ? null
                  : () => onChanged(DateUtils.addMonthsToMonthDate(date, -1))),
          IconButton(
              tooltip: l.nextMonth,
              icon: const Icon(Icons.chevron_right_rounded),
              onPressed: date.year >= 2100 && date.month == 12
                  ? null
                  : () => onChanged(DateUtils.addMonthsToMonthDate(date, 1))),
        ]));
  }
}

class SectionTitle extends StatelessWidget {
  final String title;
  final VoidCallback? onTap;
  const SectionTitle(this.title, {super.key, this.onTap});
  @override
  Widget build(BuildContext context) => Row(children: [
        Expanded(
            child: Text(title,
                style: Theme.of(context).textTheme.titleMedium?.copyWith(
                    fontSize: 18,
                    fontWeight: FontWeight.w700,
                    letterSpacing: -.45))),
        if (onTap != null)
          TextButton(
              onPressed: onTap,
              child: Text(AppLocalizations.of(context)!.viewAll)),
      ]);
}

class MonthlyStatement extends StatelessWidget {
  final Totals total;
  final String code;
  final void Function([bool?]) onTap;
  const MonthlyStatement(
      {super.key,
      required this.total,
      required this.code,
      required this.onTap});

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context)!;
    final theme = Theme.of(context);
    return Material(
        color: pine,
        borderRadius: BorderRadius.circular(24),
        clipBehavior: Clip.antiAlias,
        child:
            Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          InkWell(
              onTap: () => onTap(),
              child: Padding(
                  padding: const EdgeInsets.fromLTRB(22, 22, 22, 18),
                  child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(children: [
                          Expanded(
                              child: Text('${l.monthlyNet}  ·  $code',
                                  style: theme.textTheme.titleSmall?.copyWith(
                                      color: const Color(0xffc7dfd4)))),
                          const Icon(Icons.arrow_outward_rounded,
                              color: citron, size: 20),
                        ]),
                        const SizedBox(height: 4),
                        FittedBox(
                            fit: BoxFit.scaleDown,
                            child: Text(money(context, total.net, code),
                                style: theme.textTheme.displayMedium?.copyWith(
                                    fontWeight: FontWeight.w600,
                                    fontSize: 46,
                                    letterSpacing: -1.9,
                                    color: Colors.white,
                                    fontFeatures: const [
                                      FontFeature.tabularFigures()
                                    ]))),
                      ]))),
          CustomPaint(
              size: const Size(double.infinity, 18),
              painter: _Perforation(theme.scaffoldBackgroundColor)),
          IntrinsicHeight(
              child: Row(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                for (final income in [true, false])
                  Expanded(
                      child: InkWell(
                          onTap: () => onTap(income),
                          child: Padding(
                              padding:
                                  const EdgeInsets.fromLTRB(20, 10, 12, 22),
                              child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Row(children: [
                                      Icon(
                                          income
                                              ? Icons.south_west_rounded
                                              : Icons.north_east_rounded,
                                          size: 17,
                                          color: income ? citron : apricot),
                                      const SizedBox(width: 5),
                                      Expanded(
                                          child: Text(
                                              income ? l.income : l.expenses,
                                              style: theme.textTheme.labelLarge
                                                  ?.copyWith(
                                                      color: Colors.white))),
                                    ]),
                                    const SizedBox(height: 5),
                                    FittedBox(
                                        fit: BoxFit.scaleDown,
                                        child: Text(
                                            money(
                                                context,
                                                income
                                                    ? total.income
                                                    : total.expenses,
                                                code),
                                            style: theme.textTheme.titleLarge
                                                ?.copyWith(
                                                    fontSize: 20,
                                                    color: income
                                                        ? citron
                                                        : apricot))),
                                  ])))),
              ])),
        ]));
  }
}

class _Perforation extends CustomPainter {
  final Color paper;
  _Perforation(this.paper);
  @override
  void paint(Canvas canvas, Size size) {
    final brush = Paint()..color = paper;
    for (final x in [0.0, size.width]) {
      canvas.drawCircle(Offset(x, 9), 9, brush);
    }
    brush.color = const Color(0x55ffffff);
    for (double x = 18; x < size.width - 18; x += 8) {
      canvas.drawLine(Offset(x, 9), Offset(x + 4, 9), brush);
    }
  }

  @override
  bool shouldRepaint(_Perforation oldDelegate) => paper != oldDelegate.paper;
}
