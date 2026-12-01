import 'package:flutter_test/flutter_test.dart';
import 'package:yx_reader/core/webview_cookie_store.dart';

void main() {
  test('WebView cookies win over stale jar cookies of the same name', () {
    final merged = mergeCookies(
      [(name: 'cf_clearance', value: 'old'), (name: 'sid', value: 'a')],
      [(name: 'cf_clearance', value: 'new')],
    );
    expect(merged.where((c) => c.name == 'cf_clearance').map((c) => c.value), ['new']);
    expect(merged.any((c) => c.name == 'sid'), isTrue);
  });
}
