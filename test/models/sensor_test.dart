import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:stryker_rootless/models/sensor.dart';

void main() {
  group('parseSensorEvent', () {
    test('parses a hello', () {
      final event = parseSensorEvent(
        jsonEncode({
          'type': 'hello_ok',
          'iface': 'wlan1',
          'monitor': true,
          'injection': true,
          'channels': [1, 6, 11, 999],
        }),
      );
      expect(event, isA<SensorHello>());
      final hello = event! as SensorHello;
      expect(hello.capabilities.interfaceName, 'wlan1');
      expect(hello.capabilities.monitor, isTrue);
      expect(hello.capabilities.channels, [1, 6, 11]);
    });

    test('parses a frame', () {
      final event = parseSensorEvent(
        jsonEncode({
          'type': 'frame',
          'channel': 6,
          'rssi': -42,
          'len': 24,
          'data': '80000000ffffffffffff00112233445566778899aabb0000',
        }),
      );
      expect(event, isA<SensorFrameEvent>());
      final frame = (event! as SensorFrameEvent).frame;
      expect(frame.channel, 6);
      expect(frame.rssi, -42);
      expect(frame.length, 24);
      expect(frame.summary, contains('Beacon'));
      expect(frame.summary, contains('00:11:22:33:44:55'));
    });

    test('drops malformed frame data but keeps the event', () {
      final event = parseSensorEvent('{"type":"frame","data":"not-hex","channel":1}');
      expect(event, isA<SensorFrameEvent>());
      expect((event! as SensorFrameEvent).frame.dataHex, isEmpty);
    });

    test('parses status, error, injection and pong', () {
      final status =
          parseSensorEvent('{"type":"status","message":"ok","monitor":true,"channel":11}')!
              as SensorStatusEvent;
      expect(status.monitorActive, isTrue);
      expect(status.channel, 11);
      expect(parseSensorEvent('{"type":"error","message":"nope"}'), isA<SensorErrorEvent>());
      expect(parseSensorEvent('{"type":"inject_ok","count":3}'), isA<SensorInjectEvent>());
      expect(parseSensorEvent('{"type":"pong"}'), isA<SensorPongEvent>());
    });

    test('returns null for invalid input', () {
      expect(parseSensorEvent(''), isNull);
      expect(parseSensorEvent('not json'), isNull);
      expect(parseSensorEvent('{"type":"unknown"}'), isNull);
      expect(parseSensorEvent('{"type":"frame"}'), isA<SensorFrameEvent>());
      expect(parseSensorEvent('[1,2,3]'), isNull);
    });
  });

  group('SensorState', () {
    test('copies and clears fields', () {
      const state = SensorState(error: 'boom', monitorActive: true, channel: 6);
      final cleared = state.copyWith(clearError: true, monitorActive: false);
      expect(cleared.error, isNull);
      expect(cleared.monitorActive, isFalse);
      expect(cleared.channel, 6);
      expect(cleared.isConnected, isFalse);
    });
  });
}
