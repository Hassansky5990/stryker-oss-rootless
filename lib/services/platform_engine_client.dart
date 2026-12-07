import '../models/engine_capability.dart';
import '../models/execution.dart';
import '../models/network_probe.dart';

/// Contract between the Flutter app and the Android platform layer.
abstract class PlatformEngineClient {
  Future<DeviceCapabilities> getCapabilities();

  Future<ExecutionRecord> execute(
    OperationRequest request, {
    void Function(String chunk)? onOutput,
  });

  Future<List<DiscoveredHost>> discoverHosts(String cidr, int timeoutMs);

  Future<List<PortProbeResult>> probePorts(String host, List<int> ports, int timeoutMs);

  Future<bool> stopExecution(String id);

  Future<void> prepareWorkspace();

  Future<void> resetWorkspace();
}
