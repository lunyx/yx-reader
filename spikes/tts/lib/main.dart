import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_pcm_sound/flutter_pcm_sound.dart';

import 'bench.dart';
import 'model_store.dart';
import 'models.dart';

void main() => runApp(const MaterialApp(home: Bench(), debugShowCheckedModeBanner: false));

/// Plays speech as it is made, through the phone's speaker.
class SpeakerSink implements PcmSink {
  @override
  Future<void> start(int sampleRate, void Function(int remainingFrames) onLowBuffer) async {
    await FlutterPcmSound.setLogLevel(LogLevel.none);
    await FlutterPcmSound.setup(sampleRate: sampleRate, channelCount: 1);
    await FlutterPcmSound.setFeedThreshold(sampleRate ~/ 5); // tell us when under 0.2 s is left
    FlutterPcmSound.setFeedCallback(onLowBuffer);
  }

  @override
  Future<void> feed(Int16List samples) =>
      FlutterPcmSound.feed(PcmArrayInt16(bytes: samples.buffer.asByteData(samples.offsetInBytes, samples.lengthInBytes)));

  @override
  Future<void> release() async {
    FlutterPcmSound.setFeedCallback(null);
    await FlutterPcmSound.release();
  }
}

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
  final _voice = <String, int>{for (final m in allModels) m.id: m.sid};
  var _piper = piperModels.first.id;
  var _pauses = const Pauses();
  var _tuning = const Tuning();
  final _rules = TextEditingController(text: 'Li Qi Ye = Lee Chee Yeh\nZhang Da Hu = Jahng Dah Hoo\nSan Gui Ye = Sahn Gway Yeh');
  final _past = <String>[]; // finished runs, newest first
  LiveRun? _run;
  var _threads = 2;
  var _chars = 1500;
  var _installing = false;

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
    final out = <String>[];
    var n = 0;
    for (final p in _paragraphs) {
      if (_chars != 0 && n >= _chars) break;
      out.add(respell(p, _rules.text));
      n += p.length;
    }
    return out;
  }

  int get _ruleCount => _rules.text.split('\n').where((l) => l.contains('=')).length;

  bool get _speaking => _run != null && !_run!.finished;

  Future<void> _install(ModelSpec m) async {
    setState(() => _installing = true);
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
    if (mounted) setState(() => _installing = false);
  }

  Future<void> _speak(ModelSpec m) async {
    final run = LiveRun(
      spec: m,
      sid: _voice[m.id]!,
      threads: _threads,
      paragraphs: _chosen,
      sink: SpeakerSink(),
      pauses: _pauses,
      tuning: _tuning,
      note: '$_ruleCount respellings',
    );
    run.addListener(() {
      if (!mounted) return;
      setState(() {});
    });
    setState(() => _run = run);
    await run.start(_store!.dirOf(m));
  }

  Future<void> _stop() async {
    final run = _run;
    if (run == null) return;
    await run.stop();
    _keep(run);
  }

  void _keep(LiveRun run) {
    if (run.audioSec == 0) return;
    final text = run.describe();
    if (_past.isEmpty || _past.first != text) setState(() => _past.insert(0, text));
  }

  @override
  void dispose() {
    _run?.stop();
    _rules.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final store = _store;
    final run = _run;
    if (run != null && run.finished && run.error == null && !run.stopped) {
      WidgetsBinding.instance.addPostFrameCallback((_) => _keep(run));
    }
    return Scaffold(
      appBar: AppBar(title: const Text('TTS benchmark')),
      body: store == null
          ? const Center(child: CircularProgressIndicator())
          : ListView(padding: const EdgeInsets.all(16), children: [
              Text('Emperor\'s Domination, chapter 1: ${_paragraphs.length} paragraphs, ${_paragraphs.fold<int>(0, (n, p) => n + p.length)} characters.'),
              const SizedBox(height: 8),
              Wrap(crossAxisAlignment: WrapCrossAlignment.center, spacing: 12, children: [
                const Text('Threads'),
                DropdownButton<int>(
                  value: _threads,
                  items: [for (final t in [1, 2, 4]) DropdownMenuItem(value: t, child: Text('$t'))],
                  onChanged: _speaking ? null : (v) => setState(() => _threads = v!),
                ),
                const Text('Text'),
                DropdownButton<int>(
                  value: _chars,
                  items: const [
                    DropdownMenuItem(value: 400, child: Text('first 400 chars')),
                    DropdownMenuItem(value: 1500, child: Text('first 1,500 chars')),
                    DropdownMenuItem(value: 5000, child: Text('first 5,000')),
                    DropdownMenuItem(value: 0, child: Text('whole chapter')),
                  ],
                  onChanged: _speaking ? null : (v) => setState(() => _chars = v!),
                ),
              ]),
              const Text('Speak plays the chapter as it is made, like a real reader would, and the numbers below count what that cost.'),
              if (_speaking) _live(run!),
              const SizedBox(height: 8),
              ExpansionTile(
                title: const Text('Pauses at punctuation'),
                subtitle: Text(_pauses.label),
                children: [
                  _slider('after a comma', _pauses.comma, 0, 1.5, (v) => _pauses = Pauses(comma: v, clause: _pauses.clause, sentence: _pauses.sentence, paragraph: _pauses.paragraph)),
                  _slider('after ; : — …', _pauses.clause, 0, 1.5, (v) => _pauses = Pauses(comma: _pauses.comma, clause: v, sentence: _pauses.sentence, paragraph: _pauses.paragraph)),
                  _slider('after . ! ?', _pauses.sentence, 0, 1.5, (v) => _pauses = Pauses(comma: _pauses.comma, clause: _pauses.clause, sentence: v, paragraph: _pauses.paragraph)),
                  _slider('after a paragraph', _pauses.paragraph, 0, 2.5, (v) => _pauses = Pauses(comma: _pauses.comma, clause: _pauses.clause, sentence: _pauses.sentence, paragraph: v)),
                  Align(alignment: Alignment.centerLeft, child: TextButton(onPressed: _speaking ? null : () => setState(() => _pauses = const Pauses()), child: const Text('Reset'))),
                ],
              ),
              ExpansionTile(
                title: const Text('Piper voice tuning'),
                subtitle: Text('noise ${_tuning.noise.toStringAsFixed(2)} / ${_tuning.noiseW.toStringAsFixed(2)}, length ${_tuning.length.toStringAsFixed(2)}'),
                children: [
                  _slider('voice variation', _tuning.noise, 0, 1, (v) => _tuning = Tuning(noise: v, noiseW: _tuning.noiseW, length: _tuning.length)),
                  _slider('timing variation', _tuning.noiseW, 0, 1, (v) => _tuning = Tuning(noise: _tuning.noise, noiseW: v, length: _tuning.length)),
                  _slider('length (higher is slower)', _tuning.length, 0.7, 1.4, (v) => _tuning = Tuning(noise: _tuning.noise, noiseW: _tuning.noiseW, length: v)),
                  Align(alignment: Alignment.centerLeft, child: TextButton(onPressed: _speaking ? null : () => setState(() => _tuning = const Tuning()), child: const Text('Reset'))),
                ],
              ),
              ExpansionTile(
                title: const Text('Pronunciations'),
                subtitle: Text('$_ruleCount respellings (one per line: name = how it sounds)'),
                children: [
                  TextField(controller: _rules, maxLines: null, enabled: !_speaking, onChanged: (_) => setState(() {}), decoration: const InputDecoration(border: OutlineInputBorder())),
                ],
              ),
              const SizedBox(height: 8),
              _piperCard(store),
              ExpansionTile(
                title: const Text('Other models (Kokoro, Kitten)'),
                children: [for (final m in models) _card(m, store)],
              ),
              if (_past.isNotEmpty) ...[
                const SizedBox(height: 20),
                Row(children: [
                  Expanded(child: Text('Finished runs', style: Theme.of(context).textTheme.titleLarge)),
                  OutlinedButton(onPressed: () => Clipboard.setData(ClipboardData(text: _past.join('\n\n'))), child: const Text('Copy all')),
                ]),
                for (final t in _past)
                  Card(
                    margin: const EdgeInsets.only(top: 12),
                    child: Padding(padding: const EdgeInsets.all(12), child: SelectableText(t, style: const TextStyle(fontFamily: 'monospace', fontSize: 12))),
                  ),
              ],
            ]),
    );
  }

  Widget _slider(String label, double value, double min, double max, void Function(double) set) => Row(children: [
        SizedBox(width: 130, child: Text(label)),
        Expanded(
          child: Slider(
            value: value.clamp(min, max),
            min: min,
            max: max,
            divisions: ((max - min) / 0.05).round(),
            label: value.toStringAsFixed(2),
            onChanged: _speaking ? null : (v) => setState(() => set(double.parse(v.toStringAsFixed(2)))),
          ),
        ),
        SizedBox(width: 40, child: Text(value.toStringAsFixed(2))),
      ]);

  Widget _piperCard(ModelStore store) {
    final spec = modelById(_piper);
    return Card(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(12, 12, 12, 0),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text('Piper voices', style: Theme.of(context).textTheme.titleMedium),
          DropdownButton<String>(
            isExpanded: true,
            value: _piper,
            items: [
              for (final m in piperModels) DropdownMenuItem(value: m.id, child: Text('${store.has(m) ? '✓ ' : ''}${m.title} · ${m.mb} MB')),
            ],
            onChanged: _speaking ? null : (v) => setState(() => _piper = v!),
          ),
          _card(spec, store, bare: true),
        ]),
      ),
    );
  }

  Widget _live(LiveRun run) => Card(
        margin: const EdgeInsets.only(top: 12),
        color: Theme.of(context).colorScheme.primaryContainer,
        child: Padding(
          padding: const EdgeInsets.all(12),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(run.firstSoundSec == 0 ? 'Loading ${run.spec.title}…' : 'Speaking: ${run.spec.title}, voice ${run.sid}', style: Theme.of(context).textTheme.titleMedium),
            if (run.firstSoundSec > 0)
              Text('${run.audioSec.toStringAsFixed(0)} s made in ${run.synthSec.toStringAsFixed(0)} s of work · CPU ${run.cpuSec.toStringAsFixed(0)} s · '
                  'paragraph ${run.paragraphsDone} of ${run.paragraphs.length} · gaps heard: ${run.gaps}'),
            const SizedBox(height: 8),
            FilledButton(onPressed: _stop, child: const Text('Stop')),
            if (run.error != null) Text('Error: ${run.error}', style: TextStyle(color: Theme.of(context).colorScheme.error)),
          ]),
        ),
      );

  Widget _card(ModelSpec m, ModelStore store, {bool bare = false}) {
    final installed = store.has(m);
    final thisOne = _speaking && _run!.spec.id == m.id;
    final body = Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          if (!bare) Text(m.title, style: Theme.of(context).textTheme.titleMedium),
          Text('${m.mb} MB download · ${m.license}', style: Theme.of(context).textTheme.bodySmall),
          if (_status[m.id] != null) Padding(padding: const EdgeInsets.only(top: 4), child: Text(_status[m.id]!)),
          if (_progress.containsKey(m.id)) LinearProgressIndicator(value: _progress[m.id]),
          const SizedBox(height: 8),
          Wrap(spacing: 8, crossAxisAlignment: WrapCrossAlignment.center, children: [
            if (!installed) FilledButton(onPressed: _installing || _speaking ? null : () => _install(m), child: const Text('Download')),
            if (installed) FilledButton(onPressed: _speaking || _installing ? null : () => _speak(m), child: Text(thisOne ? 'Speaking…' : 'Speak')),
            if (installed && m.maxVoice > 0) ...[
              const Text('Voice'),
              DropdownButton<int>(
                value: _voice[m.id],
                items: [for (var v = 0; v <= m.maxVoice; v++) DropdownMenuItem(value: v, child: Text('$v'))],
                onChanged: _speaking ? null : (v) => setState(() => _voice[m.id] = v!),
              ),
            ],
            if (installed)
              TextButton(
                onPressed: _speaking || _installing
                    ? null
                    : () async {
                        await store.remove(m);
                        setState(() => _status.remove(m.id));
                      },
                child: const Text('Delete'),
              ),
          ]),
    ]);
    if (bare) return body;
    return Card(margin: const EdgeInsets.only(top: 12), child: Padding(padding: const EdgeInsets.all(12), child: body));
  }
}
