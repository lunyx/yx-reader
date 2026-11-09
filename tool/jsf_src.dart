// Prints the path of jsf's native sources (used by tool/test.sh).
import 'dart:io';
import 'dart:isolate';

Future<void> main() async {
  final lib = await Isolate.resolvePackageUri(Uri.parse('package:jsf/jsf.dart'));
  if (lib == null) {
    stderr.writeln('package:jsf not found; run flutter pub get');
    exit(1);
  }
  stdout.write(lib.resolve('../src').toFilePath().replaceAll(RegExp(r'[/\\]$'), ''));
}
