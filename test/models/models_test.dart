import 'package:flutter_test/flutter_test.dart';
import 'package:stryker_rootless/models/app_preferences.dart';
import 'package:stryker_rootless/models/engine_id.dart';
import 'package:stryker_rootless/models/execution.dart';
import 'package:stryker_rootless/models/module_definition.dart';

void main() {
  group('AppPreferences', () {
    test('round-trips through JSON', () {
      const preferences = AppPreferences(
        onboardingComplete: true,
        authorizationAcknowledged: true,
        themeMode: AppThemeMode.dark,
        defaultEngine: EngineId.proot,
        scanTimeoutMs: 1200,
        keepHistory: false,
      );
      final restored = AppPreferences.fromJson(preferences.toJson());
      expect(restored.onboardingComplete, isTrue);
      expect(restored.themeMode, AppThemeMode.dark);
      expect(restored.defaultEngine, EngineId.proot);
      expect(restored.scanTimeoutMs, 1200);
      expect(restored.keepHistory, isFalse);
    });

    test('falls back safely for malformed JSON', () {
      final restored = AppPreferences.fromJson({
        'themeMode': 'unknown',
        'defaultEngine': 'unknown',
        'scanTimeoutMs': 999999,
      });
      expect(restored.themeMode, AppThemeMode.system);
      expect(restored.defaultEngine, EngineId.sandbox);
      expect(restored.scanTimeoutMs, 2000);
      expect(restored.keepHistory, isTrue);
    });
  });

  group('ExecutionRecord', () {
    test('round-trips through JSON', () {
      final record = ExecutionRecord(
        id: 'op-1',
        moduleId: 'terminal',
        title: 'Terminal · id',
        target: '',
        engine: EngineId.sandbox,
        startedAt: DateTime.utc(2026, 1, 2, 3, 4),
        durationMs: 42,
        exitCode: 0,
        output: 'uid=1000',
        status: ExecutionStatus.completed,
      );
      final restored = ExecutionRecord.fromJson(record.toJson());
      expect(restored.id, 'op-1');
      expect(restored.engine, EngineId.sandbox);
      expect(restored.succeeded, isTrue);
      expect(restored.output, 'uid=1000');
    });

    test('defaults unknown status to failed', () {
      final restored = ExecutionRecord.fromJson({'id': 'x', 'status': 'weird'});
      expect(restored.status, ExecutionStatus.failed);
      expect(restored.succeeded, isFalse);
    });
  });

  group('ModuleDefinition', () {
    test('parses a catalog entry', () {
      final module = ModuleDefinition.fromJson({
        'id': 'host-discovery',
        'title': 'Host discovery',
        'description': 'Find hosts',
        'category': 'network',
        'kind': 'host_discovery',
        'risk': 'medium',
        'targetRequired': true,
      });
      expect(module.id, 'host-discovery');
      expect(module.category, ModuleCategory.network);
      expect(module.kind, ModuleKind.hostDiscovery);
      expect(module.risk, ModuleRisk.medium);
      expect(module.targetRequired, isTrue);
    });

    test('defaults missing fields', () {
      final module = ModuleDefinition.fromJson(const {});
      expect(module.title, 'Untitled module');
      expect(module.category, ModuleCategory.system);
      expect(module.kind, ModuleKind.deviceAudit);
    });
  });
}
