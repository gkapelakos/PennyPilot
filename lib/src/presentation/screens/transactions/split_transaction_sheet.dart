import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:pennypilot/src/data/models/transaction_model.dart';
import 'package:pennypilot/src/data/models/budget_model.dart';
import 'package:pennypilot/src/presentation/providers/budget_provider.dart';
import '../../../core/parse_amount.dart';
import 'package:intl/intl.dart';

class SplitTransactionSheet extends ConsumerStatefulWidget {
  final TransactionModel transaction;

  const SplitTransactionSheet({super.key, required this.transaction});

  @override
  ConsumerState<SplitTransactionSheet> createState() =>
      _SplitTransactionSheetState();
}

class _SplitTransactionSheetState extends ConsumerState<SplitTransactionSheet> {
  final List<TextEditingController> _participantControllers = [
    TextEditingController()
  ];
  final List<TextEditingController> _amountControllers = [
    TextEditingController()
  ];

  @override
  void initState() {
    super.initState();
    if (widget.transaction.hasSplits) {
      _loadSplits();
    }
    _participantControllers[0].text = 'Personal';
    _amountControllers[0].text = widget.transaction.amount.toString();
  }

  bool loading = false;
  Future<void> _loadSplits() async {
    loading = true;
    try {
      final splits = await ref
          .read(budgetServiceProvider)
          .getSplits(widget.transaction.id);
      if (!mounted) return;
      for (var i = 0; i < splits.length; i++) {
        if (i > 0) _addSplit();
        _participantControllers[i].text = splits[i].participant;
        _amountControllers[i].text = splits[i].amount.toString();
      }
      setState(() => loading = false);
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(content: Text('Could not load splits.')));
        Navigator.pop(context);
      }
    }
  }

  @override
  void dispose() {
    for (var c in _participantControllers) {
      c.dispose();
    }
    for (var c in _amountControllers) {
      c.dispose();
    }
    super.dispose();
  }

  void _addSplit() {
    setState(() {
      _participantControllers.add(TextEditingController());
      _amountControllers.add(TextEditingController());
    });
  }

  void _removeSplit(int index) {
    setState(() {
      _participantControllers[index].dispose();
      _amountControllers[index].dispose();
      _participantControllers.removeAt(index);
      _amountControllers.removeAt(index);
    });
  }

  Future<void> _saveSplits() async {
    final List<SpendingSplitModel> splits = [];
    double totalSplit = 0;

    for (int i = 0; i < _participantControllers.length; i++) {
      final name = _participantControllers[i].text.trim();
      final amountStr = _amountControllers[i].text.trim();
      final amount = parseAmount(amountStr);
      if (amount == null || name.isEmpty) {
        ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
            content: Text(
                'Enter a participant and positive amount for each share.')));
        return;
      }

      splits.add(SpendingSplitModel()
        ..participant = name
        ..amount = amount
        ..transactionId = widget.transaction.id
        ..createdAt = DateTime.now());
      totalSplit += amount;
    }

    if (totalSplit > widget.transaction.amount + 0.000001) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
            content: Text('Split total cannot exceed transaction amount')),
      );
      return;
    }

    await ref
        .read(budgetServiceProvider)
        .createSplit(widget.transaction.id, splits);

    if (mounted) {
      widget.transaction.hasSplits = true;
      Navigator.pop(context, true);
    }
  }

  @override
  Widget build(BuildContext context) {
    if (loading) {
      return const SizedBox(
          height: 150, child: Center(child: CircularProgressIndicator()));
    }
    return Padding(
      padding: EdgeInsets.only(
        bottom: MediaQuery.of(context).viewInsets.bottom,
        left: 16,
        right: 16,
        top: 16,
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                'Split Transaction',
                style: Theme.of(context).textTheme.headlineSmall,
              ),
              IconButton(
                onPressed: () => Navigator.pop(context),
                icon: const Icon(Icons.close),
              ),
            ],
          ),
          const SizedBox(height: 16),
          Builder(
            builder: (context) {
              final appCurrency = widget.transaction.currency;
              final currencyFormat = NumberFormat.currency(name: appCurrency);
              return Text(
                'Total: ${currencyFormat.format(widget.transaction.amount)}',
                style: Theme.of(context)
                    .textTheme
                    .titleMedium
                    ?.copyWith(fontWeight: FontWeight.bold),
              );
            },
          ),
          const SizedBox(height: 16),
          Flexible(
            child: ListView.builder(
              shrinkWrap: true,
              itemCount: _participantControllers.length,
              itemBuilder: (context, index) {
                return Padding(
                  padding: const EdgeInsets.only(bottom: 8.0),
                  child: Row(
                    children: [
                      Expanded(
                        flex: 3,
                        child: TextField(
                          controller: _participantControllers[index],
                          decoration: const InputDecoration(
                            labelText: 'Participant',
                            border: OutlineInputBorder(),
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        flex: 2,
                        child: TextField(
                          controller: _amountControllers[index],
                          keyboardType: const TextInputType.numberWithOptions(
                              decimal: true),
                          decoration: InputDecoration(
                            labelText: 'Amount',
                            border: const OutlineInputBorder(),
                            prefixText: NumberFormat.simpleCurrency(
                                    name: widget.transaction.currency)
                                .currencySymbol,
                          ),
                        ),
                      ),
                      if (index > 0)
                        IconButton(
                          onPressed: () => _removeSplit(index),
                          icon: const Icon(Icons.delete_outline),
                        ),
                    ],
                  ),
                );
              },
            ),
          ),
          const SizedBox(height: 16),
          TextButton.icon(
            onPressed: _addSplit,
            icon: const Icon(Icons.add),
            label: const Text('Add Participant'),
          ),
          const SizedBox(height: 24),
          SizedBox(
            width: double.infinity,
            child: FilledButton(
              onPressed: _saveSplits,
              child: const Text('Confirm Splits'),
            ),
          ),
          const SizedBox(height: 16),
        ],
      ),
    );
  }
}
