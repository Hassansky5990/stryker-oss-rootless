import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../core/utils/formatters.dart';
import '../models/execution.dart';
import '../providers/providers.dart';
import '../widgets/empty_state.dart';
import '../widgets/output_console.dart';
import '../widgets/section_card.dart';
import '../widgets/status_pill.dart';

class HistoryScreen extends ConsumerWidget {
  const HistoryScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final history = ref.watch(historyProvider);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 8),
          child: Row(
            children: [
              Expanded(
                child: Text('History', style: theme.textTheme.headlineSmall?.copyWith(fontWeight: FontWeight.w800)),
              ),
              if (history.isNotEmpty)
                TextButton(
                  onPressed: () async {
                    final confirmed = await showDialog<bool>(
                      context: context,
                      builder: (context) => AlertDialog(
                        title: const Text('Clear history?'),
                        content: const Text('All saved operation results will be deleted.'),
                        actions: [
                          TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('Cancel')),
                          FilledButton(onPressed: () => Navigator.pop(context, true), child: const Text('Clear')),
                        ],
                      ),
                    );
                    if (confirmed == true) {
                      if (!context.mounted) return;
                      await ref.read(historyProvider.notifier).clear();
                    }
                  },
                  child: const Text('Clear'),
                ),
            ],
          ),
        ),
        Expanded(
          child: history.isEmpty
              ? const EmptyState(
                  icon: Icons.history,
                  title: 'No saved operations',
                  message: 'Results from modules and the terminal are stored here when history is enabled.',
                )
              : ListView.separated(
                  padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
                  itemCount: history.length,
                  separatorBuilder: (_, __) => const SizedBox(height: 10),
                  itemBuilder: (context, index) => _HistoryCard(record: history[index]),
                ),
        ),
      ],
    );
  }
}

class _HistoryCard extends StatelessWidget {
  const _HistoryCard({required this.record});

  final ExecutionRecord record;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return SectionCard(
      padding: EdgeInsets.zero,
      child: Theme(
        data: theme.copyWith(dividerColor: Colors.transparent),
        child: ExpansionTile(
          shape: const Border(),
          collapsedShape: const Border(),
          leading: Icon(
            record.succeeded ? Icons.check_circle_outline : Icons.error_outline,
            color: record.succeeded ? theme.colorScheme.primary : theme.colorScheme.error,
          ),
          title: Text(record.title, maxLines: 1, overflow: TextOverflow.ellipsis),
          subtitle: Text(
            '${record.engine.label} · ${formatTimestamp(record.startedAt)} · ${formatDuration(record.durationMs)}',
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: theme.textTheme.bodySmall,
          ),
          trailing: StatusPill(
            label: record.status.name.toUpperCase(),
            tone: record.succeeded
                ? StatusTone.success
                : record.status == ExecutionStatus.failed
                    ? StatusTone.danger
                    : StatusTone.neutral,
          ),
          childrenPadding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
          expandedCrossAxisAlignment: CrossAxisAlignment.start,
          children: [
            if (record.target.isNotEmpty)
              Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child: Text('Target: ${record.target}', style: theme.textTheme.bodySmall),
              ),
            OutputConsole(output: record.output, emptyText: 'This operation produced no output.', maxHeight: 260),
          ],
        ),
      ),
    );
  }
}
