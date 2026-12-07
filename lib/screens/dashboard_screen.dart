import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../core/utils/formatters.dart';
import '../models/engine_capability.dart';
import '../models/engine_id.dart';
import '../providers/providers.dart';
import '../widgets/empty_state.dart';
import '../widgets/section_card.dart';
import '../widgets/status_pill.dart';

class DashboardScreen extends ConsumerWidget {
  const DashboardScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final capabilities = ref.watch(capabilitiesProvider);
    final history = ref.watch(historyProvider);
    final theme = Theme.of(context);

    return RefreshIndicator(
      onRefresh: () async {
        ref.invalidate(capabilitiesProvider);
        await ref.read(capabilitiesProvider.future);
      },
      child: ListView(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  'Dashboard',
                  style: theme.textTheme.headlineSmall?.copyWith(fontWeight: FontWeight.w800),
                ),
              ),
              const StatusPill(label: 'ROOTLESS', tone: StatusTone.success, icon: Icons.verified_user_outlined),
            ],
          ),
          const SizedBox(height: 16),
          capabilities.when(
            data: (caps) => _DeviceHero(capabilities: caps),
            loading: () => const _LoadingHero(),
            error: (error, _) => SectionCard(
              title: 'Device bridge unavailable',
              child: Text(
                'The Android platform bridge could not be reached. $error',
                style: theme.textTheme.bodySmall,
              ),
            ),
          ),
          const SizedBox(height: 16),
          const _QuickActions(),
          const SizedBox(height: 16),
          capabilities.maybeWhen(
            data: (caps) => SectionCard(
              title: 'Engines',
              subtitle: 'Each engine runs as the normal app user. Extra engines need user-provided files.',
              child: Column(
                children: [
                  for (final id in EngineId.values)
                    _EngineRow(capability: caps.engine(id), isLast: id == EngineId.values.last),
                ],
              ),
            ),
            orElse: () => const SizedBox.shrink(),
          ),
          const SizedBox(height: 16),
          SectionCard(
            title: 'Recent activity',
            trailing: TextButton(
              onPressed: history.isEmpty ? null : () => context.go('/history'),
              child: const Text('View all'),
            ),
            child: history.isEmpty
                ? const EmptyState(
                    icon: Icons.history_toggle_off,
                    title: 'Nothing here yet',
                    message: 'Run a module or a terminal command and its results will appear here.',
                  )
                : Column(
                    children: [
                      for (final record in history.take(3))
                        ListTile(
                          contentPadding: EdgeInsets.zero,
                          leading: Icon(
                            record.succeeded ? Icons.check_circle_outline : Icons.error_outline,
                            color: record.succeeded ? theme.colorScheme.primary : theme.colorScheme.error,
                          ),
                          title: Text(record.title, maxLines: 1, overflow: TextOverflow.ellipsis),
                          subtitle: Text(
                            '${record.engine.label} · ${formatTimestamp(record.startedAt)} · ${formatDuration(record.durationMs)}',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                    ],
                  ),
          ),
          const SizedBox(height: 16),
          SectionCard(
            title: 'About this build',
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Stryker Rootless is an unofficial, independent project inspired by StrykerOSS. '
                  'It is not affiliated with the original authors and does not bundle their code or tools.',
                  style: theme.textTheme.bodySmall,
                ),
                const SizedBox(height: 8),
                Text(
                  'Use only on systems you own or are authorized to test.',
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: theme.colorScheme.error,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _LoadingHero extends StatelessWidget {
  const _LoadingHero();

  @override
  Widget build(BuildContext context) {
    return Container(
      height: 148,
      decoration: BoxDecoration(
        color: Theme.of(context).colorScheme.surfaceContainerHighest,
        borderRadius: BorderRadius.circular(20),
      ),
      child: const Center(child: CircularProgressIndicator()),
    );
  }
}

class _DeviceHero extends StatelessWidget {
  const _DeviceHero({required this.capabilities});

  final DeviceCapabilities capabilities;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    return Container(
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(20),
        gradient: LinearGradient(
          colors: [scheme.primaryContainer, scheme.secondaryContainer],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
      ),
      padding: const EdgeInsets.all(18),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(Icons.phone_android, color: scheme.onPrimaryContainer),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  '${capabilities.manufacturer} ${capabilities.deviceModel}',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: theme.textTheme.titleMedium?.copyWith(
                    fontWeight: FontWeight.w800,
                    color: scheme.onPrimaryContainer,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 4),
          Text(
            'Android ${capabilities.androidVersion} · SDK ${capabilities.sdkInt} · ${capabilities.abi}',
            style: theme.textTheme.bodySmall?.copyWith(color: scheme.onPrimaryContainer),
          ),
          const SizedBox(height: 16),
          ClipRRect(
            borderRadius: BorderRadius.circular(100),
            child: LinearProgressIndicator(
              value: capabilities.storageUsedRatio,
              minHeight: 8,
              backgroundColor: scheme.onPrimaryContainer.withValues(alpha: 0.15),
              color: scheme.onPrimaryContainer,
            ),
          ),
          const SizedBox(height: 6),
          Text(
            '${formatBytes(capabilities.freeBytes)} free of ${formatBytes(capabilities.totalBytes)}',
            style: theme.textTheme.bodySmall?.copyWith(color: scheme.onPrimaryContainer),
          ),
        ],
      ),
    );
  }
}

