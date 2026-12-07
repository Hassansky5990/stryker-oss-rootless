import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/utils/ids.dart';
import '../../models/engine_id.dart';
import '../../models/execution.dart';
import '../../providers/providers.dart';
import '../../widgets/output_console.dart';
import '../../widgets/section_card.dart';
import '../../widgets/status_pill.dart';

class WorkspaceAuditView extends ConsumerStatefulWidget {
  const WorkspaceAuditView({super.key});

  @override
  ConsumerState<WorkspaceAuditView> createState() => _WorkspaceAuditViewState();
}

class _WorkspaceAuditViewState extends ConsumerState<WorkspaceAuditView> {
  bool _busy = false;

  Future<void> _prepare() async {
    setState(() => _busy = true);
    try {
      await ref.read(engineClientProvider).prepareWorkspace();
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Workspace ready')));
    } catch (_) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Could not prepare the workspace')));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _reset() async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Reset workspace?'),
        content: const Text('This deletes every file inside the app-private workspace. It cannot be undone.'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('Cancel')),
          FilledButton(onPressed: () => Navigator.pop(context, true), child: const Text('Reset')),
        ],
      ),
    );
    if (confirmed != true) return;
    setState(() => _busy = true);
    try {
      await ref.read(engineClientProvider).resetWorkspace();
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Workspace reset')));
    } catch (_) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Could not reset the workspace')));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _runAudit() async {
    await ref.read(executionControllerProvider.notifier).run(
          OperationRequest(
            id: newOperationId(),
            moduleId: 'workspace-audit',
            title: 'Workspace audit',
            engine: EngineId.sandbox,
            command: 'du',
            arguments: const ['-sh', '.'],
            timeoutSeconds: 30,
          ),
        );
  }

  @override
  Widget build(BuildContext context) {
    final execution = ref.watch(executionControllerProvider);
    return Column(
      children: [
        SectionCard(
          title: 'Private workspace',
          subtitle: 'App-private storage only. No shared storage or system paths are touched.',
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  Expanded(
                    child: OutlinedButton.icon(
                      onPressed: _busy ? null : _prepare,
                      icon: const Icon(Icons.create_new_folder_outlined),
                      label: const Text('Prepare'),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: OutlinedButton.icon(
                      onPressed: _busy ? null : _reset,
                      icon: const Icon(Icons.delete_outline),
                      label: const Text('Reset'),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              FilledButton.icon(
                onPressed: _busy || execution.isRunning ? null : _runAudit,
                icon: const Icon(Icons.assessment_outlined),
                label: const Text('Run disk usage audit'),
              ),
            ],
          ),
        ),
        const SizedBox(height: 16),
        SectionCard(
          title: 'Output',
          trailing: StatusPill(
            label: execution.status.name.toUpperCase(),
            tone: switch (execution.status) {
              ExecutionStatus.completed => StatusTone.success,
              ExecutionStatus.failed => StatusTone.danger,
              ExecutionStatus.running => StatusTone.info,
              _ => StatusTone.neutral,
            },
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              OutputConsole(output: execution.output, emptyText: 'Run an audit to see disk usage.'),
              if (execution.error != null) ...[
                const SizedBox(height: 8),
                Text(execution.error!, style: TextStyle(color: Theme.of(context).colorScheme.error)),
                const SizedBox(height: 4),
                Text(
                  'Sandbox commands need the Android platform bridge. On other platforms this module is unavailable.',
                  style: Theme.of(context).textTheme.bodySmall?.copyWith(
                        color: Theme.of(context).colorScheme.onSurfaceVariant,
                      ),
                ),
              ],
            ],
          ),
        ),
      ],
    );
  }
}
