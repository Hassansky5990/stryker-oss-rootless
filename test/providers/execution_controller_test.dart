import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:stryker_rootless/models/engine_capability.dart';
import 'package:stryker_rootless/models/engine_id.dart';
import 'package:stryker_rootless/models/execution.dart';
import 'package:stryker_rootless/models/network_probe.dart';
import 'package:stryker_rootless/providers/providers.dart';
import 'package:stryker_rootless/services/platform_engine_client.dart';

class _FakeEngine implements PlatformEngineClient {
  @override
  Future<ExecutionRecord> execute(
    OperationRequest request, {
    void Function(String chunk)? onOutput,
  }) async {
    onOutput?.call('uid=1000\n');
    return ExecutionRecord(
      id: request.id,
      moduleId: request.moduleId,
      title: request.title,
      target: request.target,
      engine: request.engine,
      startedAt: DateTime.now(),
      durationMs: 3,
      exitCode: 0,
      output: 'uid=1000\n',
      status: ExecutionStatus.completed,
    );
  }

  @override
  Future<DeviceCapabilities> getCapabilities() => throw UnimplementedError();

  @override
  Future<List<DiscoveredHost>> discoverHosts(String cidr, int timeoutMs) => throw UnimplementedError();

  @override
  Future<List<PortProbeResult>> probePorts(String host, List<int> ports, int timeoutMs) =>
      throw UnimplementedError();

  @override
  Future<bool> stopExecution(String id) async => true;

  @override
  Future<void> prepareWorkspace() async {}

  @override
  Future<void> resetWorkspace() async {}
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('execution controller streams output and stores history', () async {
    SharedPreferences.setMockInitialValues({});
    final preferences = await SharedPreferences.getInstance();
    final container = ProviderContainer(
      overrides: [
        sharedPreferencesProvider.overrideWithValue(preferences),
        engineClientProvider.overrideWithValue(_FakeEngine()),
      ],
    );
    addTearDown(container.dispose);

    final record = await container.read(executionControllerProvider.notifier).run(
          const OperationRequest(
            id: 'op-1',
            moduleId: 'terminal',
            title: 'Terminal · id',
            engine: EngineId.sandbox,
            command: 'id',
          ),
        );

    expect(record?.exitCode, 0);
    expect(record?.succeeded, isTrue);
    expect(container.read(historyProvider).single.id, 'op-1');
    expect(container.read(executionControllerProvider).output, 'uid=1000\n');
  });
}
