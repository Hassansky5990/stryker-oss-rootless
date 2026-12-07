import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../core/errors/app_exception.dart';
import '../data/history_repository.dart';
import '../data/module_repository.dart';
import '../data/preferences_repository.dart';
import '../models/app_preferences.dart';
import '../models/engine_capability.dart';
import '../models/engine_id.dart';
import '../models/execution.dart';
import '../models/module_definition.dart';
import '../services/android_platform_engine.dart';
import '../services/platform_engine_client.dart';
import '../services/web_inspector_client.dart';

final sharedPreferencesProvider = Provider<SharedPreferences>(
  (ref) => throw StateError('sharedPreferencesProvider must be overridden in main()'),
);

final initialPreferencesProvider = Provider<AppPreferences>(
  (ref) => const AppPreferences(),
);

final preferencesRepositoryProvider = Provider<PreferencesRepository>(
  (ref) => PreferencesRepository(ref.watch(sharedPreferencesProvider)),
);

final historyRepositoryProvider = Provider<HistoryRepository>(
  (ref) => HistoryRepository(ref.watch(sharedPreferencesProvider)),
);

final moduleRepositoryProvider = Provider<ModuleRepository>(
  (ref) => const ModuleRepository(),
);

final engineClientProvider = Provider<PlatformEngineClient>(
  (ref) => const AndroidPlatformEngine(),
);

final webInspectorProvider = Provider<WebInspectorClient>(
  (ref) => const WebInspectorClient(),
);

final appPreferencesProvider =
    NotifierProvider<PreferencesController, AppPreferences>(PreferencesController.new);

class PreferencesController extends Notifier<AppPreferences> {
  @override
  AppPreferences build() => ref.watch(initialPreferencesProvider);

  Future<void> update(AppPreferences Function(AppPreferences current) transform) async {
    state = transform(state);
    await ref.read(preferencesRepositoryProvider).save(state);
  }

  Future<void> completeOnboarding() => update(
        (current) => current.copyWith(
          onboardingComplete: true,
          authorizationAcknowledged: true,
        ),
      );

  Future<void> setThemeMode(AppThemeMode mode) =>
      update((current) => current.copyWith(themeMode: mode));

  Future<void> setDefaultEngine(EngineId engine) =>
      update((current) => current.copyWith(defaultEngine: engine));

  Future<void> setScanTimeout(int milliseconds) =>
      update((current) => current.copyWith(scanTimeoutMs: milliseconds.clamp(100, 2000).toInt()));

  Future<void> setKeepHistory(bool keep) =>
      update((current) => current.copyWith(keepHistory: keep));
}

final modulesProvider = FutureProvider<List<ModuleDefinition>>(
  (ref) => ref.watch(moduleRepositoryProvider).loadBuiltIn(),
);

final capabilitiesProvider = FutureProvider<DeviceCapabilities>((ref) async {
  try {
    return await ref.watch(engineClientProvider).getCapabilities();
  } on MissingPluginException {
    return const DeviceCapabilities(
      sdkInt: 0,
      abi: 'unknown',
      deviceModel: 'Unsupported platform',
      manufacturer: 'Unknown',
      androidVersion: '',
      freeBytes: 0,
      totalBytes: 0,
      workspacePath: '',
      engines: <EngineId, EngineCapability>{},
    );
  } on AppException catch (error) {
    throw StateError(error.message);
  }
});

final historyProvider =
    NotifierProvider<HistoryController, List<ExecutionRecord>>(HistoryController.new);

class HistoryController extends Notifier<List<ExecutionRecord>> {
  @override
  List<ExecutionRecord> build() => ref.watch(historyRepositoryProvider).load();

  Future<void> save(ExecutionRecord record) async {
    await ref.read(historyRepositoryProvider).append(record);
    state = ref.read(historyRepositoryProvider).load();
  }

  Future<void> clear() async {
    await ref.read(historyRepositoryProvider).clear();
    state = const [];
  }
}

final executionControllerProvider =
    NotifierProvider<ExecutionController, ExecutionState>(ExecutionController.new);

class ExecutionController extends Notifier<ExecutionState> {
  String? _activeId;

  @override
  ExecutionState build() => const ExecutionState();

  Future<ExecutionRecord?> run(OperationRequest request) async {
    if (state.isRunning) return null;
    _activeId = request.id;
    state = const ExecutionState(status: ExecutionStatus.running);
    try {
      final record = await ref.read(engineClientProvider).execute(
        request,
        onOutput: (chunk) {
          if (_activeId != request.id) return;
          state = state.copyWith(output: state.output + chunk);
        },
      );
      if (_activeId != request.id) return record;
      state = ExecutionState(
        status: record.status,
        output: record.output,
        record: record,
      );
      if (ref.read(appPreferencesProvider).keepHistory) {
        await ref.read(historyProvider.notifier).save(record);
      }
      return record;
    } on AppException catch (error) {
      state = ExecutionState(
        status: ExecutionStatus.failed,
        output: state.output,
        error: error.message,
      );
      return null;
    } catch (_) {
      state = ExecutionState(
        status: ExecutionStatus.failed,
        output: state.output,
        error: 'The operation failed unexpectedly. Check the input and try again.',
      );
      return null;
    } finally {
      _activeId = null;
    }
  }

  Future<void> cancel() async {
    final id = _activeId;
    if (id == null) return;
    _activeId = null;
    await ref.read(engineClientProvider).stopExecution(id);
    state = state.copyWith(status: ExecutionStatus.cancelled);
  }
}
