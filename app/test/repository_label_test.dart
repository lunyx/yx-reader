import 'package:flutter_test/flutter_test.dart';
import 'package:yx_reader/sources/sources_screen.dart';

void main() {
  test('repository label: owner/repo for GitHub links, otherwise the host', () {
    expect(repositoryLabel('https://raw.githubusercontent.com/some-owner/some-plugins/plugins/v3.0.0/.dist/plugins.min.json'), 'some-owner/some-plugins');
    expect(repositoryLabel('https://example.org/x/plugins.min.json'), 'example.org');
    expect(repositoryLabel('not a url'), 'not a url');
  });
}
