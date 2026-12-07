import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/errors/app_exception.dart';
import '../../core/utils/validators.dart';
import '../../models/network_probe.dart';
import '../../providers/providers.dart';
import '../../widgets/empty_state.dart';
import '../../widgets/info_row.dart';
import '../../widgets/section_card.dart';
import '../../widgets/status_pill.dart';

class WebInspectView extends ConsumerStatefulWidget {
  const WebInspectView({super.key});

  @override
  ConsumerState<WebInspectView> createState() => _WebInspectViewState();
}

class _WebInspectViewState extends ConsumerState<WebInspectView> {
  final _formKey = GlobalKey<FormState>();
  final _url = TextEditingController(text: 'https://example.com');
  bool _running = false;
  String? _error;
  WebProbeResult? _result;

  @override
  void dispose() {
    _url.dispose();
    super.dispose();
  }

  Future<void> _run() async {
    if (!(_formKey.currentState?.validate() ?? false)) return;
    FocusScope.of(context).unfocus();
    setState(() {
      _running = true;
      _error = null;
      _result = null;
    });
    try {
      final result = await ref
          .read(webInspectorProvider)
          .inspect(Uri.parse(_url.text.trim()), 10000);
      if (!mounted) return;
      setState(() => _result = result);
    } on AppException catch (error) {
      if (!mounted) return;
      setState(() => _error = error.message);
    } catch (_) {
      if (!mounted) return;
      setState(() => _error = 'Could not inspect this endpoint.');
    } finally {
      if (mounted) setState(() => _running = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final result = _result;
    return Column(
      children: [
        SectionCard(
          title: 'Inspect endpoint',
          subtitle: 'A passive GET request. Only inspect sites you are authorized to test.',
          child: Form(
            key: _formKey,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                TextFormField(
                  controller: _url,
                  enabled: !_running,
                  keyboardType: TextInputType.url,
                  autocorrect: false,
                  validator: validateUrl,
                  decoration: const InputDecoration(
                    labelText: 'URL',
                    hintText: 'https://example.com',
                    prefixIcon: Icon(Icons.language),
                  ),
                ),
                const SizedBox(height: 12),
                if (_error != null) ...[
                  Text(_error!, style: TextStyle(color: Theme.of(context).colorScheme.error)),
                  const SizedBox(height: 8),
                ],
                FilledButton.icon(
                  onPressed: _running ? null : _run,
                  icon: _running
                      ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2))
                      : const Icon(Icons.travel_explore),
                  label: Text(_running ? 'Inspecting…' : 'Inspect'),
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 16),
        SectionCard(
          title: 'Security headers',
          trailing: result == null
              ? null
              : StatusPill(
                  label: '${result.passedCount} PASS · ${result.failedCount} MISSING',
                  tone: result.failedCount == 0 ? StatusTone.success : StatusTone.warning,
                ),
          child: result == null
              ? const EmptyState(
                  icon: Icons.travel_explore,
                  title: 'No inspection yet',
                  message: 'Enter an authorized URL and run an inspection.',
                )
              : Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    InfoRow(label: 'Status', value: '${result.status ?? 'unknown'}'),
                    InfoRow(label: 'Final URL', value: result.finalUrl.toString(), monospace: true),
                    InfoRow(label: 'Redirects', value: '${result.redirectCount}'),
                    InfoRow(label: 'Latency', value: '${result.latencyMs} ms', isLast: result.notes.isEmpty),
                    if (result.notes.isNotEmpty) ...[
                      InfoRow(label: 'Notes', value: result.notes.join('\n'), isLast: true),
                    ],
                    const Divider(height: 20),
                    for (final finding in result.headerFindings)
                      Padding(
                        padding: const EdgeInsets.only(bottom: 10),
                        child: Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Icon(
                              switch (finding.status) {
                                WebHeaderStatus.passed => Icons.check_circle_outline,
                                WebHeaderStatus.failed => Icons.cancel_outlined,
                                WebHeaderStatus.notRecommended => Icons.info_outline,
                              },
                              size: 18,
                              color: switch (finding.status) {
                                WebHeaderStatus.passed => Theme.of(context).colorScheme.primary,
                                WebHeaderStatus.failed => Theme.of(context).colorScheme.error,
                                WebHeaderStatus.notRecommended => Theme.of(context).colorScheme.tertiary,
                              },
                            ),
                            const SizedBox(width: 8),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    finding.name,
                                    style: Theme.of(context).textTheme.bodySmall?.copyWith(fontWeight: FontWeight.w700),
                                  ),
                                  Text(
                                    finding.detail,
                                    style: Theme.of(context).textTheme.bodySmall?.copyWith(
                                          color: Theme.of(context).colorScheme.onSurfaceVariant,
                                        ),
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),
                      ),
                  ],
                ),
        ),
      ],
    );
  }
}
