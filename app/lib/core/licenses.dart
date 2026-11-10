import 'package:flutter/foundation.dart';
import 'package:plugin_host/plugin_host.dart' show runtimeLicenses;

/// Adds the plugin runtime's bundled JavaScript (and the LNReader code our
/// helpers mirror) to Flutter's licenses page, which already lists the Dart
/// and Flutter packages. See THIRD_PARTY_NOTICES.md.
void registerBundledLicenses() {
  LicenseRegistry.addLicense(() => Stream.fromIterable([
        for (final l in runtimeLicenses)
          LicenseEntryWithLineBreaks(
            [l.name.startsWith('LNReader') ? 'LNReader' : '${l.name} (plugin runtime, JS)'],
            '${l.version.startsWith('http') ? '${l.name}\n${l.version}' : '${l.name} ${l.version}'}\n\n${l.text}',
          ),
      ]));
}
