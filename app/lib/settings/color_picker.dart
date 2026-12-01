import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';

import 'app_settings.dart';

/// Hue / saturation / brightness sliders, a hex field and a live preview
/// against [against] (with its contrast ratio). Returns the picked color.
Future<Color?> pickColor(BuildContext context, {required String title, required Color initial, required Color against, required bool isBackground}) =>
    showDialog<Color>(
      context: context,
      builder: (_) => _ColorPickerDialog(title: title, initial: initial, against: against, isBackground: isBackground),
    );

class _ColorPickerDialog extends StatefulWidget {
  const _ColorPickerDialog({required this.title, required this.initial, required this.against, required this.isBackground});
  final String title;
  final Color initial, against;
  final bool isBackground;
  @override
  State<_ColorPickerDialog> createState() => _ColorPickerDialogState();
}

class _ColorPickerDialogState extends State<_ColorPickerDialog> {
  late HSVColor _hsv = HSVColor.fromColor(widget.initial);
  late final _hex = TextEditingController(text: _hexOf(widget.initial));

  static String _hexOf(Color c) => (c.toARGB32() & 0xFFFFFF).toRadixString(16).padLeft(6, '0').toUpperCase();

  void _set(HSVColor v) => setState(() {
        _hsv = v;
        _hex.text = _hexOf(v.toColor());
      });

  @override
  Widget build(BuildContext context) {
    final color = _hsv.toColor();
    final bg = widget.isBackground ? color : widget.against;
    final fg = widget.isBackground ? widget.against : color;
    final ratio = contrastRatio(bg, fg);
    Widget slider(String label, double value, double max, ValueChanged<double> onChanged, List<Color> track) => Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(label, style: Theme.of(context).textTheme.labelMedium),
            Container(
              height: 8,
              margin: const EdgeInsets.symmetric(horizontal: 24),
              decoration: BoxDecoration(borderRadius: BorderRadius.circular(4), gradient: LinearGradient(colors: track)),
            ),
            Slider(value: value, max: max, onChanged: onChanged),
          ],
        );
    return AlertDialog(
      title: Text(widget.title),
      content: SingleChildScrollView(
        child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(color: bg, borderRadius: BorderRadius.circular(8), border: Border.all(color: Theme.of(context).dividerColor)),
            child: Text('The young master looked at the ancient sect and smiled.', style: TextStyle(color: fg, fontSize: 16, height: 1.5)),
          ),
          const SizedBox(height: 4),
          Text('Contrast ${ratio.toStringAsFixed(1)}:1${ratio < 4.5 ? ' · low, may be hard to read' : ''}',
              style: Theme.of(context).textTheme.bodySmall?.copyWith(color: ratio < 4.5 ? Theme.of(context).colorScheme.error : null)),
          const SizedBox(height: 12),
          slider('Hue', _hsv.hue, 360, (v) => _set(_hsv.withHue(v)),
              [for (var h = 0; h <= 360; h += 60) HSVColor.fromAHSV(1, h.toDouble(), 1, 1).toColor()]),
          slider('Saturation', _hsv.saturation, 1, (v) => _set(_hsv.withSaturation(v)),
              [_hsv.withSaturation(0).toColor(), _hsv.withSaturation(1).toColor()]),
          slider('Brightness', _hsv.value, 1, (v) => _set(_hsv.withValue(v)),
              [_hsv.withValue(0).toColor(), _hsv.withValue(1).toColor()]),
          TextField(
            controller: _hex,
            decoration: const InputDecoration(prefixText: '#', labelText: 'Hex', isDense: true, border: OutlineInputBorder()),
            inputFormatters: [FilteringTextInputFormatter.allow(RegExp('[0-9a-fA-F]')), LengthLimitingTextInputFormatter(6)],
            onChanged: (v) {
              if (v.length == 6) setState(() => _hsv = HSVColor.fromColor(Color(0xFF000000 | int.parse(v, radix: 16))));
            },
          ),
        ]),
      ),
      actions: [
        TextButton(onPressed: () => Navigator.pop(context), child: const Text('Cancel')),
        FilledButton(onPressed: () => Navigator.pop(context, color), child: const Text('Use')),
      ],
    );
  }
}
