import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/utils/validators.dart';
import '../../models/sensor.dart';
import '../../providers/providers.dart';
import '../../widgets/empty_state.dart';
import '../../widgets/output_console.dart';
import '../../widgets/section_card.dart';
import '../../widgets/status_pill.dart';

class RemoteSensorView extends ConsumerStatefulWidget {
  const RemoteSensorView({super.key});

  @override
  ConsumerState<RemoteSensorView> createState() => _RemoteSensorViewState();
}

class _RemoteSensorViewState extends ConsumerState<RemoteSensorView> {
  final _connectionForm = GlobalKey<FormState>();
  final _monitorForm = GlobalKey<FormState>();
  final _injectForm = GlobalKey<FormState>();

  final _host = TextEditingController(text: '192.168.1.50');
  final _port = TextEditingController(text: '8765');
  final _token = TextEditingController();
  final _interface = TextEditingController();
  final _channel = TextEditingController(text: '6');
  final _frame = TextEditingController();
  final _count = TextEditingController(text: '1');

  bool _obscureToken = true;

  @override
  void dispose() {
    _host.dispose();
    _port.dispose();
    _token.dispose();
    _interface.dispose();
    _channel.dispose();
    _frame.dispose();
    _count.dispose();
    super.dispose();
  }

  Future<void> _connect() async {
    if (!(_connectionForm.currentState?.validate() ?? false)) return;
    FocusScope.of(context).unfocus();
    await ref.read(sensorControllerProvider.notifier).connect(
          SensorEndpoint(
            host: _host.text.trim(),
            port: int.parse(_port.text.trim()),
            token: _token.text.trim(),
          ),
        );
  }

  Future<void> _startMonitor() async {
    if (!(_monitorForm.currentState?.validate() ?? false)) return;
    FocusScope.of(context).unfocus();
    final interface = _interface.text.trim();
    await ref.read(sensorControllerProvider.notifier).startMonitor(
          interfaceName: interface.isEmpty ? null : interface,
          channel: int.tryParse(_channel.text.trim()),
        );
  }

  Future<void> _inject() async {
    if (!(_injectForm.currentState?.validate() ?? false)) return;
    FocusScope.of(context).unfocus();
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Inject frames?'),
        content: const Text(
          'This transmits 802.11 frames over the air. Only do this on networks you own '
          'or have explicit written permission to test.',
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('Cancel')),
          FilledButton(onPressed: () => Navigator.pop(context, true), child: const Text('Inject')),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;
    final channel = int.tryParse(_channel.text.trim());
    await ref.read(sensorControllerProvider.notifier).inject(
          frameHex: _frame.text,
          count: int.parse(_count.text.trim()),
          channel: channel != null && channel >= 1 && channel <= 196 ? channel : null,
        );
  }

