// Connects adb to a phone with Wireless debugging on, installs the app, shows its log.
// See docs/guides/phone-testing.md.
//
// Usage (from the repository root):
//   dart run tool/phone.dart            find the phones on the LAN and `adb connect` to each
//   dart run tool/phone.dart install    connect, then install the arm64 release APK on every phone found (keeps app data)
//   dart run tool/phone.dart log        connect, then follow the app's log (Flutter's output) on the first phone found
//
// Why not adb's own discovery: on some Windows PCs `adb mdns services` hears nothing, while a
// direct mDNS query that asks the phone to answer this socket (the "QU" bit) is answered
// reliably. The answer's SRV record has the phone's current port, which changes every time
// Wireless debugging is turned on.
import 'dart:async';
import 'dart:io';
import 'dart:typed_data';

const _service = '_adb-tls-connect._tcp.local';
const _apk = 'app/build/app/outputs/flutter-apk/app-arm64-v8a-release.apk';

Future<void> main(List<String> args) async {
  final command = args.isEmpty ? 'connect' : args.first;
  if (!const {'connect', 'install', 'log'}.contains(command)) {
    stderr.writeln('Usage: dart run tool/phone.dart [connect|install|log]');
    exit(64);
  }
  if (command == 'install' && !File(_apk).existsSync()) {
    stderr.writeln('No APK at $_apk. Build it first: '
        'cd app && flutter build apk --release --split-per-abi --target-platform android-arm64');
    exit(1);
  }
  final adb = _findAdb();
  final serials = await _connect(adb);
  if (command == 'install') {
    final failed = <String>[];
    for (final serial in serials) {
      stdout.writeln('Installing on $serial');
      if (await _run(adb, ['-s', serial, 'install', '-r', _apk]) != 0) failed.add(serial);
    }
    if (serials.length > 1) {
      stdout.writeln(failed.isEmpty ? 'Installed on all ${serials.length} phones.' : 'Failed on ${failed.join(', ')}.');
    }
    exit(failed.isEmpty ? 0 : 1);
  }
  if (command == 'log') {
    if (serials.length > 1) stderr.writeln('Following the log of ${serials.first} only.');
    exit(await _run(adb, ['-s', serials.first, 'logcat', '-v', 'time', '-s', 'flutter']));
  }
}

/// Finds the phones and connects to each; returns the adb serials (ip:port)
/// it connected to. Exits if there are none.
Future<List<String>> _connect(String adb) async {
  await _dropDeadConnections(adb);
  final phones = await findPhones();
  if (phones.isEmpty) {
    stderr.writeln('No phone with Wireless debugging on was found on this network. '
        'Is it on, is the phone on the same network, and has this PC been paired (adb pair)?');
    exit(1);
  }
  final connected = <String>[];
  for (final MapEntry(key: name, value: address) in phones.entries) {
    stdout.writeln('$name at $address');
    final result = await Process.run(adb, ['connect', address]);
    final out = '${result.stdout}${result.stderr}'.trim();
    stdout.writeln(out);
    if (out.contains('connected to')) {
      connected.add(address);
    } else {
      stderr.writeln('adb could not connect to $address. If this PC was never paired with that phone, pair it first (see the guide).');
    }
  }
  if (connected.isEmpty) exit(1);
  return connected;
}

/// Disconnects wireless connections adb lists as offline. Wireless debugging picks a new port
/// each time it's turned on, and while adb holds the old, dead connection the phone isn't found.
Future<void> _dropDeadConnections(String adb) async {
  final devices = await Process.run(adb, ['devices']);
  for (final line in '${devices.stdout}'.split('\n')) {
    final parts = line.trim().split(RegExp(r'\s+'));
    if (parts.length >= 2 && parts[1] == 'offline' && parts[0].contains(':')) {
      await Process.run(adb, ['disconnect', parts[0]]);
      stdout.writeln('Dropped a dead connection to ${parts[0]}');
    }
  }
}

