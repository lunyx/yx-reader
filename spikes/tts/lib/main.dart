import 'package:audioplayers/audioplayers.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:path_provider/path_provider.dart';

import 'bench.dart';
import 'model_store.dart';
import 'models.dart';

void main() => runApp(const MaterialApp(home: Bench(), debugShowCheckedModeBanner: false));

class Bench extends StatefulWidget {
  const Bench({super.key});
  @override
  State<Bench> createState() => _BenchState();
}

class _BenchState extends State<Bench> {
  ModelStore? _store;
  List<String> _paragraphs = const [];
  final _status = <String, String>{};
  final _progress = <String, double?>{};
  final _results = <String, BenchResult>{};
  final _player = AudioPlayer();
  String? _playing;
  var _threads = 2;
  var _chars = 1500;
  var _busy = false;

  @override
  void initState() {
    super.initState();
    _init();
  }

  Future<void> _init() async {
    final store = await ModelStore.open();
    final text = await rootBundle.loadString('assets/chapter1.txt');
    if (!mounted) return;
    setState(() {
      _store = store;
      _paragraphs = [for (final p in text.split('\n')) if (p.trim().isNotEmpty) p.trim()];
    });
  }

  List<String> get _chosen {
    if (_chars == 0) return _paragraphs;
    final out = <String>[];
    var n = 0;
    for (final p in _paragraphs) {
      if (n >= _chars) break;
      out.add(p);
      n += p.length;
    }
    return out;
  }

  Future<void> _install(ModelSpec m) async {
    setState(() => _busy = true);
    try {
      await _store!.install(m, (s, p) {
        if (mounted) {
          setState(() {
            _status[m.id] = s;
            _progress[m.id] = p;
          });
        }
      });
      _status[m.id] = 'Ready';
    } on Object catch (e) {
      _status[m.id] = 'Failed: $e';
    }
    _progress.remove(m.id);
    if (mounted) setState(() => _busy = false);
  }

  Future<void> _run(ModelSpec m) async {
    setState(() {
      _busy = true;
      _status[m.id] = 'Running…';
    });
    try {
      final tmp = await getTemporaryDirectory();
      final result = await runBench(BenchRequest(
        modelId: m.id,
        modelDir: _store!.dirOf(m),
        threads: _threads,
        paragraphs: _chosen,
        wavPath: '${tmp.path}/${m.id}.wav',
      ));
      _results[m.id] = result;
      _status[m.id] = 'Done';
    } on Object catch (e) {
      _status[m.id] = 'Failed: $e';
    }
    if (mounted) setState(() => _busy = false);
  }

  Future<void> _runAll() async {
    for (final m in models) {
      if (_store!.has(m)) await _run(m);
    }
  }

  Future<void> _play(ModelSpec m) async {
    final r = _results[m.id];
    if (r == null) return;
    if (_playing == m.id) {
      await _player.stop();
      setState(() => _playing = null);
      return;
    }
    setState(() => _playing = m.id);
    _player.onPlayerComplete.first.then((_) {
      if (mounted) setState(() => _playing = null);
    });
    await _player.play(DeviceFileSource(r.wavPath));
  }

  String get _report => [
        'TTS benchmark: Emperor\'s Domination chapter 1, ${_chosen.length} paragraphs',
        for (final m in models)
          if (_results[m.id] != null) '\n${_results[m.id]!.describe(m)}',
      ].join('\n');

  @override
  void dispose() {
    _player.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final store = _store;
    return Scaffold(
      appBar: AppBar(title: const Text('TTS benchmark')),
      body: store == null
          ? const Center(child: CircularProgressIndicator())
          : ListView(padding: const EdgeInsets.all(16), children: [
              Text('Emperor\'s Domination, chapter 1: ${_paragraphs.length} paragraphs, ${_paragraphs.fold<int>(0, (n, p) => n + p.length)} characters.'),
              const SizedBox(height: 12),
              Row(children: [
                const Text('Threads '),
                DropdownButton<int>(
                  value: _threads,
                  items: [for (final t in [1, 2, 4]) DropdownMenuItem(value: t, child: Text('$t'))],
                  onChanged: _busy ? null : (v) => setState(() => _threads = v!),
                ),
                const SizedBox(width: 24),
                const Text('Text '),
                DropdownButton<int>(
                  value: _chars,
                  items: const [
                    DropdownMenuItem(value: 1500, child: Text('first 1,500 chars')),
                    DropdownMenuItem(value: 5000, child: Text('first 5,000')),
                    DropdownMenuItem(value: 0, child: Text('whole chapter')),
                  ],
                  onChanged: _busy ? null : (v) => setState(() => _chars = v!),
                ),
              ]),
              Row(children: [
                FilledButton(onPressed: _busy ? null : _runAll, child: const Text('Run all downloaded')),
                const SizedBox(width: 12),
                OutlinedButton(
                  onPressed: _results.isEmpty ? null : () => Clipboard.setData(ClipboardData(text: _report)),
                  child: const Text('Copy results'),
                ),
              ]),
              const SizedBox(height: 8),
              for (final m in models) _card(m, store),
            ]),
    );
  }

  Widget _card(ModelSpec m, ModelStore store) {
    final r = _results[m.id];
    final installed = store.has(m);
    return Card(
      margin: const EdgeInsets.only(top: 12),
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(m.title, style: Theme.of(context).textTheme.titleMedium),
          Text('${m.mb} MB download · ${m.license} · ${m.voice}', style: Theme.of(context).textTheme.bodySmall),
          if (_status[m.id] != null) Padding(padding: const EdgeInsets.only(top: 4), child: Text(_status[m.id]!)),
          if (_progress.containsKey(m.id)) LinearProgressIndicator(value: _progress[m.id]),
          const SizedBox(height: 8),
          Wrap(spacing: 8, children: [
            if (!installed) FilledButton(onPressed: _busy ? null : () => _install(m), child: const Text('Download')),
            if (installed) FilledButton(onPressed: _busy ? null : () => _run(m), child: const Text('Run')),
            if (r != null) OutlinedButton(onPressed: () => _play(m), child: Text(_playing == m.id ? 'Stop' : 'Play sample')),
            if (installed) TextButton(onPressed: _busy ? null : () async { await store.remove(m); setState(() { _results.remove(m.id); _status.remove(m.id); }); }, child: const Text('Delete')),
          ]),
          if (r != null) Padding(padding: const EdgeInsets.only(top: 8), child: SelectableText(r.describe(m), style: const TextStyle(fontFamily: 'monospace', fontSize: 12))),
        ]),
      ),
    );
  }
}
