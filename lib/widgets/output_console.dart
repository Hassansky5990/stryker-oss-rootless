import 'package:flutter/material.dart';

class OutputConsole extends StatelessWidget {
  const OutputConsole({
    super.key,
    required this.output,
    this.emptyText = 'No output yet.',
    this.maxHeight = 320,
  });

  final String output;
  final String emptyText;
  final double maxHeight;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final monospace = theme.textTheme.bodySmall?.copyWith(
      fontFamily: 'monospace',
      height: 1.4,
      color: theme.colorScheme.onSurface,
    );
    return Container(
      width: double.infinity,
      constraints: BoxConstraints(minHeight: 96, maxHeight: maxHeight),
      decoration: BoxDecoration(
        color: theme.colorScheme.surfaceContainerHighest.withValues(alpha: 0.5),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: theme.colorScheme.outlineVariant),
      ),
      padding: const EdgeInsets.all(12),
      child: SingleChildScrollView(
        child: SelectableText(
          output.isEmpty ? emptyText : output,
          style: output.isEmpty
              ? monospace?.copyWith(color: theme.colorScheme.onSurfaceVariant, fontStyle: FontStyle.italic)
              : monospace,
        ),
      ),
    );
  }
}
