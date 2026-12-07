import 'dart:async';

import 'package:flutter/services.dart';

import '../core/errors/app_exception.dart';
import '../core/utils/formatters.dart';
import '../core/utils/validators.dart';
import '../models/engine_capability.dart';
import '../models/engine_id.dart';
import '../models/execution.dart';
import '../models/network_probe.dart';
import 'platform_engine_client.dart';

const _channel = 'com.strykeross.rootless/engine';
const _eventChannel = 'com.strykeross.rootless/execution';

class AndroidPlatformEngine implements PlatformEngineClient {
  const AndroidPlatformEngine() : _method = const MethodChannel(_channel);

  final MethodChannel _method;

  @override
  Future<DeviceCapabilities> getCapabilities() async {
    final result = await _invoke<Map<dynamic, dynamic>>('getCapabilities');
    return _capabilitiesFromJson(result);
  }

  @override
  Future<ExecutionRecord> execute(
    OperationRequest request, {
    void Function(String chunk)? onOutput,
  }) async {
    final id = request.id;
    final startedAt = DateTime.now();
    final stopwatch = Stopwatch()..start();
    var exitCode = 0;
    final buffer = StringBuffer();
    final done = Completer<ExecutionRecord>();
    void handle(Map<dynamic, dynamic> event) {
      if (event['id'] != id) return;
      final text = event['text'] as String? ?? '';
      if (text.isNotEmpty) {
        buffer.write(text);
        onOutput?.call(text);
      }
      final status = event['exitCode'];
      if (status is int) exitCode = status;
    }

    final subscription = const EventChannel(_eventChannel).receiveBroadcastStream().listen((event) {
      if (event is Map) handle(event);
    });
    try {
      final result = await _method.invokeMethod<Map<dynamic, dynamic>>('execute', {
        'id': id,
        'command': request.command,
        'arguments': request.arguments,
        'engine': request.engine.name,
        'timeoutSeconds': request.timeoutSeconds,
      });
      final platformExit = result?['exitCode'];
      if (platformExit is int) exitCode = platformExit;
      final platformOutput = result?['output'] as String? ?? '';
      final output = buffer.isNotEmpty ? buffer.toString() : platformOutput;
      done.complete(
        ExecutionRecord(
          id: id,
          moduleId: request.moduleId,
          title: request.title,
          target: request.target,
          engine: request.engine,
          startedAt: startedAt,
          durationMs: stopwatch.elapsedMilliseconds,
          exitCode: exitCode,
          output: truncateOutput(output),
          status: exitCode == 0 ? ExecutionStatus.completed : ExecutionStatus.failed,
        ),
      );
    } catch (error, stackTrace) {
      done.completeError(error, stackTrace);
    } finally {
      await subscription.cancel();
    }
    return done.future;
  }

  @override
  Future<List<DiscoveredHost>> discoverHosts(String cidr, int timeoutMs) async {
    if (validateCidr(cidr) != null) {
      throw const InvalidInputException('Enter a valid IPv4 CIDR range');
    }
    final result = await _invoke<Map<dynamic, dynamic>>('discoverHosts', {
      'cidr': cidr.trim(),
      'timeoutMs': timeoutMs.clamp(100, 2000),
    });
    return (result['hosts'] as List? ?? const [])
        .whereType<Map<dynamic, dynamic>>()
        .map<DiscoveredHost>((host) => DiscoveredHost.fromJson(host.cast<String, Object?>()))
        .toList();
  }

  @override
  Future<List<PortProbeResult>> probePorts(String host, List<int> ports, int timeoutMs) async {
    if (validateHost(host) != null) throw const InvalidInputException('Enter a valid host');
    if (ports.isEmpty || ports.length > 100) throw const InvalidInputException('Provide 1–100 ports');
    final result = await _invoke<Map<dynamic, dynamic>>('probePorts', {
      'host': host.trim(),
      'ports': ports,
      'timeoutMs': timeoutMs.clamp(100, 3000),
    });
    return (result['results'] as List? ?? const [])
        .whereType<Map<dynamic, dynamic>>()
        .map<PortProbeResult>((probe) => PortProbeResult.fromJson(probe.cast<String, Object?>()))
        .toList();
  }

  @override
  Future<bool> stopExecution(String id) async {
    await _method.invokeMethod<void>('stopExecution', {'id': id});
    return true;
  }

  @override
  Future<void> prepareWorkspace() async {
    await _method.invokeMethod<void>('prepareWorkspace');
  }

  @override
  Future<void> resetWorkspace() async {
    await _method.invokeMethod<void>('resetWorkspace');
  }

  Future<T> _invoke<T>(String name, [Map<String, Object?>? args]) async {
    try {
      final dynamic result = await _method.invokeMethod(name, args);
      if (result is T) return result;
      throw const OperationFailedException('The platform returned an unexpected response');
    } on PlatformException catch (e) {
      throw switch (e.code) {
        'INVALID_ARGUMENT' => InvalidInputException(e.message ?? 'Invalid input'),
        'UNAVAILABLE' => EngineUnavailableException(e.message ?? 'Engine unavailable'),
        'TIMEOUT' => OperationTimeoutException(e.message ?? 'Operation timed out'),
        _ => OperationFailedException(e.message ?? 'Operation failed'),
      };
    }
  }

  DeviceCapabilities _capabilitiesFromJson(Map<dynamic, dynamic> json) {
    final enginesJson = json['engines'] as Map<dynamic, dynamic>? ?? const {};
    final engines = <EngineId, EngineCapability>{};
    for (final entry in enginesJson.entries) {
      final engineId = EngineId.fromWire(entry.key.toString());
      final map = entry.value as Map<dynamic, dynamic>;
      engines[engineId] = EngineCapability(
        id: engineId,
        name: map['name'] as String? ?? engineId.label,
        available: map['available'] == true,
        status: map['status'] as String? ?? 'unavailable',
        detail: map['detail'] as String? ?? '',
      );
    }
    return DeviceCapabilities(
      sdkInt: json['sdkInt'] as int? ?? 0,
      abi: json['abi'] as String? ?? 'unknown',
      deviceModel: json['deviceModel'] as String? ?? 'Unknown device',
      manufacturer: json['manufacturer'] as String? ?? 'Unknown',
      androidVersion: json['androidVersion'] as String? ?? '',
      freeBytes: json['freeBytes'] as int? ?? 0,
      totalBytes: json['totalBytes'] as int? ?? 0,
      workspacePath: json['workspacePath'] as String? ?? '',
      engines: engines,
    );
  }
}
