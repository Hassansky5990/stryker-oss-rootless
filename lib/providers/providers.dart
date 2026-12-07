import 'dart:async';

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
import '../models/sensor.dart';
import '../services/android_platform_engine.dart';
import '../services/platform_engine_client.dart';
import '../services/sensor_client.dart';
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

final sensorControllerProvider =
    NotifierProvider<SensorController, SensorState>(SensorController.new);

class SensorController extends Notifier<SensorState> {
  SensorClient? _client;
  StreamSubscription<SensorEvent>? _subscription;

  @override
  SensorState build() {
    ref.onDispose(() {
      _subscription?.cancel();
      _client?.dispose();
    });
    return const SensorState();
  }

  Future<void> connect(SensorEndpoint endpoint) async {
    if (state.connection == SensorConnection.connecting) return;
    await _teardown();
    state = const SensorState(connection: SensorConnection.connecting);
    final client = SensorClient();
    _client = client;
    _subscription = client.events.listen(_onEvent);
    try {
      final capabilities = await client.connect(endpoint);
      state = state.copyWith(
        connection: SensorConnection.connected,
        endpoint: endpoint,
        capabilities: capabilities,
        clearError: true,
        log: _log(state.log, 'Connected to ${endpoint.display}'),
      );
    } on SensorException catch (error) {
      state = state.copyWith(
        connection: SensorConnection.disconnected,
        error: error.message,
        log: _log(state.log, 'Connection failed: ${error.message}'),
      );
      await _teardown();
    } catch (_) {
      state = state.copyWith(
        connection: SensorConnection.disconnected,
        error: 'Could not reach the sensor at ${endpoint.display}',
        log: _log(state.log, 'Connection failed'),
      );
      await _teardown();
    }
  }

  Future<void> disconnect() async {
    await _client?.disconnect();
    await _teardown();
    state = state.copyWith(connection: SensorConnection.disconnected, monitorActive: false);
  }

  Future<void> startMonitor({String? interfaceName, int? channel}) async {
    final ok = await _command((client) => client.startMonitor(interfaceName: interfaceName, channel: channel));
    if (!ok) return;
    state = state.copyWith(
      monitorActive: true,
      channel: channel ?? state.channel,
      log: _log(state.log, 'Requested monitor mode${channel == null ? '' : ' on channel $channel'}'),
    );
  }

  Future<void> stopMonitor() async {
    final ok = await _command((client) => client.stopMonitor());
    if (!ok) return;
    state = state.copyWith(
      monitorActive: false,
      log: _log(state.log, 'Requested monitor mode stop'),
    );
  }

  Future<void> setChannel(int channel) async {
    final ok = await _command((client) => client.setChannel(channel));
    if (!ok) return;
    state = state.copyWith(channel: channel, log: _log(state.log, 'Requested channel $channel'));
  }

  Future<void> inject({required String frameHex, int count = 1, int? channel}) async {
    final ok = await _command((client) => client.inject(frameHex: frameHex, count: count, channel: channel));
    if (!ok) return;
    state = state.copyWith(log: _log(state.log, 'Injected $count frame(s)'));
  }

  Future<void> ping() => _command((client) => client.ping());

  Future<bool> _command(Future<void> Function(SensorClient client) action) async {
    final client = _client;
    if (client == null || !state.isConnected) {
      state = state.copyWith(error: 'Connect to a sensor first');
      return false;
    }
    try {
      await action(client);
      state = state.copyWith(clearError: true);
      return true;
    } on AppException catch (error) {
      state = state.copyWith(error: error.message, log: _log(state.log, error.message));
      return false;
    } catch (_) {
      state = state.copyWith(error: 'The sensor command failed');
      return false;
    }
  }

  void _onEvent(SensorEvent event) {
    if (event is SensorHello) {
      state = state.copyWith(capabilities: event.capabilities);
    } else if (event is SensorFrameEvent) {
      final frames = [...state.frames, event.frame];
      state = state.copyWith(
        frames: frames.length > 500 ? frames.sublist(frames.length - 500) : frames,
      );
    } else if (event is SensorStatusEvent) {
      state = state.copyWith(
        log: _log(state.log, event.message),
        monitorActive: event.monitorActive ?? state.monitorActive,
        channel: event.channel ?? state.channel,
      );
    } else if (event is SensorErrorEvent) {
      state = state.copyWith(
        error: event.message,
        log: _log(state.log, 'Sensor error: ${event.message}'),
      );
    } else if (event is SensorInjectEvent) {
      state = state.copyWith(log: _log(state.log, 'Sensor injected ${event.count} frame(s)'));
    } else if (event is SensorPongEvent) {
      state = state.copyWith(log: _log(state.log, 'pong'));
    } else if (event is SensorDisconnectedEvent) {
      state = state.copyWith(
        connection: SensorConnection.disconnected,
        monitorActive: false,
        log: _log(state.log, 'Sensor disconnected'),
      );
    }
  }

  Future<void> _teardown() async {
    await _subscription?.cancel();
    _subscription = null;
    _client?.dispose();
    _client = null;
  }

  List<String> _log(List<String> existing, String message) {
    final now = DateTime.now();
    final stamp = '${now.hour.toString().padLeft(2, '0')}:'
        '${now.minute.toString().padLeft(2, '0')}:'
        '${now.second.toString().padLeft(2, '0')}';
    return [...existing, '$stamp  $message'].take(300).toList();
  }
}
