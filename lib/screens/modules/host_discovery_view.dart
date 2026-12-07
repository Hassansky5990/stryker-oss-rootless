import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/errors/app_exception.dart';
import '../../core/utils/validators.dart';
import '../../models/network_probe.dart';
import '../../providers/providers.dart';
import '../../widgets/empty_state.dart';
import '../../widgets/section_card.dart';
import '../../widgets/status_pill.dart';

class HostDiscoveryView extends ConsumerStatefulWidget {
  const HostDiscoveryView({super.key});

  @override
  ConsumerState<HostDiscoveryView> createState() => _HostDiscoveryViewState();
}

class _HostDiscoveryViewState extends ConsumerState<HostDiscoveryView> {
  final _formKey = GlobalKey<FormState>();
  final _cidr = TextEditingController(text: '192.168.1.0/24');
  double _timeoutMs = 700;
  bool _running = false;
  String? _error;
  List<DiscoveredHost> _results = const [];

  @override
  void dispose() {
    _cidr.dispose();
    super.dispose();
  }

  Future<void> _run() async {
    if (!(_formKey.currentState?.validate() ?? false)) return;
    FocusScope.of(context).unfocus();
    setState(() {
      _running = true;
      _error = null;
      _results = const [];
    });
    try {
      final results = await ref
          .read(engineClientProvider)
          .discoverHosts(_cidr.text.trim(), _timeoutMs.round());
      if (!mounted) return;
      setState(() => _results = results);
    } on AppException catch (error) {
      if (!mounted) return;
      setState(() => _error = error.message);
    } catch (_) {
      if (!mounted) return;
      setState(() => _error = 'Host discovery failed. Check network permissions and the address range.');
    } finally {
      if (mounted) setState(() => _running = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        SectionCard(
          title: 'Discover hosts',
          subtitle: 'ICMP plus TCP fallback. At most 254 addresses per run.',
          child: Form(
            key: _formKey,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                TextFormField(
                  controller: _cidr,
                  enabled: !_running,
                  keyboardType: TextInputType.url,
                  autocorrect: false,
                  validator: validateCidr,
                  decoration: const InputDecoration(
                    labelText: 'IPv4 CIDR',
                    hintText: '192.168.1.0/24',
                    prefixIcon: Icon(Icons.lan_outlined),
                  ),
                ),
                const SizedBox(height: 12),
                Text('Probe timeout: ${_timeoutMs.round()} ms'),
                Slider(
                  value: _timeoutMs,
                  min: 100,
                  max: 2000,
                  divisions: 19,
                  label: '${_timeoutMs.round()} ms',
                  onChanged: _running ? null : (value) => setState(() => _timeoutMs = value),
                ),
                if (_error != null) ...[
                  Text(
                    _error!,
                    style: TextStyle(color: Theme.of(context).colorScheme.error),
                  ),
                  const SizedBox(height: 8),
                ],
                FilledButton.icon(
                  onPressed: _running ? null : _run,
                  icon: _running
                      ? const SizedBox(
                          width: 18,
                          height: 18,
                          child: CircularProgressIndicator(strokeWidth: 2),
                        )
                      : const Icon(Icons.search),
                  label: Text(_running ? 'Scanning…' : 'Start discovery'),
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 16),
        SectionCard(
          title: 'Results',
          trailing: _results.isEmpty ? null : StatusPill(label: '${_results.length} HOSTS', tone: StatusTone.info),
          child: _results.isEmpty
              ? const EmptyState(
                  icon: Icons.device_hub,
                  title: 'No hosts yet',
                  message: 'Run a discovery on a network you are authorized to test.',
                )
              : Column(
                  children: [
                    for (final host in _results)
                      ListTile(
                        contentPadding: EdgeInsets.zero,
                        leading: const Icon(Icons.computer),
                        title: Text(
                          host.address,
                          style: const TextStyle(fontFamily: 'monospace', fontWeight: FontWeight.w600),
                        ),
                        subtitle: host.hostName == null ? null : Text(host.hostName!),
                        trailing: host.latencyMs == null ? null : Text('${host.latencyMs} ms'),
                      ),
                  ],
                ),
        ),
      ],
    );
  }
}
