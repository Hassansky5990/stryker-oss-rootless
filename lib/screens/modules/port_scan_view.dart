import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/errors/app_exception.dart';
import '../../core/utils/validators.dart';
import '../../models/network_probe.dart';
import '../../providers/providers.dart';
import '../../widgets/empty_state.dart';
import '../../widgets/section_card.dart';
import '../../widgets/status_pill.dart';

class PortScanView extends ConsumerStatefulWidget {
  const PortScanView({super.key});

  @override
  ConsumerState<PortScanView> createState() => _PortScanViewState();
}

class _PortScanViewState extends ConsumerState<PortScanView> {
  final _formKey = GlobalKey<FormState>();
  final _host = TextEditingController(text: '192.168.1.1');
  final _ports = TextEditingController(text: '22,80,443,445,8080');
  double _timeoutMs = 1000;
  bool _running = false;
  String? _error;
  List<PortProbeResult> _results = const [];

  @override
  void dispose() {
    _host.dispose();
    _ports.dispose();
    super.dispose();
  }

  Future<void> _run() async {
    if (!(_formKey.currentState?.validate() ?? false)) return;
    final ports = parsePorts(_ports.text) ?? const <int>[];
    FocusScope.of(context).unfocus();
    setState(() {
      _running = true;
      _error = null;
      _results = const [];
    });
    try {
      final results = await ref
          .read(engineClientProvider)
          .probePorts(_host.text.trim(), ports, _timeoutMs.round());
      if (!mounted) return;
      setState(() => _results = results);
    } on AppException catch (error) {
      if (!mounted) return;
      setState(() => _error = error.message);
    } catch (_) {
      if (!mounted) return;
      setState(() => _error = 'Port scan failed. Check the host and network permissions.');
    } finally {
      if (mounted) setState(() => _running = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final openPorts = _results.where((result) => result.open).length;
    return Column(
      children: [
        SectionCard(
          title: 'TCP connect scan',
          subtitle: 'A full TCP handshake against one host you are authorized to test.',
          child: Form(
            key: _formKey,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                TextFormField(
                  controller: _host,
                  enabled: !_running,
                  keyboardType: TextInputType.url,
                  autocorrect: false,
                  validator: validateHost,
                  decoration: const InputDecoration(
                    labelText: 'Host',
                    hintText: '192.168.1.1',
                    prefixIcon: Icon(Icons.dns_outlined),
                  ),
                ),
                const SizedBox(height: 12),
                TextFormField(
                  controller: _ports,
                  enabled: !_running,
                  keyboardType: TextInputType.text,
                  validator: validatePorts,
                  decoration: const InputDecoration(
                    labelText: 'Ports',
                    hintText: '22,80,443',
                    helperText: 'Up to 100 ports, comma or space separated',
                    prefixIcon: Icon(Icons.tag),
                  ),
                ),
                const SizedBox(height: 12),
                Text('Connect timeout: ${_timeoutMs.round()} ms'),
                Slider(
                  value: _timeoutMs,
                  min: 100,
                  max: 3000,
                  divisions: 29,
                  label: '${_timeoutMs.round()} ms',
                  onChanged: _running ? null : (value) => setState(() => _timeoutMs = value),
                ),
                if (_error != null) ...[
                  Text(_error!, style: TextStyle(color: Theme.of(context).colorScheme.error)),
                  const SizedBox(height: 8),
                ],
                FilledButton.icon(
                  onPressed: _running ? null : _run,
                  icon: _running
                      ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2))
                      : const Icon(Icons.play_arrow),
                  label: Text(_running ? 'Scanning…' : 'Start scan'),
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 16),
        SectionCard(
          title: 'Results',
          trailing: _results.isEmpty ? null : StatusPill(label: '$openPorts OPEN', tone: StatusTone.info),
          child: _results.isEmpty
              ? const EmptyState(
                  icon: Icons.settings_ethernet,
                  title: 'No results yet',
                  message: 'Run a scan against a host you own or have permission to test.',
                )
              : Column(
                  children: [
                    for (final result in _results)
                      ListTile(
                        contentPadding: EdgeInsets.zero,
                        leading: Icon(
                          result.open ? Icons.lock_open : Icons.lock_outline,
                          color: result.open ? Theme.of(context).colorScheme.primary : null,
                        ),
                        title: Text('${result.host}:${result.port}'),
                        subtitle: Text(result.open ? (result.service ?? 'open') : 'closed or filtered'),
                        trailing: result.latencyMs == null ? null : Text('${result.latencyMs} ms'),
                      ),
                  ],
                ),
        ),
      ],
    );
  }
}
