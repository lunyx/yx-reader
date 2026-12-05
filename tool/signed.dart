// Runs a command with the release signing key from 1Password, e.g. a release build.
// See docs/guides/phone-testing.md#signing.
//
// Usage (from the repository root):
//   dart run tool/signed.dart <command> [args...]
//   dart run tool/signed.dart flutter build apk --release --split-per-abi --target-platform android-arm64
//
// Reads tool/signing.env, resolves its op:// references with the 1Password CLI (`op`) and runs
// the command with them as environment variables; the command runs in app/ if it is `flutter`.
// The keystore is written to a temporary folder and deleted when the command ends.
//
// `op` signs in through the 1Password desktop app on a computer, or with a service account
// token in OP_SERVICE_ACCOUNT_TOKEN (CI).
import 'dart:io';

const _template = 'tool/signing.env';

Future<void> main(List<String> args) async {
  if (args.isEmpty) {
    stderr.writeln('Usage: dart run tool/signed.dart <command> [args...]');
    exit(64);
  }
  final template = File(_template);
  if (!template.existsSync()) {
    stderr.writeln('No $_template. Run this from the repository root.');
    exit(1);
  }

  final temp = Directory.systemTemp.createTempSync('yx-signing-');
  var code = 1;
  try {
    final env = <String, String>{};
    final read = <String, String>{}; // reference -> value: each is read once (the passwords share one)
    for (final (name, value) in _entries(template.readAsLinesSync())) {
      if (!value.startsWith('op://')) {
        env[name] = value;
      } else if (name.endsWith('_FILE')) {
        final path = '${temp.path}${Platform.pathSeparator}${value.split('/').last}';
        await _op(['read', value, '--out-file', path, '--force'], name);
        env[name] = path;
      } else {
        env[name] = read[value] ??= (await _op(['read', '--no-newline', value], name)).trim();
      }
    }
    stdout.writeln('Signing with ${env['YX_SIGNING_KEY_ALIAS'] ?? 'the key'} from 1Password.');

    final inApp = args.first == 'flutter';
    final process = await Process.start(args.first, args.skip(1).toList(),
        environment: env,
        workingDirectory: inApp ? 'app' : null,
        runInShell: Platform.isWindows,
        mode: ProcessStartMode.inheritStdio);
    code = await process.exitCode;
  } on _OpFailed catch (e) {
    stderr.writeln(e.message);
  } finally {
    temp.deleteSync(recursive: true);
  }
  exit(code);
}

/// `NAME=value` lines, skipping blanks and comments.
Iterable<(String, String)> _entries(List<String> lines) sync* {
  for (final line in lines.map((l) => l.trim())) {
    if (line.isEmpty || line.startsWith('#')) continue;
    final i = line.indexOf('=');
    if (i <= 0) continue;
    yield (line.substring(0, i).trim(), line.substring(i + 1).trim());
  }
}

/// Runs `op`; its output only when it succeeds. Never prints the output: it is a secret.
///
/// Started directly, not through a shell: the 1Password app approves `op` once per parent
/// process, and a shell per call (cmd on Windows) would ask for every value.
Future<String> _op(List<String> args, String name) async {
  final ProcessResult result;
  try {
    result = await Process.run('op', args);
  } on ProcessException {
    throw _OpFailed('The 1Password CLI (op) is not installed or not on PATH.');
  }
  if (result.exitCode != 0) {
    throw _OpFailed('Couldn\'t read $name from 1Password: ${(result.stderr as String).trim()}');
  }
  return result.stdout as String;
}

class _OpFailed implements Exception {
  _OpFailed(this.message);
  final String message;
}
