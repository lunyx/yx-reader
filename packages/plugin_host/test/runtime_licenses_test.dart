import 'package:flutter_test/flutter_test.dart';
import 'package:plugin_host/plugin_host.dart';

void main() {
  test('every bundled package has its license text; LNReader is credited', () {
    expect(runtimeLicenses, isNotEmpty);
    for (final l in runtimeLicenses) {
      expect(l.text.trim(), isNotEmpty, reason: l.name);
      expect(l.license, isNot('unknown'), reason: l.name);
    }
    final names = runtimeLicenses.map((l) => l.name).toSet();
    expect(names, containsAll(['cheerio', 'htmlparser2', 'dayjs', 'protobufjs', '@noble/ciphers', 'urlencode', 'buffer']));
    final lnreader = runtimeLicenses.firstWhere((l) => l.name.startsWith('LNReader'));
    expect(lnreader.text, contains('Copyright (c) 2021 Rajarshee Chatterjee'));
    expect(runtimeLicenses.firstWhere((l) => l.name == 'boolbase').text, startsWith('ISC License'),
        reason: 'standard text for a package without a license file');
  });
}
