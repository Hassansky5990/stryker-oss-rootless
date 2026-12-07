import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../models/app_preferences.dart';
import '../models/engine_id.dart';
import '../providers/providers.dart';
import '../widgets/section_card.dart';

class SettingsScreen extends ConsumerWidget {
  const SettingsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final preferences = ref.watch(appPreferencesProvider);
    final controller = ref.read(appPreferencesProvider.notifier);

    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
      children: [
        Text('Settings', style: theme.textTheme.headlineSmall?.copyWith(fontWeight: FontWeight.w800)),
        const SizedBox(height: 16),
        SectionCard(
          title: 'Appearance',
          child: SegmentedButton<AppThemeMode>(
            showSelectedIcon: false,
            segments: const [
              ButtonSegment(value: AppThemeMode.system, label: Text('Auto')),
              ButtonSegment(value: AppThemeMode.light, label: Text('Light')),
              ButtonSegment(value: AppThemeMode.dark, label: Text('Dark')),
            ],
            selected: {preferences.themeMode},
            onSelectionChanged: (selection) => controller.setThemeMode(selection.first),
          ),
        ),
        const SizedBox(height: 16),
        SectionCard(
          title: 'Engines',
          subtitle: 'Sandbox is always available. proot and QEMU appear when their files exist in private storage.',
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              InputDecorator(
                decoration: const InputDecoration(labelText: 'Default engine'),
                child: DropdownButtonHideUnderline(
                  child: DropdownButton<EngineId>(
                    isExpanded: true,
                    value: preferences.defaultEngine,
                    items: [
                      for (final engine in EngineId.values)
                        DropdownMenuItem(value: engine, child: Text(engine.label)),
                    ],
                    onChanged: (value) {
                      if (value != null) controller.setDefaultEngine(value);
                    },
                  ),
                ),
              ),
              const SizedBox(height: 16),
              Text('Scan timeout: ${preferences.scanTimeoutMs} ms'),
              Slider(
                value: preferences.scanTimeoutMs.toDouble().clamp(100, 2000).toDouble(),
                min: 100,
                max: 2000,
                divisions: 19,
                label: '${preferences.scanTimeoutMs} ms',
                onChanged: (value) => controller.setScanTimeout(value.round()),
              ),
            ],
          ),
        ),
        const SizedBox(height: 16),
        SectionCard(
          title: 'Privacy',
          child: SwitchListTile(
            contentPadding: EdgeInsets.zero,
            value: preferences.keepHistory,
            onChanged: controller.setKeepHistory,
            title: const Text('Keep local history'),
            subtitle: const Text('Stored on this device only. Nothing is uploaded.'),
          ),
        ),
        const SizedBox(height: 16),
        SectionCard(
          title: 'Workspace',
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              OutlinedButton.icon(
                onPressed: () async {
                  try {
                    await ref.read(engineClientProvider).prepareWorkspace();
                    if (context.mounted) {
                      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Workspace ready')));
                    }
                  } catch (_) {
                    if (context.mounted) {
                      ScaffoldMessenger.of(context).showSnackBar(
                        const SnackBar(content: Text('Could not prepare the workspace')),
                      );
                    }
                  }
                },
                icon: const Icon(Icons.create_new_folder_outlined),
                label: const Text('Prepare workspace'),
              ),
              const SizedBox(height: 8),
              OutlinedButton.icon(
                onPressed: () async {
                  final confirmed = await showDialog<bool>(
                    context: context,
                    builder: (context) => AlertDialog(
                      title: const Text('Reset workspace?'),
                      content: const Text('Every file in the app-private workspace will be deleted.'),
                      actions: [
                        TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('Cancel')),
                        FilledButton(onPressed: () => Navigator.pop(context, true), child: const Text('Reset')),
                      ],
                    ),
                  );
                  if (confirmed != true) return;
                  if (!context.mounted) return;
                  try {
                    await ref.read(engineClientProvider).resetWorkspace();
                    if (context.mounted) {
                      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Workspace reset')));
                    }
                  } catch (_) {
                    if (context.mounted) {
                      ScaffoldMessenger.of(context).showSnackBar(
                        const SnackBar(content: Text('Could not reset the workspace')),
                      );
                    }
                  }
                },
                icon: const Icon(Icons.delete_outline),
                label: const Text('Reset workspace'),
              ),
            ],
          ),
        ),
        const SizedBox(height: 16),
        SectionCard(
          title: 'About',
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text('Stryker Rootless 1.0.0', style: theme.textTheme.bodyMedium?.copyWith(fontWeight: FontWeight.w700)),
              const SizedBox(height: 4),
              Text(
                'An unofficial, independent rootless security toolkit inspired by StrykerOSS. '
                'Not affiliated with or endorsed by the StrykerOSS authors.',
                style: theme.textTheme.bodySmall?.copyWith(color: theme.colorScheme.onSurfaceVariant),
              ),
              const Divider(height: 24),
              TextButton.icon(
                onPressed: () => showLicensePage(
                  context: context,
                  applicationName: 'Stryker Rootless',
                  applicationVersion: '1.0.0',
                ),
                icon: const Icon(Icons.description_outlined),
                label: const Text('Open-source licenses'),
              ),
              TextButton.icon(
                onPressed: () => showDialog<void>(
                  context: context,
                  builder: (context) => AlertDialog(
                    title: const Text('Authorized use only'),
                    content: const Text(
                      'Use this app only on systems you own or have explicit written permission to test. '
                      'You are responsible for complying with all applicable laws.',
                    ),
                    actions: [TextButton(onPressed: () => Navigator.pop(context), child: const Text('OK'))],
                  ),
                ),
                icon: const Icon(Icons.gavel_outlined),
                label: const Text('Usage disclaimer'),
              ),
            ],
          ),
        ),
      ],
    );
  }
}
