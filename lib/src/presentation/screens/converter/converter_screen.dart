import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../core/parse_amount.dart';
import '../../../localization/generated/app_localizations.dart';
import '../../providers/app_state_provider.dart';
import '../../providers/currency_provider.dart';
import '../../providers/privacy_provider.dart';
import '../../widgets/choice_field.dart';
import '../../widgets/transaction_card.dart';

class CurrencyConverterScreen extends ConsumerStatefulWidget {
  const CurrencyConverterScreen({super.key});
  @override
  ConsumerState<CurrencyConverterScreen> createState() => _ConverterState();
}

class _ConverterState extends ConsumerState<CurrencyConverterScreen> {
  late String from = ref.read(appStateProvider).currencyCode;
  late String to = from == 'EUR' ? 'USD' : 'EUR';
  String input = '1';
  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context)!;
    final theme = Theme.of(context);
    return Scaffold(
        appBar: AppBar(title: Text(l.currencyConverter)),
        body: ref.watch(isLocalOnlyModeProvider)
            ? Center(child: Text(l.localOnlyMode))
            : ref.watch(exchangeRatesProvider).when(
                loading: () => const Center(child: CircularProgressIndicator()),
                error: (_, __) => Center(
                    child: FilledButton(
                        onPressed: () => ref.invalidate(exchangeRatesProvider),
                        child: Text(l.tryAgain))),
                data: (rates) {
                  final options = {
                    for (final code in rates.keys)
                      if (rates[code] is num && rates[code] > 0) code: code
                  };
                  if (!options.containsKey(from) || !options.containsKey(to)) {
                    return Center(child: Text(l.failedToLoad));
                  }
                  final amount = parseAmount(input);
                  final rate = (rates[to] as num) / (rates[from] as num);
                  return ListView(padding: const EdgeInsets.all(20), children: [
                    TextFormField(
                        initialValue: input,
                        decoration: InputDecoration(labelText: l.amount),
                        style: theme.textTheme.headlineSmall,
                        keyboardType: const TextInputType.numberWithOptions(
                            decimal: true),
                        onChanged: (v) => setState(() => input = v)),
                    const SizedBox(height: 18),
                    Row(children: [
                      Expanded(
                          child: ChoiceField(
                              label: 'From',
                              compact: true,
                              value: from,
                              options: options,
                              description: currencyDescription,
                              onChanged: (v) => setState(() => from = v))),
                      IconButton(
                          icon: const Icon(Icons.swap_horiz_rounded),
                          tooltip: 'Swap currencies',
                          onPressed: () => setState(() {
                                final previous = from;
                                from = to;
                                to = previous;
                              })),
                      Expanded(
                          child: ChoiceField(
                              label: 'To',
                              compact: true,
                              value: to,
                              options: options,
                              description: currencyDescription,
                              onChanged: (v) => setState(() => to = v))),
                    ]),
                    const SizedBox(height: 28),
                    Text('1 $from = ${rate.toStringAsFixed(4)} $to',
                        style: theme.textTheme.labelLarge),
                    Text(
                        amount == null
                            ? l.invalidAmount
                            : money(context, amount * rate, to),
                        style: theme.textTheme.headlineLarge),
                  ]);
                }));
  }
}
