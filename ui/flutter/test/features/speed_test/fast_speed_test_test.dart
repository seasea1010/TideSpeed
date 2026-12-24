import 'package:flutter_test/flutter_test.dart';
import 'package:gopeed/features/speed_test/application/fast_speed_test.dart';

void main() {
  group('fast.com discovery helpers', () {
    test('extracts bundle name and token like the extension', () {
      expect(extractBundleName('<script src="app-abc_123.js"></script>'), 'app-abc_123.js');
      expect(extractBundleName('<html></html>'), isNull);
      expect(extractToken('x={token:"abc123"}'), 'abc123');
      expect(extractToken('token : "spaced"'), 'spaced');
      expect(extractToken('no token here'), isNull);
    });

    test('only accepts https nflxvideo targets', () {
      expect(isFastTarget('https://ipv4-c001.nflxvideo.net/speedtest'), isTrue);
      expect(isFastTarget('http://ipv4-c001.nflxvideo.net/speedtest'), isFalse);
      expect(isFastTarget('https://example.com/speedtest'), isFalse);
      expect(isFastTarget('https://nflxvideo.net.evil.example/speedtest'), isFalse);
      expect(isFastTarget('not a url'), isFalse);
    });

    test('builds range urls', () {
      expect(rangeUrl('https://a.nflxvideo.net/speedtest', 0), 'https://a.nflxvideo.net/speedtest/range/0-0');
      expect(
        rangeUrl('https://a.nflxvideo.net/speedtest/', 26214400),
        'https://a.nflxvideo.net/speedtest/range/0-26214400',
      );
    });
  });

  group('ping statistics', () {
    test('median and jitter', () {
      expect(medianOf([10, 30, 20]), 20);
      expect(medianOf([10, 20]), 15);
      expect(medianOf([]), 0);
      expect(jitterOf([10, 14, 12]), 3);
      expect(jitterOf([10]), 0);
    });
  });
}