  void _showFrame(SensorFrame frame) {
    showDialog<void>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(frame.summary, style: const TextStyle(fontSize: 15)),
        content: SizedBox(
          width: double.maxFinite,
          child: SingleChildScrollView(
            child: SelectableText(
              frame.dataHex,
              style: const TextStyle(fontFamily: 'monospace', fontSize: 12),
            ),
          ),
        ),
        actions: [TextButton(onPressed: () => Navigator.pop(context), child: const Text('Close'))],
      ),
    );
  }

  String? _validatePort(String? value) {
    final port = int.tryParse(value?.trim() ?? '');
    if (port == null || port < 1 || port > 65535) return 'Use 1–65535';
    return null;
  }

  String? _validateToken(String? value) =>
      (value?.trim().isEmpty ?? true) ? 'The shared token is required' : null;

  String? _validateChannel(String? value) {
    final channel = int.tryParse(value?.trim() ?? '');
    if (channel == null || channel < 1 || channel > 196) return 'Use 1–196';
    return null;
  }

  String? _validateFrame(String? value) {
    final hex = (value ?? '').replaceAll(RegExp(r'\s+'), '');
    if (!RegExp(r'^([0-9a-fA-F]{2}){1,4096}$').hasMatch(hex)) return 'Hex bytes only, max 4096';
    return null;
  }

  String? _validateCount(String? value) {
    final count = int.tryParse(value?.trim() ?? '');
    if (count == null || count < 1 || count > 100) return 'Use 1–100';
    return null;
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final sensor = ref.watch(sensorControllerProvider);
    final controller = ref.read(sensorControllerProvider.notifier);
    final connected = sensor.isConnected;

    return Column(
      children: [
        SectionCard(
          title: 'Sensor connection',
          subtitle: 'The agent runs on a Linux machine that owns a monitor-mode adapter. The phone stays rootless.',
          trailing: StatusPill(
            label: switch (sensor.connection) {
              SensorConnection.disconnected => 'OFFLINE',
              SensorConnection.connecting => 'CONNECTING',
              SensorConnection.connected => 'ONLINE',
            },
            tone: switch (sensor.connection) {
              SensorConnection.disconnected => StatusTone.neutral,
              SensorConnection.connecting => StatusTone.warning,
              SensorConnection.connected => StatusTone.success,
            },
          ),
          child: Form(
            key: _connectionForm,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Expanded(
                      flex: 3,
                      child: TextFormField(
                        controller: _host,
                        enabled: !connected,
                        validator: validateHost,
                        keyboardType: TextInputType.url,
                        autocorrect: false,
                        decoration: const InputDecoration(
                          labelText: 'Sensor host',
                          hintText: '192.168.1.50',
                          prefixIcon: Icon(Icons.router_outlined),
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      flex: 2,
                      child: TextFormField(
                        controller: _port,
                        enabled: !connected,
                        validator: _validatePort,
                        keyboardType: TextInputType.number,
                        decoration: const InputDecoration(labelText: 'Port'),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                TextFormField(
                  controller: _token,
                  enabled: !connected,
                  validator: _validateToken,
                  obscureText: _obscureToken,
                  autocorrect: false,
                  enableSuggestions: false,
                  decoration: InputDecoration(
                    labelText: 'Shared token',
                    prefixIcon: const Icon(Icons.key_outlined),
                    suffixIcon: IconButton(
                      tooltip: _obscureToken ? 'Show token' : 'Hide token',
                      onPressed: () => setState(() => _obscureToken = !_obscureToken),
                      icon: Icon(_obscureToken ? Icons.visibility_outlined : Icons.visibility_off_outlined),
                    ),
                  ),
                ),
                if (sensor.error != null) ...[
                  const SizedBox(height: 8),
                  Text(sensor.error!, style: TextStyle(color: theme.colorScheme.error)),
                ],
                const SizedBox(height: 12),
                connected
                    ? OutlinedButton.icon(
                        onPressed: controller.disconnect,
                        icon: const Icon(Icons.link_off),
                        label: const Text('Disconnect'),
                      )
                    : FilledButton.icon(
                        onPressed: sensor.connection == SensorConnection.connecting ? null : _connect,
                        icon: sensor.connection == SensorConnection.connecting
                            ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2))
                            : const Icon(Icons.link),
                        label: Text(sensor.connection == SensorConnection.connecting ? 'Connecting…' : 'Connect'),
                      ),
                if (sensor.capabilities != null) ...[
                  const SizedBox(height: 8),
                  Text(
                    'Interface ${sensor.capabilities!.interfaceName} · '
                    'monitor ${sensor.capabilities!.monitor ? 'supported' : 'not reported'} · '
                    'injection ${sensor.capabilities!.injection ? 'supported' : 'not reported'}',
                    style: theme.textTheme.bodySmall?.copyWith(color: theme.colorScheme.onSurfaceVariant),
                  ),
                ],
              ],
            ),
          ),
        ),
        if (connected) ...[
          const SizedBox(height: 16),
          SectionCard(
            title: 'Monitor mode',
            subtitle: 'Puts the adapter on the sensor into monitor mode. Requires root on the sensor, not on the phone.',
            child: Form(
              key: _monitorForm,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Expanded(
                        child: TextFormField(
                          controller: _interface,
                          decoration: const InputDecoration(
                            labelText: 'Interface (optional)',
                            hintText: 'wlan0',
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      SizedBox(
                        width: 110,
                        child: TextFormField(
                          controller: _channel,
                          validator: _validateChannel,
                          keyboardType: TextInputType.number,
                          decoration: const InputDecoration(labelText: 'Channel'),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  Text(
                    sensor.monitorActive
                        ? 'Monitor mode requested${sensor.channel == null ? '' : ' on channel ${sensor.channel}'}'
                        : 'Monitor mode is off.',
                    style: theme.textTheme.bodySmall?.copyWith(color: theme.colorScheme.onSurfaceVariant),
                  ),
                  const SizedBox(height: 8),
                  Row(
                    children: [
                      Expanded(
                        child: FilledButton.icon(
                          onPressed: _startMonitor,
                          icon: const Icon(Icons.wifi_tethering),
                          label: const Text('Start monitor'),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: OutlinedButton.icon(
                          onPressed: sensor.monitorActive ? controller.stopMonitor : null,
                          icon: const Icon(Icons.stop_circle_outlined),
                          label: const Text('Stop'),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 16),
          SectionCard(
            title: 'Frame injection',
            subtitle: 'Transmits raw 802.11 frames through the sensor adapter.',
            child: Form(
              key: _injectForm,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  TextFormField(
                    controller: _frame,
                    maxLines: 4,
                    validator: _validateFrame,
                    style: const TextStyle(fontFamily: 'monospace', fontSize: 12),
                    decoration: const InputDecoration(
                      labelText: '802.11 frame (hex)',
                      hintText: '40000000ffffffffffff...',
                    ),
                  ),
                  const SizedBox(height: 8),
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      SizedBox(
                        width: 96,
                        child: TextFormField(
                          controller: _count,
                          validator: _validateCount,
                          keyboardType: TextInputType.number,
                          decoration: const InputDecoration(labelText: 'Repeat'),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: FilledButton.icon(
                          onPressed: _inject,
                          icon: const Icon(Icons.send_outlined),
                          label: const Text('Inject'),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  Text(
                    'Active radio transmission. Authorized networks only.',
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: theme.colorScheme.error,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 16),
          SectionCard(
            title: 'Captured frames',
            trailing: StatusPill(label: '${sensor.frames.length}', tone: StatusTone.info),
            child: sensor.frames.isEmpty
                ? const EmptyState(
                    icon: Icons.wifi_find,
                    title: 'No frames yet',
                    message: 'Start monitor mode on the sensor to stream 802.11 frames.',
                  )
                : Column(
                    children: [
                      for (final frame in sensor.frames.reversed.take(30))
                        ListTile(
                          contentPadding: EdgeInsets.zero,
                          dense: true,
                          leading: const Icon(Icons.wifi),
                          title: Text(frame.summary, maxLines: 1, overflow: TextOverflow.ellipsis),
                          subtitle: Text(
                            'ch ${frame.channel} · ${frame.rssi == null ? '?' : '${frame.rssi} dBm'} · ${frame.length} B',
                          ),
                          trailing: TextButton(
                            onPressed: () => _showFrame(frame),
                            child: const Text('HEX'),
                          ),
                        ),
                    ],
                  ),
          ),
          const SizedBox(height: 16),
          SectionCard(
            title: 'Sensor log',
            child: OutputConsole(
              output: sensor.log.join('\n'),
              emptyText: 'Connection and command messages appear here.',
              maxHeight: 220,
            ),
          ),
        ],
      ],
    );
  }
}
