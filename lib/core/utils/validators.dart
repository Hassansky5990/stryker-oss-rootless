import '../errors/app_exception.dart';

final RegExp _hostnamePattern = RegExp(
  r'^(?=.{1,253}$)(?!-)[A-Za-z0-9-]{1,63}(?<!-)(\.(?!-)[A-Za-z0-9-]{1,63}(?<!-))*\.?$',
);

String? validateHost(String? value) {
  final host = value?.trim() ?? '';
  if (host.isEmpty) return 'Enter a hostname or IPv4 address';
  if (host.length > 253) return 'Hostname is too long';
  if (_isIpv4(host)) return null;
  if (RegExp(r'^\d{1,3}(\.\d{1,3}){3}$').hasMatch(host)) {
    return 'Enter a valid IPv4 address';
  }
  if (!_hostnamePattern.hasMatch(host)) return 'Enter a valid hostname or IPv4 address';
  return null;
}

String? validateCidr(String? value) {
  final input = value?.trim() ?? '';
  final parts = input.split('/');
  if (parts.length != 2) return 'Use CIDR notation, for example 192.168.1.0/24';
  if (!_isIpv4(parts[0])) return 'Enter a valid IPv4 CIDR range';
  final prefix = int.tryParse(parts[1]);
  if (prefix == null || prefix < 24 || prefix > 32) {
    return 'Use /24 or smaller ranges (max 254 hosts)';
  }
  final octets = parts[0].split('.').map(int.parse).toList();
  final mask = prefix == 32 ? 0xffffffff : (0xffffffff << (32 - prefix)) & 0xffffffff;
  final address = (octets[0] << 24) | (octets[1] << 16) | (octets[2] << 8) | octets[3];
  if ((address & mask) != address) return 'Use the network address as the CIDR base';
  return null;
}

String? validateUrl(String? value) {
  final input = value?.trim() ?? '';
  if (input.isEmpty) return 'Enter an HTTP or HTTPS URL';
  Uri uri;
  try {
    uri = Uri.parse(input);
  } on FormatException {
    return 'Enter a valid URL';
  }
  if (uri.scheme != 'http' && uri.scheme != 'https') {
    return 'Only HTTP and HTTPS URLs are supported';
  }
  if (uri.host.isEmpty || validateHost(uri.host) != null) {
    return 'Enter a valid hostname';
  }
  if (uri.userInfo.isNotEmpty) return 'Credentials in URLs are not supported';
  if (input.length > 2048) return 'URL is too long';
  return null;
}

String? validatePorts(String? value) {
  final ports = parsePorts(value);
  if (ports == null) return 'Enter 1–100 comma-separated ports from 1 to 65535';
  return null;
}

List<int>? parsePorts(String? value) {
  final input = value?.trim() ?? '';
  if (input.isEmpty) return null;
  final parts = input.split(RegExp(r'[,\s]+')).where((part) => part.isNotEmpty).toList();
  if (parts.isEmpty) return null;
  final ports = <int>{};
  for (final part in parts) {
    final port = int.tryParse(part);
    if (port == null || port < 1 || port > 65535) return null;
    ports.add(port);
  }
  if (ports.length > 100) return null;
  return ports.toList()..sort();
}

bool _isIpv4(String value) {
  final parts = value.split('.');
  if (parts.length != 4) return false;
  for (final part in parts) {
    if (!RegExp(r'^\d{1,3}$').hasMatch(part)) return false;
    if (int.parse(part) > 255) return false;
  }
  return true;
}

/// Splits a terminal command line into argv without invoking a shell.
/// Supports single and double quotes plus backslash escaping.
List<String> parseCommandLine(String input) {
  if (input.trim().isEmpty) throw const InvalidInputException('Command is empty');
  if (input.length > 2048) throw const InvalidInputException('Command is too long');
  final result = <String>[];
  final buffer = StringBuffer();
  String? quote;
  var escaped = false;
  var hasToken = false;

  for (final rune in input.runes) {
    final char = String.fromCharCode(rune);
    if (escaped) {
      buffer.write(char);
      escaped = false;
      hasToken = true;
      continue;
    }
    if (char == '\\' && quote != "'") {
      escaped = true;
      hasToken = true;
      continue;
    }
    if (quote != null) {
      if (char == quote) {
        quote = null;
      } else {
        buffer.write(char);
      }
      hasToken = true;
      continue;
    }
    if (char == "'" || char == '"') {
      quote = char;
      hasToken = true;
    } else if (RegExp(r'\s').hasMatch(char)) {
      if (hasToken) {
        result.add(buffer.toString());
        buffer.clear();
        hasToken = false;
      }
    } else {
      buffer.write(char);
      hasToken = true;
    }
  }
  if (escaped || quote != null) {
    throw const InvalidInputException('Command contains an unfinished escape or quote');
  }
  if (hasToken) result.add(buffer.toString());
  if (result.isEmpty || result.length > 64) {
    throw const InvalidInputException('Command must contain between 1 and 64 arguments');
  }
  return result;
}