class _EngineRow extends StatelessWidget {
  const _EngineRow({required this.capability, required this.isLast});

  final EngineCapability capability;
  final bool isLast;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Padding(
      padding: EdgeInsets.only(bottom: isLast ? 0 : 12),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(
            capability.available ? Icons.check_circle : Icons.remove_circle_outline,
            size: 20,
            color: capability.available ? theme.colorScheme.primary : theme.colorScheme.outline,
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(capability.name, style: theme.textTheme.bodyMedium?.copyWith(fontWeight: FontWeight.w600)),
                const SizedBox(height: 2),
                Text(
                  capability.detail.isEmpty ? capability.status : capability.detail,
                  style: theme.textTheme.bodySmall?.copyWith(color: theme.colorScheme.onSurfaceVariant),
                ),
              ],
            ),
          ),
          const SizedBox(width: 8),
          StatusPill(
            label: capability.available ? 'READY' : 'OPTIONAL',
            tone: capability.available ? StatusTone.success : StatusTone.neutral,
          ),
        ],
      ),
    );
  }
}

class _QuickActions extends StatelessWidget {
  const _QuickActions();

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final actions = <({IconData icon, String label, String route})>[
      (icon: Icons.lan_outlined, label: 'Host discovery', route: '/modules/host-discovery'),
      (icon: Icons.settings_ethernet, label: 'Port scanner', route: '/modules/port-scan'),
      (icon: Icons.language, label: 'HTTP inspector', route: '/modules/web-inspector'),
      (icon: Icons.terminal, label: 'Terminal', route: '/modules/terminal'),
    ];
    return SectionCard(
      title: 'Quick actions',
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 8),
      child: Column(
        children: [
          for (final action in actions)
            InkWell(
              borderRadius: BorderRadius.circular(10),
              onTap: () => context.go(action.route),
              child: Padding(
                padding: const EdgeInsets.symmetric(vertical: 10),
                child: Row(
                  children: [
                    Container(
                      width: 38,
                      height: 38,
                      decoration: BoxDecoration(
                        color: theme.colorScheme.primaryContainer,
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: Icon(action.icon, size: 20, color: theme.colorScheme.onPrimaryContainer),
                    ),
                    const SizedBox(width: 12),
                    Expanded(child: Text(action.label, style: theme.textTheme.bodyMedium?.copyWith(fontWeight: FontWeight.w600))),
                    Icon(Icons.chevron_right, color: theme.colorScheme.outline),
                  ],
                ),
              ),
            ),
        ],
      ),
    );
  }
}
