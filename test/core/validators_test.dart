import 'package:flutter_test/flutter_test.dart';
import 'package:stryker_rootless/core/errors/app_exception.dart';
import 'package:stryker_rootless/core/utils/validators.dart';

void main() {
  group('validateHost', () {
    test('accepts IPv4 and hostnames', () {
      expect(validateHost('192.168.1.1'), isNull);
      expect(validateHost('example.com'), isNull);
      expect(validateHost('localhost'), isNull);
    });

    test('rejects empty, malformed and out-of-range values', () {
      expect(validateHost(''), isNotNull);
      expect(validateHost('bad host'), isNotNull);
      expect(validateHost('256.1.1.1'), isNotNull);
      expect(validateHost('-leading.example'), isNotNull);
    });
  });

  group('validateCidr', () {
    test('accepts network-aligned ranges', () {
      expect(validateCidr('192.168.1.0/24'), isNull);
      expect(validateCidr('10.0.0.0/25'), isNull);
      expect(validateCidr('172.16.0.0/24'), isNull);
      expect(validateCidr('192.168.1.5/32'), isNull);
    });

    test('rejects host bits, bad prefixes and non-IPv4 input', () {
      expect(validateCidr('192.168.1.1/24'), isNotNull);
      expect(validateCidr('10.0.0.0/23'), isNotNull);
      expect(validateCidr('10.0.0.0/8'), isNotNull);
      expect(validateCidr('10.0.0.0/33'), isNotNull);
      expect(validateCidr('example.com/24'), isNotNull);
      expect(validateCidr('10.0.0.0'), isNotNull);
    });
  });

  group('validateUrl', () {
    test('accepts http and https', () {
      expect(validateUrl('https://example.com'), isNull);
      expect(validateUrl('http://192.168.1.1:8080/path'), isNull);
    });

    test('rejects other schemes and credentials', () {
      expect(validateUrl('ftp://example.com'), isNotNull);
      expect(validateUrl('https://user:pass@example.com'), isNotNull);
      expect(validateUrl('not a url'), isNotNull);
      expect(validateUrl(''), isNotNull);
    });
  });

  group('parsePorts', () {
    test('parses, deduplicates and sorts', () {
      expect(parsePorts('443, 80,443'), [80, 443]);
      expect(parsePorts('22 80 8080'), [22, 80, 8080]);
    });

    test('rejects invalid and oversized lists', () {
      expect(parsePorts('0'), isNull);
      expect(parsePorts('65536'), isNull);
      expect(parsePorts('abc'), isNull);
      expect(parsePorts(''), isNull);
      expect(parsePorts(List.generate(101, (index) => '${index + 1}').join(',')), isNull);
    });
  });

  group('parseCommandLine', () {
    test('splits arguments without invoking a shell', () {
      expect(parseCommandLine('ls -la'), ['ls', '-la']);
      expect(parseCommandLine('echo "hello world"'), ['echo', 'hello world']);
      expect(parseCommandLine(r"printf 'a b'"), ['printf', 'a b']);
      expect(parseCommandLine(r'echo hello\ world'), ['echo', 'hello world']);
    });

    test('rejects empty, unterminated and oversized input', () {
      expect(() => parseCommandLine('   '), throwsA(isA<InvalidInputException>()));
      expect(() => parseCommandLine('echo "unterminated'), throwsA(isA<InvalidInputException>()));
      expect(() => parseCommandLine('echo trailing\\'), throwsA(isA<InvalidInputException>()));
      expect(
        () => parseCommandLine(List.generate(65, (index) => 'a$index').join(' ')),
        throwsA(isA<InvalidInputException>()),
      );
    });
  });
}
