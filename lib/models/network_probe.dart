class DiscoveredHost {
  const DiscoveredHost({
    required this.address,
    this.hostName,
    this.latencyMs,
    required this.reachable,
  });

  final String address;
  final String? hostName;
  final int? latencyMs;
  final bool reachable;

  Map<String, Object?> toJson() => {
        'address': address,
        'hostName': hostName,
        'latencyMs': latencyMs,
        'reachable': reachable,
      };

  factory DiscoveredHost.fromJson(Map<String, Object?> json) => DiscoveredHost(
        address: json['address'] as String? ?? '',
        hostName: json['hostName'] as String?,
        latencyMs: json['latencyMs'] as int?,
        reachable: json['reachable'] == true,
      );
}

class PortProbeResult {
  const PortProbeResult({
    required this.host,
    required this.port,
    required this.open,
    this.latencyMs,
    this.service,
  });

  final String host;
  final int port;
  final bool open;
  final int? latencyMs;
  final String? service;

  Map<String, Object?> toJson() => {
        'host': host,
        'port': port,
        'open': open,
        'latencyMs': latencyMs,
        'service': service,
      };

  factory PortProbeResult.fromJson(Map<String, Object?> json) => PortProbeResult(
        host: json['host'] as String? ?? '',
        port: json['port'] as int? ?? 0,
        open: json['open'] == true,
        latencyMs: json['latencyMs'] as int?,
        service: json['service'] as String?,
      );
}

class WebProbeResult {
  const WebProbeResult({
    required this.url,
    required this.status,
    required this.finalUrl,
    required this.redirectCount,
    required this.latencyMs,
    required this.headerFindings,
    required this.notes,
  });

  final Uri url;
  final int? status;
  final Uri finalUrl;
  final int redirectCount;
  final int latencyMs;
  final List<WebHeaderFinding> headerFindings;
  final List<String> notes;

  int get passedCount => headerFindings.where((finding) => finding.status == WebHeaderStatus.passed).length;
  int get failedCount => headerFindings.where((finding) => finding.status == WebHeaderStatus.failed).length;
}

enum WebHeaderStatus { passed, failed, notRecommended }

class WebHeaderFinding {
  const WebHeaderFinding({
    required this.name,
    required this.status,
    required this.detail,
  });

  final String name;
  final WebHeaderStatus status;
  final String detail;
}
