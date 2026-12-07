import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../models/module_definition.dart';
import '../providers/providers.dart';
import '../widgets/async_view.dart';
import '../widgets/empty_state.dart';
import '../widgets/module_icon.dart';
import 'modules/device_audit_view.dart';
import 'modules/host_discovery_view.dart';
import 'modules/port_scan_view.dart';
import 'modules/remote_sensor_view.dart';
import 'modules/terminal_view.dart';
import 'modules/web_inspect_view.dart';
import 'modules/workspace_audit_view.dart';

class ModuleScreen extends ConsumerWidget {
  const ModuleScreen({super.key, required this.moduleId});

  final String moduleId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final modules = ref.watch(modulesProvider);
    return Scaffold(
      appBar: AppBar(title: const Text('Module')),
      body: AsyncView<List<ModuleDefinition>>(
        value: modules,
        builder: (all) {
          final matches = all.where((module) => module.id == moduleId);
          if (matches.isEmpty) {
            return const EmptyState(
              icon: Icons.extension_off,
              title: 'Module not found',
              message: 'This module does not exist in the catalog.',
            );
          }
          final module = matches.first;
          return ListView(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
            children: [
              Row(
                children: [
                  Container(
                    width: 52,
                    height: 52,
                    decoration: BoxDecoration(
                      color: theme.colorScheme.primaryContainer,
                      borderRadius: BorderRadius.circular(14),
                    ),
                    child: Icon(moduleIcon(module.kind), color: theme.colorScheme.onPrimaryContainer, size: 28),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(module.title, style: theme.textTheme.titleLarge?.copyWith(fontWeight: FontWeight.w800)),
                        const SizedBox(height: 2),
                        Text(
                          module.description,
                          style: theme.textTheme.bodySmall?.copyWith(color: theme.colorScheme.onSurfaceVariant),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 16),
              switch (module.kind) {
                ModuleKind.deviceAudit => const DeviceAuditView(),
                ModuleKind.hostDiscovery => const HostDiscoveryView(),
                ModuleKind.portScan => const PortScanView(),
                ModuleKind.webInspect => const WebInspectView(),
                ModuleKind.workspaceAudit => const WorkspaceAuditView(),
                ModuleKind.terminal => const TerminalView(),
                ModuleKind.remoteSensor => const RemoteSensorView(),
              },
            ],
          );
        },
      ),
    );
  }
}
