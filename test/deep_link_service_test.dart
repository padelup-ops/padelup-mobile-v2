import 'package:flutter_test/flutter_test.dart';
import 'package:padel_up/services/deep_link_service.dart';

void main() {
  group('DeepLinkService.extractShareCode', () {
    String? parse(String input, {bool allowBareCode = false}) =>
        DeepLinkService.extractShareCode(input, allowBareCode: allowBareCode);

    test('reads verified https links, with or without www', () {
      expect(parse('https://www.padel-up.io/match/share/AB12CD34'), 'AB12CD34');
      expect(parse('https://padel-up.io/match/share/AB12CD34'), 'AB12CD34');
      expect(parse('https://www.padel-up.io/match/share/AB12CD34/'), 'AB12CD34');
      expect(parse('https://www.padel-up.io/match/share/AB12CD34?utm_source=whatsapp'), 'AB12CD34');
    });

    test('reads the app scheme used by the web join page', () {
      expect(parse('io.padel-up://match/share/AB12CD34'), 'AB12CD34');
    });

    test('upper-cases the code', () {
      expect(parse('https://www.padel-up.io/match/share/ab12cd34'), 'AB12CD34');
    });

    test('finds a link inside a shared message', () {
      expect(
        parse('Rejoins mon match ! https://www.padel-up.io/match/share/AB12CD34 à samedi'),
        'AB12CD34',
      );
    });

    test('ignores other sites, schemes and paths', () {
      expect(parse('https://evil.example/match/share/AB12CD34'), isNull);
      expect(parse('padelup://match/share/AB12CD34'), isNull);
      expect(parse('https://www.padel-up.io/matches'), isNull);
      expect(parse(''), isNull);
    });

    test('accepts a bare code only when asked to', () {
      expect(parse('AB12CD34'), isNull);
      expect(parse('AB12CD34', allowBareCode: true), 'AB12CD34');
      expect(parse('ab12cd34', allowBareCode: true), 'AB12CD34');
      expect(parse('hello world', allowBareCode: true), isNull);
      expect(parse('123456', allowBareCode: true), isNull);
    });
  });

  test('share links use the verified www host', () {
    expect(DeepLinkService.shareUrl('AB12CD34'), 'https://www.padel-up.io/match/share/AB12CD34');
  });
}
