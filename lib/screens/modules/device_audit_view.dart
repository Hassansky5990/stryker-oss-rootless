import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/utils/formatters.dart';
import '../../models/engine_id.dart';
import '../../providers/providers.dart';
import '../../widgets/async_view.dart';
import '../../widgets/info_row.dart';
import '../../widgets/section_card.dart';
import '../../widgets/status_pill.dart';

class DeviceAuditView extends ConsumerWidget {
  const DeviceAuditView({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final capabilities = ref.watch(capabilitiesProvider);
    return Column(
      children: [
        SectionCard(
          title: 'Device information',
          trailing: IconButton(
            tooltip: 'Refresh',
            onPressed: () => ref.invalidate(capabilitiesProvider),
            icon: const Icon(Icons.refresh),
          ),
          child: AsyncView(
            value: capabilities,
            builder: (caps) => Column(
              children: [
                InfoRow(label: 'Manufacturer', value: caps.manufacturer),
                InfoRow(label: 'Model', value: caps.deviceModel),
                InfoRow(label: 'Android', value: caps.androidVersion),
                InfoRow(label: 'SDK', value: '${caps.sdkInt}'),
                InfoRow(label: 'ABI', value: caps.abi),
                InfoRow(label: 'Free storage', value: formatBytes(caps.freeBytes)),
                InfoRow(label: 'Total storage', value: formatBytes(caps.totalBytes)),
                InfoRow(label: 'Workspace', value: caps.workspacePath, monospace: true, isLast: true),
              ],
            ),
          ),
        ),
        const SizedBox(height: 16),
        SectionCard(
          title: 'Runtime engines',
          subtitle: 'The app never requests root. Extra engines activate only when you add their files.',
          child: AsyncView(
            value: capabilities,
            builder: (caps) => Column(
              children: [
                for (final id in EngineId.values)
                  Padding(
                    padding: EdgeInsets.only(bottom: id == EngineId.values.last ? 0 : 12),
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                caps.engine(id).name,
                                style: Theme.of(context).textTheme.bodyMedium?.copyWith(fontWeight: FontWeight.w600),
                              ),
                              const SizedBox(height: 2),
                              Text(
                                caps.engine(id).detail.isEmpty ? caps.engine(id).status : caps.engine(id).detail,
                                style: Theme.of(context).textTheme.bodySmall?.copyWith(
                                      color: Theme.of(context).colorScheme.onSurfaceVariant,
                                    ),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(width: 8),
                        StatusPill(
                          label: caps.engine(id).available ? 'READY' : 'OPTIONAL',
                          tone: caps.engine(id).available ? StatusTone.success : StatusTone.neutral,
                        ),
                      ],
                    ),
                  ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 16),
        const SectionCard(
          title: 'Why rootless?',
          child: Text(
            'Rootless mode keeps the app inside the Android sandbox. Network scans use normal app sockets, '
            'and the terminal only runs allowlisted system binaries or files you placed in the private workspace. '
            'Low-level radio features such as monitor mode, packet injection and USB HID are intentionally not included.',
          ),
        ),
      ],
    );
  }
}
