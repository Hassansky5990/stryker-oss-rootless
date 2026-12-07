import 'dart:async';
import 'dart:io';

import 'package:http/http.dart' as http;

import '../core/errors/app_exception.dart';
import '../models/network_probe.dart';

class WebInspectorClient {
  const WebInspectorClient({http.Client? client}) : _client = client;

  final http.Client? _client;

  Future<WebProbeResult> inspect(Uri url, int timeoutMs) async {
    if (url.scheme != 'http' && url.scheme != 'https') {
      throw const InvalidInputException('Only HTTP and HTTPS URLs are supported');
    }
    final client = _client ?? http.Client();
    final ownsClient = _client == null;
    final stopwatch = Stopwatch()..start();
    var currentUrl = url;
    var redirectCount = 0;
    final notes = <String>[];
    var lastResponse = http.Response('', 599);
    try {
      while (redirectCount <= 3) {
        lastResponse = await client
            .get(
              currentUrl,
              headers: {'User-Agent': 'StrykerRootless/1.0 (+authorized-inspection)'},
            )
            .timeout(Duration(milliseconds: timeoutMs));
        final location = lastResponse.headers['location'] ?? lastResponse.headers['Location'];
        final isRedirect = lastResponse.statusCode == 301 ||
            lastResponse.statusCode == 302 ||
            lastResponse.statusCode == 303 ||
            lastResponse.statusCode == 307 ||
            lastResponse.statusCode == 308;
        if (isRedirect && location != null) {
          redirectCount++;
          notes.add('HTTP ${lastResponse.statusCode} -> $location');
          currentUrl = currentUrl.resolve(location);
          continue;
        }
        notes.add('Final HTTP ${lastResponse.statusCode}');
        break;
      }
      stopwatch.stop();
      final headers = <String, String>{
        for (final entry in lastResponse.headers.entries) entry.key.toLowerCase(): entry.value,
      };
      final findings = <WebHeaderFinding>[
        _headerFinding(
          'Strict-Transport-Security',
          headers['strict-transport-security'],
          isHttp: url.scheme == 'http',
        ),
        _headerFinding('X-Content-Type-Options', headers['x-content-type-options']),
        _headerFinding('X-Frame-Options', headers['x-frame-options']),
        _headerFinding('Referrer-Policy', headers['referrer-policy']),
        _headerFinding('Permissions-Policy', headers['permissions-policy']),
        if (currentUrl.scheme == 'https')
          headers['content-security-policy'] == null
              ? const WebHeaderFinding(
                  name: 'Content-Security-Policy',
                  status: WebHeaderStatus.notRecommended,
                  detail: 'Not sent — consider adding a strict policy for production endpoints',
                )
              : const WebHeaderFinding(
                  name: 'Content-Security-Policy',
                  status: WebHeaderStatus.passed,
                  detail: 'Sent — review the policy directives for your app',
                ),
      ];
      return WebProbeResult(
        url: url,
        status: lastResponse.statusCode,
        finalUrl: currentUrl,
        redirectCount: redirectCount,
        latencyMs: stopwatch.elapsedMilliseconds,
        headerFindings: findings,
        notes: notes,
      );
    } on SocketException {
      throw const EngineUnavailableException('Network unreachable');
    } on http.ClientException {
      throw const EngineUnavailableException('The endpoint could not be reached');
    } on TimeoutException {
      throw const OperationTimeoutException('Web endpoint timed out');
    } finally {
      if (ownsClient) client.close();
    }
  }

  WebHeaderFinding _headerFinding(String name, String? value, {bool isHttp = false}) {
    if (value == null) {
      if (name == 'Strict-Transport-Security' && isHttp) {
        return const WebHeaderFinding(
          name: 'Strict-Transport-Security',
          status: WebHeaderStatus.failed,
          detail: 'Endpoint uses plain HTTP; serve over HTTPS and add HSTS',
        );
      }
      return WebHeaderFinding(name: name, status: WebHeaderStatus.failed, detail: 'Header not present');
    }
    return WebHeaderFinding(
      name: name,
      status: WebHeaderStatus.passed,
      detail: value.length > 120 ? '${value.substring(0, 120)}…' : value,
    );
  }
}
