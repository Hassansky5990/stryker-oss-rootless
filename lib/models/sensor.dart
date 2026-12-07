import 'dart:convert';

class SensorEndpoint {
  const SensorEndpoint({required this.host, required this.port, required this.token});

  final String host;
  final int port;
  final String token;

  String get display => '$host:$port';
}

class SensorCapabilities {
  const SensorCapabilities({
    required this.interfaceName,
    required this.monitor,
    required this.injection,
    required this.channels,
  });

  final String interfaceName;
  final bool monitor;
  final bool injection;
  final List<int> channels;

  factory SensorCapabilities.fromJson(Map<String, Object?> json) {
    final rawChannels = json['channels'];
    return SensorCapabilities(
      interfaceName: json['iface'] as String? ?? 'unknown',
      monitor: json['monitor'] == true,
      injection: json['injection'] == true,
      channels: rawChannels is List
          ? rawChannels
              .whereType<num>()
              .map((value) => value.toInt())
              .where((channel) => channel >= 1 && channel <= 196)
              .toList()
          : const [],
    );
  }
}

class SensorFrame {
  const SensorFrame({
    required this.receivedAt,
    required this.channel,
    required this.rssi,
    required this.length,
    required this.dataHex,
  });

  final DateTime receivedAt;
  final int channel;
  final int? rssi;
  final int length;
  final String dataHex;

  factory SensorFrame.fromJson(Map<String, Object?> json) {
    final hex = (json['data'] as String? ?? '').toLowerCase();
    final valid = RegExp(r'^([0-9a-f]{2}){1,4096}$').hasMatch(hex) ? hex : '';
    final length = json['len'];
    return SensorFrame(
      receivedAt: DateTime.now(),
      channel: (json['channel'] as num?)?.toInt() ?? 0,
      rssi: (json['rssi'] as num?)?.toInt(),
      length: length is num ? length.toInt() : valid.length ~/ 2,
      dataHex: valid,
    );
  }

  String get summary {
    final bytes = _bytesFromHex(dataHex);
    if (bytes.length < 2) return 'Short frame (${bytes.length} B)';
    final frameControl = bytes[0] | (bytes[1] << 8);
    final type = (frameControl >> 2) & 0x3;
    final subtype = (frameControl >> 4) & 0xf;
    final label = switch (type) {
      0 => switch (subtype) {
          0 => 'Association request',
          1 => 'Association response',
          4 => 'Probe request',
          5 => 'Probe response',
          8 => 'Beacon',
          10 => 'Disassociation',
          11 => 'Authentication',
          12 => 'Deauthentication',
          13 => 'Action',
          _ => 'Management ($subtype)',
        },
      1 => switch (subtype) {
          8 => 'Block ACK request',
          9 => 'Block ACK',
          11 => 'RTS',
          12 => 'CTS',
          13 => 'ACK',
          _ => 'Control ($subtype)',
        },
      2 => switch (subtype) {
          0 => 'Data',
          4 => 'Null data',
          8 => 'QoS data',
          _ => 'Data ($subtype)',
        },
      _ => 'Extension ($subtype)',
    };
    final source = bytes.length >= 12 ? _mac(bytes, 10) : null;
    return source == null ? label : '$label · $source';
  }

  static List<int> _bytesFromHex(String hex) {
    final bytes = <int>[];
    for (var index = 0; index + 1 < hex.length; index += 2) {
      final value = int.tryParse(hex.substring(index, index + 2), radix: 16);
      if (value == null) return bytes;
      bytes.add(value);
    }
    return bytes;
  }

  static String _mac(List<int> bytes, int offset) {
    if (bytes.length < offset + 6) return '??';
    return bytes
        .sublist(offset, offset + 6)
        .map((byte) => byte.toRadixString(16).padLeft(2, '0'))
        .join(':');
  }
}

sealed class SensorEvent {
  const SensorEvent();
}

class SensorHello extends SensorEvent {
  const SensorHello(this.capabilities);

  final SensorCapabilities capabilities;
}

class SensorFrameEvent extends SensorEvent {
  const SensorFrameEvent(this.frame);

  final SensorFrame frame;
}

class SensorStatusEvent extends SensorEvent {
  const SensorStatusEvent(this.message, {this.monitorActive, this.channel});

  final String message;
  final bool? monitorActive;
  final int? channel;
}

class SensorErrorEvent extends SensorEvent {
  const SensorErrorEvent(this.message);

  final String message;
}

class SensorInjectEvent extends SensorEvent {
  const SensorInjectEvent(this.count);

  final int count;
}

class SensorPongEvent extends SensorEvent {
  const SensorPongEvent();
}

class SensorDisconnectedEvent extends SensorEvent {
  const SensorDisconnectedEvent();
}

SensorEvent? parseSensorEvent(String line) {
  if (line.isEmpty || line.length > 100000) return null;
  Object? decoded;
  try {
    decoded = jsonDecode(line);
  } on FormatException {
    return null;
  }
  if (decoded is! Map<String, dynamic>) return null;
  final type = decoded['type'];
  if (type is! String) return null;
  switch (type) {
    case 'hello_ok':
      return SensorHello(SensorCapabilities.fromJson(decoded));
    case 'frame':
      return SensorFrameEvent(SensorFrame.fromJson(decoded));
    case 'status':
      final message = decoded['message'];
      if (message is! String) return null;
      return SensorStatusEvent(
        message.length > 500 ? message.substring(0, 500) : message,
        monitorActive: decoded['monitor'] is bool ? decoded['monitor'] as bool : null,
        channel: decoded['channel'] is num ? (decoded['channel'] as num).toInt() : null,
      );
    case 'error':
      final message = decoded['message'];
      return SensorErrorEvent(message is String ? message : 'The sensor reported an unknown error');
    case 'inject_ok':
      final count = decoded['count'];
      return SensorInjectEvent(count is num ? count.toInt() : 1);
    case 'pong':
      return const SensorPongEvent();
    default:
      return null;
  }
}

enum SensorConnection { disconnected, connecting, connected }

class SensorState {
  const SensorState({
    this.connection = SensorConnection.disconnected,
    this.endpoint,
    this.capabilities,
    this.frames = const [],
    this.log = const [],
    this.error,
    this.monitorActive = false,
    this.channel,
  });

  final SensorConnection connection;
  final SensorEndpoint? endpoint;
  final SensorCapabilities? capabilities;
  final List<SensorFrame> frames;
  final List<String> log;
  final String? error;
  final bool monitorActive;
  final int? channel;

  bool get isConnected => connection == SensorConnection.connected;

  SensorState copyWith({
    SensorConnection? connection,
    SensorEndpoint? endpoint,
    SensorCapabilities? capabilities,
    List<SensorFrame>? frames,
    List<String>? log,
    String? error,
    bool clearError = false,
    bool? monitorActive,
    int? channel,
  }) {
    return SensorState(
      connection: connection ?? this.connection,
      endpoint: endpoint ?? this.endpoint,
      capabilities: capabilities ?? this.capabilities,
      frames: frames ?? this.frames,
      log: log ?? this.log,
      error: clearError ? null : (error ?? this.error),
      monitorActive: monitorActive ?? this.monitorActive,
      channel: channel ?? this.channel,
    );
  }
}
