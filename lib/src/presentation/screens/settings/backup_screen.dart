import '../../widgets/exchange_card.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:pennypilot/src/presentation/providers/backup_provider.dart';

class BackupScreen extends ConsumerStatefulWidget {
  const BackupScreen({super.key});

  @override
  ConsumerState<BackupScreen> createState() => _BackupScreenState();
}

class _BackupScreenState extends ConsumerState<BackupScreen> {
  bool _isProcessing = false;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Backups'),
      ),
      body: ListView(
        padding: const EdgeInsets.all(16.0),
        children: [
          const ExchangeCard(),
          Card(
            child: ListTile(
              leading: _isProcessing
                  ? const SizedBox(
                      width: 24,
                      height: 24,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    )
                  : const Icon(Icons.table_chart),
              title: const Text('Export to CSV'),
              subtitle: const Text('Save your transactions to a CSV file.'),
              enabled: !_isProcessing,
              onTap: _isProcessing
                  ? null
                  : () async {
                      if (!mounted) return;
                      setState(() => _isProcessing = true);
                      try {
                        await ref.read(backupServiceProvider).exportToCsv();
                        if (!context.mounted) return;
                        ScaffoldMessenger.of(context).showSnackBar(
                          const SnackBar(
                            content: Text('CSV exported successfully'),
                          ),
                        );
                      } catch (e) {
                        debugPrint('Export failed: $e');
                        if (!context.mounted) return;
                        ScaffoldMessenger.of(context).showSnackBar(
                          const SnackBar(
                              content:
                                  Text('Could not export your transactions.')),
                        );
                      } finally {
                        if (mounted) {
                          setState(() => _isProcessing = false);
                        }
                      }
                    },
            ),
          ),
        ],
      ),
    );
  }
}
