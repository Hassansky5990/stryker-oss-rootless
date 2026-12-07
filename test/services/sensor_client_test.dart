import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:stryker_rootless/core/errors/app_exception.dart';
import 'package:stryker_rootless/models/sensor.dart';
import 'package:stryker_rootless/services/sensor_client.dart';

void main() {
  test('connects, authenticates and exchanges frames and commands', () async {
    final server = await ServerSocket.bind(InternetAddress.loopbackIPv4, 0);
    final received = <Map<String, dynamic>>[];
    final serverSubscription = server.listen((socket) {
      socket
          .cast<List<int>>()
          .transform(utf8.decoder)
          .transform(const LineSplitter())
          .listen(
        (line) {
          final message = jsonDecode(line) as Map<String, dynamic>;
          received.add(message);
          if (message['type'] == 'hello') {
            socket.writeln(
              jsonEncode({
                'type': 'hello_ok',
                'iface': 'wlan1',
                'monitor': true,
                'injection': true,
                'channels': [1, 6, 11],
              }),
            );
            socket.writeln(
              jsonEncode({
                'type': 'frame',
                'channel': 6,
                'rssi': -42,
                'len': 24,
                'data': '80000000ffffffffffff00112233445566778899aabb0000',
              }),
            );
            socket.flush();
          }
          if (message['type'] == 'inject') {
            socket.writeln(jsonEncode({'type': 'inject_ok', 'count': message['count']}));
            socket.flush();
          }
        },
        onDone: () {
          socket.close();
        },
      );
    });

    final client = SensorClient();
    final events = <SensorEvent>[];
    final subscription = client.events.listen(events.add);
    addTearDown(() {
      client.dispose();
      subscription.cancel();
      serverSubscription.cancel();
      server.close();
    });

    final capabilities = await _step(
      'connect',
      client.connect(SensorEndpoint(host: '127.0.0.1', port: server.port, token: 'a' * 16)),
    );

    expect(capabilities.interfaceName, 'wlan1');
    expect(capabilities.monitor, isTrue);
    expect(capabilities.injection, isTrue);
    expect(received.first['type'], 'hello');
    expect(received.first['token'], 'a' * 16);

    await _settle();
    expect(events.whereType<SensorFrameEvent>(), hasLength(1));

    await _step(
      'inject',
      client.inject(frameHex: '4000 0000 ffff ffff ffff', count: 2, channel: 6),
    );
    await _settle();
    final inject = received.lastWhere((message) => message['type'] == 'inject');
    expect(inject['frame'], '40000000ffffffffffff');
    expect(inject['count'], 2);
    expect(inject['channel'], 6);
    expect(events.whereType<SensorInjectEvent>(), hasLength(1));
  });

  test('validates frames before sending', () {
    final client = SensorClient();
    addTearDown(client.dispose);
    expect(
      () => client.inject(frameHex: 'zz'),
      throwsA(isA<SensorException>()),
    );
    expect(
      () => client.inject(frameHex: '4000', count: 1000),
      throwsA(isA<SensorException>()),
    );
    expect(
      () => client.inject(frameHex: '40' * 4097),
      throwsA(isA<SensorException>()),
    );
  });

  test('rejects commands when disconnected', () async {
    final client = SensorClient();
    addTearDown(client.dispose);
    await expectLater(client.ping(), throwsA(isA<SensorException>()));
  });
}

Future<T> _step<T>(String label, Future<T> future) => future.timeout(
      const Duration(seconds: 5),
      onTimeout: () => throw TimeoutException(label),
    );

Future<void> _settle() => Future<void>.delayed(const Duration(milliseconds: 150));
