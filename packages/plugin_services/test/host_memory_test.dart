import 'package:flutter_test/flutter_test.dart';
import 'package:plugin_services/src/host_memory.dart';

void main() {
  test('a host is remembered for its lifetime, per host, and can be forgotten or refreshed', () {
    var now = DateTime(2026, 11, 20, 12);
    final memory = HostMemory(const Duration(minutes: 10), () => now);
    expect(memory.has('a.example'), isFalse);

    memory.add('a.example');
    expect(memory.has('a.example'), isTrue);
    expect(memory.has('b.example'), isFalse, reason: 'per host');

    now = now.add(const Duration(minutes: 9));
    expect(memory.has('a.example'), isTrue);
    memory.add('a.example'); // seen again: the time starts over
    now = now.add(const Duration(minutes: 9));
    expect(memory.has('a.example'), isTrue);

    now = now.add(const Duration(minutes: 2));
    expect(memory.has('a.example'), isFalse, reason: 'ten minutes since it was last added');

    memory.add('b.example');
    memory.remove('b.example');
    expect(memory.has('b.example'), isFalse);
    memory.remove('never.example'); // nothing to forget: fine
  });
}
