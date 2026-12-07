import 'package:flutter_test/flutter_test.dart';
import 'package:stryker_rootless/core/utils/formatters.dart';

void main() {
  group('formatBytes', () {
    test('formats zero and units', () {
      expect(formatBytes(0), '0 B');
      expect(formatBytes(512), '512 B');
      expect(formatBytes(1024), '1.0 KB');
      expect(formatBytes(1536), '1.5 KB');
      expect(formatBytes(1024 * 1024), '1.0 MB');
      expect(formatBytes(3 * 1024 * 1024 * 1024), '3.0 GB');
    });
  });

  group('formatDuration', () {
    test('formats milliseconds and seconds', () {
      expect(formatDuration(120), '120ms');
      expect(formatDuration(1500), '1.50s');
      expect(formatDuration(12500), '12.5s');
      expect(formatDuration(65000), '1m 5s');
    });
  });

  group('truncateOutput', () {
    test('keeps short output and truncates long output', () {
      expect(truncateOutput('hello'), 'hello');
      final long = 'x' * 20;
      final truncated = truncateOutput(long, maxLength: 10);
      expect(truncated, startsWith('xxxxxxxxxx'));
      expect(truncated, contains('Output truncated'));
    });
  });

  group('formatTimestamp', () {
    test('describes recent times relatively', () {
      final now = DateTime.now();
      expect(formatTimestamp(now.subtract(const Duration(seconds: 10))), 'Just now');
      expect(formatTimestamp(now.subtract(const Duration(minutes: 5))), '5m ago');
      expect(formatTimestamp(now.subtract(const Duration(hours: 2))), '2h ago');
      expect(formatTimestamp(now.subtract(const Duration(days: 2))), '2d ago');
    });
  });
}
