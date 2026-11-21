import 'dart:typed_data';

import 'package:material_ui/material_ui.dart';

import '../core/image_size.dart';
import '../settings/app_settings.dart';
import 'content.dart';

/// An image in a chapter, by the reader's image setting: shown, a link to show
/// it, or nothing. Its space is reserved from the size the page or book gives
/// (else a portrait box), never taller than most of a screen, so layout and tap
/// paging hold still while it loads. Long-press opens it full screen.
class ReaderImage extends StatefulWidget {
  const ReaderImage({super.key, required this.block, required this.mode, required this.load, required this.color});
  final ImageBlock block;
  final ImageMode mode;
  final Future<Uint8List?> Function(String src) load;

  /// Text color, for the placeholder.
  final Color color;

  @override
  State<ReaderImage> createState() => _ReaderImageState();
}

class _ReaderImageState extends State<ReaderImage> {
  Future<Uint8List?>? _bytes;
  var _revealed = false;
  double? _sniffed;

  static const _unknownAspect = 3 / 4;

  double get _aspect => widget.block.aspect ?? _sniffed ?? _unknownAspect;

  void _start() {
    _bytes = widget.load(widget.block.src).then((b) {
      final size = b == null ? null : imageSize(b);
      if (mounted && size != null && size.height > 0 && widget.block.aspect == null) setState(() => _sniffed = size.width / size.height);
      return b;
    });
  }

  @override
  Widget build(BuildContext context) {
    if (widget.mode == ImageMode.hide) return const SizedBox.shrink();
    if (widget.mode == ImageMode.link && !_revealed) {
      return OutlinedButton.icon(
        onPressed: () => setState(() => _revealed = true),
        icon: const Icon(Icons.image_outlined),
        label: const Text('Show image'),
      );
    }
    if (_bytes == null) _start();
    return LayoutBuilder(builder: (context, c) {
      final width = c.maxWidth.isFinite ? c.maxWidth : MediaQuery.sizeOf(context).width;
      final height = (width / _aspect).clamp(0.0, MediaQuery.sizeOf(context).height * 0.8);
      return SizedBox(
        width: width,
        height: height,
        child: FutureBuilder<Uint8List?>(
          future: _bytes,
          builder: (context, snap) {
            if (snap.connectionState != ConnectionState.done) {
              return Center(child: SizedBox.square(dimension: 20, child: CircularProgressIndicator(strokeWidth: 2, color: widget.color.withValues(alpha: 0.5))));
            }
            final data = snap.data;
            if (data == null) {
              return InkWell(
                onTap: () => setState(_start), // tap to try again
                child: Center(child: Icon(Icons.broken_image_outlined, color: widget.color.withValues(alpha: 0.5))),
              );
            }
            return GestureDetector(
              onLongPress: () => showImageViewer(context, data),
              child: Image.memory(
                data,
                fit: BoxFit.contain,
                cacheWidth: (width * MediaQuery.devicePixelRatioOf(context)).round(),
                errorBuilder: (_, _, _) => Center(child: Icon(Icons.broken_image_outlined, color: widget.color.withValues(alpha: 0.5))),
              ),
            );
          },
        ),
      );
    });
  }
}

/// The image full screen; pinch to zoom, tap or Back to close.
Future<void> showImageViewer(BuildContext context, Uint8List data) => Navigator.of(context).push(MaterialPageRoute<void>(
      fullscreenDialog: true,
      builder: (_) => Scaffold(
        backgroundColor: Colors.black,
        appBar: AppBar(backgroundColor: Colors.black, foregroundColor: Colors.white),
        body: GestureDetector(
          onTap: () => Navigator.of(context).maybePop(),
          child: InteractiveViewer(
            maxScale: 8,
            child: Center(
              child: Image.memory(data, fit: BoxFit.contain, errorBuilder: (_, _, _) => const Icon(Icons.broken_image_outlined, color: Colors.white54, size: 48)),
            ),
          ),
        ),
      ),
    ));
