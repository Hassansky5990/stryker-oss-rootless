import 'engine_id.dart';

class EngineCapability {
  const EngineCapability({
    required this.id,
    required this.name,
    required this.available,
    required this.status,
    required this.detail,
  });

  final EngineId id;
  final String name;
  final bool available;
  final String status;
  final String detail;
}

class DeviceCapabilities {
  const DeviceCapabilities({
    required this.sdkInt,
    required this.abi,
    required this.deviceModel,
    required this.manufacturer,
    required this.androidVersion,
    required this.freeBytes,
    required this.totalBytes,
    required this.workspacePath,
    required this.engines,
  });

  final int sdkInt;
  final String abi;
  final String deviceModel;
  final String manufacturer;
  final String androidVersion;
  final int freeBytes;
  final int totalBytes;
  final String workspacePath;
  final Map<EngineId, EngineCapability> engines;

  double get storageUsedRatio {
    if (totalBytes <= 0) return 0;
    return ((totalBytes - freeBytes) / totalBytes).clamp(0, 1).toDouble();
  }

  EngineCapability engine(EngineId id) =>
      engines[id] ??
      EngineCapability(
        id: id,
        name: id.label,
        available: false,
        status: 'unavailable',
        detail: 'This engine is not reported by the device.',
      );
}