/// Phones advertising Android wireless debugging: instance name to `ip:port`.
/// The query is sent out of every LAN-facing IPv4 interface, so a virtual adapter
/// (Hyper-V, WSL, VPN) that the system prefers for multicast doesn't swallow it.
Future<Map<String, String>> findPhones({Duration wait = const Duration(seconds: 3)}) async {
  final found = <String, String>{};
  final sockets = <RawDatagramSocket>[];
  final query = _query(_service);
  for (final iface in await NetworkInterface.list(type: InternetAddressType.IPv4)) {
    for (final addr in iface.addresses) {
      if (addr.isLoopback || addr.isLinkLocal) continue;
      try {
        final s = await RawDatagramSocket.bind(addr, 0);
        s.setRawOption(RawSocketOption(RawSocketOption.levelIPv4, RawSocketOption.IPv4MulticastInterface, addr.rawAddress));
        s.listen((event) {
          if (event != RawSocketEvent.read) return;
          final d = s.receive();
          if (d == null) return;
          try {
            for (final (name, port) in _srvRecords(d.data)) {
              if (name.endsWith(_service)) found[name.split('.').first] = '${d.address.address}:$port';
            }
          } on RangeError {
            // A truncated or malformed packet from something else on the network.
          }
        });
        s.send(query, InternetAddress('224.0.0.251'), 5353);
        sockets.add(s);
      } on SocketException {
        // An interface that can't send multicast (a VPN, a disconnected adapter): skip it.
      }
    }
  }
  await Future<void>.delayed(wait);
  for (final s in sockets) {
    s.close();
  }
  return found;
}

/// An mDNS PTR query for [name] asking for a unicast answer (the QU bit).
Uint8List _query(String name) {
  final b = BytesBuilder()..add([0, 0, 0, 0, 0, 1, 0, 0, 0, 0, 0, 0]);
  for (final label in name.split('.')) {
    b
      ..addByte(label.length)
      ..add(label.codeUnits);
  }
  b.add([0, 0, 12, 0x80, 1]); // end of name, type PTR, class IN with the QU bit
  return b.toBytes();
}

/// The SRV records in an mDNS answer: (name, port).
Iterable<(String, int)> _srvRecords(Uint8List data) sync* {
  final view = ByteData.sublistView(data);
  final counts = [for (var i = 0; i < 4; i++) view.getUint16(4 + 2 * i)];
  var pos = 12;
  for (var i = 0; i < counts[0]; i++) {
    pos = _readName(data, pos).$2 + 4;
  }
  for (var i = 0; i < counts[1] + counts[2] + counts[3]; i++) {
    final (name, next) = _readName(data, pos);
    final type = view.getUint16(next);
    final length = view.getUint16(next + 8);
    final rdata = next + 10;
    if (type == 33) yield (name, view.getUint16(rdata + 4)); // priority, weight, port, target
    pos = rdata + length;
  }
}

/// A DNS name at [pos], following compression pointers; returns it and the position after it.
(String, int) _readName(Uint8List data, int pos) {
  final labels = <String>[];
  int? end;
  for (var hops = 0; hops < 64; hops++) {
    final n = data[pos];
    if (n == 0) return (labels.join('.'), end ?? pos + 1);
    if (n & 0xC0 == 0xC0) {
      end ??= pos + 2;
      pos = ((n & 0x3F) << 8) | data[pos + 1];
      continue;
    }
    labels.add(String.fromCharCodes(data, pos + 1, pos + 1 + n));
    pos += 1 + n;
  }
  throw RangeError('DNS name loops');
}

/// adb from PATH, ANDROID_HOME / ANDROID_SDK_ROOT, or the SDK's default place.
String _findAdb() {
  final exe = Platform.isWindows ? 'adb.exe' : 'adb';
  final sdks = [
    Platform.environment['ANDROID_HOME'],
    Platform.environment['ANDROID_SDK_ROOT'],
    if (Platform.isWindows) '${Platform.environment['LOCALAPPDATA']}\\Android\\Sdk',
    if (Platform.isMacOS) '${Platform.environment['HOME']}/Library/Android/sdk',
    if (Platform.isLinux) '${Platform.environment['HOME']}/Android/Sdk',
  ];
  for (final sdk in sdks.whereType<String>()) {
    final f = File('$sdk${Platform.pathSeparator}platform-tools${Platform.pathSeparator}$exe');
    if (f.existsSync()) return f.path;
  }
  return 'adb'; // hope it's on PATH
}

Future<int> _run(String exe, List<String> args) async {
  final p = await Process.start(exe, args, mode: ProcessStartMode.inheritStdio);
  return p.exitCode;
}
