import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/errors/app_exception.dart';
import '../../core/utils/ids.dart';
import '../../core/utils/validators.dart';
import '../../models/engine_id.dart';
import '../../models/execution.dart';
import '../../providers/providers.dart';
import '../../widgets/output_console.dart';
import '../../widgets/section_card.dart';
import '../../widgets/status_pill.dart';

class TerminalView extends ConsumerStatefulWidget {
  const TerminalView({super.key});

  @override
  ConsumerState<TerminalView> createState() => _TerminalViewState();
}

class _TerminalViewState extends ConsumerState<TerminalView> {
  final _command = TextEditingController();
  EngineId _engine = EngineId.sandbox;
  String? _parseError;

  static const _samples = [
    'uname -a',
    'id',
    'ip addr',
    'df -h',
    'getprop ro.product.model',
    'ps',
  ];

  @override
  void dispose() {
    _command.dispose();
    super.dispose();
  }

  Future<void> _run() async {
    final raw = _command.text.trim();
    if (raw.isEmpty) return;
    FocusScope.of(context).unfocus();
    try {
      final parts = parseCommandLine(raw);
      setState(() => _parseError = null);
      await ref.read(executionControllerProvider.notifier).run(
            OperationRequest(
              id: newOperationId(),
              moduleId: 'terminal',
              title: 'Terminal · ${parts.first}',
              engine: _engine,
              command: parts.first,
              arguments: parts.sublist(1),
              timeoutSeconds: 120,
            ),
          );
    } on AppException catch (error) {
      setState(() => _parseError = error.message);
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final execution = ref.watch(executionControllerProvider);
    final capabilities = ref.watch(capabilitiesProvider);
    final availableEngines = capabilities.maybeWhen(
      data: (caps) {
        final engines = EngineId.values.where((id) => caps.engine(id).available).toList();
        return engines.isEmpty ? const [EngineId.sandbox] : engines;
      },
      orElse: () => const [EngineId.sandbox],
    );
    final selectedEngine = availableEngines.contains(_engine) ? _engine : availableEngines.first;

    return Column(
      children: [
        SectionCard(
          title: 'Command',
          subtitle: 'Runs as the app user. No shell, no root, no system writes outside private storage.',
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              InputDecorator(
                decoration: const InputDecoration(
                  labelText: 'Engine',
                  prefixIcon: Icon(Icons.layers_outlined),
                ),
                child: DropdownButtonHideUnderline(
                  child: DropdownButton<EngineId>(
                    isExpanded: true,
                    value: selectedEngine,
                    items: [
                      for (final engine in availableEngines)
                        DropdownMenuItem(value: engine, child: Text(engine.label)),
                    ],
                    onChanged: execution.isRunning
                        ? null
                        : (value) {
                            if (value != null) setState(() => _engine = value);
                          },
                  ),
                ),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: _command,
                enabled: !execution.isRunning,
                autocorrect: false,
                enableSuggestions: false,
                style: const TextStyle(fontFamily: 'monospace'),
                decoration: InputDecoration(
                  labelText: 'Command line',
                  hintText: 'uname -a',
                  errorText: _parseError,
                  prefixIcon: const Icon(Icons.chevron_right),
                ),
                onSubmitted: (_) => _run(),
              ),
              const SizedBox(height: 8),
              Wrap(
                spacing: 6,
                runSpacing: 6,
                children: [
                  for (final sample in _samples)
                    ActionChip(
                      label: Text(sample, style: const TextStyle(fontFamily: 'monospace', fontSize: 11)),
                      onPressed: execution.isRunning ? null : () => _command.text = sample,
                    ),
                ],
              ),
              const SizedBox(height: 12),
              Row(
                children: [
                  Expanded(
                    child: FilledButton.icon(
                      onPressed: execution.isRunning ? null : _run,
                      icon: const Icon(Icons.play_arrow),
                      label: const Text('Run'),
                    ),
                  ),
                  if (execution.isRunning) ...[
                    const SizedBox(width: 8),
                    OutlinedButton.icon(
                      onPressed: () => ref.read(executionControllerProvider.notifier).cancel(),
                      icon: const Icon(Icons.stop),
                      label: const Text('Stop'),
                    ),
                  ],
                ],
              ),
            ],
          ),
        ),
        const SizedBox(height: 16),
        SectionCard(
          title: 'Session output',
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
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              OutputConsole(
                output: execution.output,
                emptyText: 'Output appears here while the command runs.',
                maxHeight: 360,
              ),
              if (execution.error != null) ...[
                const SizedBox(height: 8),
                Text(execution.error!, style: TextStyle(color: theme.colorScheme.error)),
              ],
            ],
          ),
        ),
      ],
    );
  }
}
