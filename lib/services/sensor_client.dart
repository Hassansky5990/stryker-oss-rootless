import 'dart:async';
import 'dart:convert';
import 'dart:io';

import '../core/errors/app_exception.dart';
import '../models/sensor.dart';

/// JSON-lines TCP client for the companion Wi-Fi sensor agent.
///
/// The phone never touches the radio: the agent runs on a Linux machine that
/// owns the monitor-mode adapter. This client only moves commands and frames.
class SensorClient {
  SensorClient();

  static const _maxLineLength = 1 << 20;

  final StreamController<SensorEvent> _events = StreamController<SensorEvent>.broadcast();
  Socket? _socket;
  StreamSubscription<String>? _lines;
  bool _closing = false;

  Stream<SensorEvent> get events => _events.stream;

  bool get isConnected => _socket != null;

  Future<SensorCapabilities> connect(
    SensorEndpoint endpoint, {
    Duration timeout = const Duration(seconds: 8),
  }) async {
    await disconnect();
    _closing = false;
    final socket = await Socket.connect(endpoint.host, endpoint.port, timeout: timeout);
    socket.setOption(SocketOption.tcpNoDelay, true);
    _socket = socket;

    final handshake = Completer<SensorCapabilities>();
    _lines = _readLines(socket.cast<List<int>>()).listen(
      (line) {
        final event = parseSensorEvent(line);
        if (event == null) return;
        _events.add(event);
        if (event is SensorHello && !handshake.isCompleted) {
          handshake.complete(event.capabilities);
        } else if (event is SensorErrorEvent && !handshake.isCompleted) {
          handshake.completeError(SensorException(event.message));
        }
      },
      onError: (Object error) {
        if (!handshake.isCompleted) {
          handshake.completeError(SensorException('The sensor connection failed: $error'));
        }
      },
      onDone: () {
        _socket = null;
        if (!handshake.isCompleted) {
          handshake.completeError(const SensorException('The sensor closed the connection'));
        }
        if (!_closing) _events.add(const SensorDisconnectedEvent());
      },
    );

    await _send({'type': 'hello', 'token': endpoint.token, 'version': 1});
    try {
      return await handshake.future.timeout(
        timeout,
        onTimeout: () => throw const SensorException('The sensor did not answer the handshake'),
      );
    } catch (_) {
      await disconnect();
      rethrow;
    }
  }

  Future<void> startMonitor({String? interfaceName, int? channel}) async {
    if (channel != null && (channel < 1 || channel > 196)) {
      throw const SensorException('Channel must be between 1 and 196');
    }
    await _send({
      'type': 'monitor_start',
      if (interfaceName != null && interfaceName.isNotEmpty) 'iface': interfaceName,
      if (channel != null) 'channel': channel,
    });
  }

  Future<void> stopMonitor() => _send({'type': 'monitor_stop'});

  Future<void> setChannel(int channel) {
    if (channel < 1 || channel > 196) {
      throw const SensorException('Channel must be between 1 and 196');
    }
    return _send({'type': 'set_channel', 'channel': channel});
  }

  Future<void> inject({required String frameHex, int count = 1, int? channel}) {
    final normalized = frameHex.replaceAll(RegExp(r'\s+'), '').toLowerCase();
    if (!RegExp(r'^([0-9a-f]{2}){1,4096}$').hasMatch(normalized)) {
      throw const SensorException('Frame must be hex bytes (max 4096 bytes)');
    }
    if (count < 1 || count > 100) {
      throw const SensorException('Count must be between 1 and 100');
    }
    return _send({
      'type': 'inject',
      'frame': normalized,
      'count': count,
      if (channel != null) 'channel': channel,
    });
  }

  Future<void> ping() => _send({'type': 'ping'});

  Future<void> disconnect() async {
    _closing = true;
    final socket = _socket;
    _socket = null;
    await _lines?.cancel();
    _lines = null;
    socket?.destroy();
  }

  void dispose() {
    _closing = true;
    _lines?.cancel();
    _lines = null;
    _socket?.destroy();
    _socket = null;
    _events.close();
  }

  Future<void> _send(Map<String, Object?> message) async {
    final socket = _socket;
    if (socket == null) throw const SensorException('Not connected to a sensor');
    socket.writeln(jsonEncode(message));
    await socket.flush();
  }

  Stream<String> _readLines(Stream<List<int>> source) async* {
    final buffer = StringBuffer();
    var length = 0;
    await for (final chunk in source.transform(utf8.decoder)) {
      for (final rune in chunk.runes) {
        final char = String.fromCharCode(rune);
        if (char == '\n') {
          yield buffer.toString();
          buffer.clear();
          length = 0;
        } else if (char != '\r') {
          length++;
          if (length > _maxLineLength) {
            throw const SensorException('The sensor sent an oversized message');
          }
          buffer.write(char);
        }
      }
    }
  }
}
