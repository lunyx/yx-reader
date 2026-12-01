import 'package:material_ui/material_ui.dart';

/// A novel's categories in its header: a label icon and the names, at most two
/// lines. When they don't all fit, it shows as many as fit and "+N" for the
/// rest; a single name too long for two lines is cut with "…". Just text:
/// categories are edited on the Edit screen, which lists them all.
class NovelCategoriesLine extends StatelessWidget {
  const NovelCategoriesLine({super.key, required this.names});
  final List<String> names;

  static const maxLines = 2;

  /// How many of [names] fit in [maxWidth] at [style], leaving room for "+N".
  static int fitting(
    List<String> names,
    TextStyle? style,
    double maxWidth,
    TextScaler scaler,
    TextDirection direction,
  ) {
    bool fits(String s) {
      final p = TextPainter(
        text: TextSpan(text: s, style: style),
        maxLines: maxLines,
        textDirection: direction,
        textScaler: scaler,
      )..layout(maxWidth: maxWidth);
      final ok = !p.didExceedMaxLines;
      p.dispose();
      return ok;
    }

    for (var shown = names.length; shown > 1; shown--) {
      final rest = names.length - shown;
      if (fits(names.take(shown).join(', ') + (rest > 0 ? '  +$rest' : ''))) return shown;
    }
    return 1; // at least one, cut with "…" if it alone is too long
  }

  @override
  Widget build(BuildContext context) {
    if (names.isEmpty) return const SizedBox.shrink();
    final style = Theme.of(context).textTheme.bodySmall;
    const iconSize = 16.0, gap = 4.0;
    return Semantics(
      label: 'Categories: ${names.join(', ')}',
      excludeSemantics: true,
      child: LayoutBuilder(
        builder: (context, c) {
          final shown = fitting(
            names,
            style,
            c.maxWidth - iconSize - gap,
            MediaQuery.textScalerOf(context),
            Directionality.of(context),
          );
          final rest = names.length - shown;
          return Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Padding(
                padding: const EdgeInsets.only(top: 1),
                child: Icon(
                  Icons.label_outline,
                  size: iconSize,
                  color: style?.color,
                ),
              ),
              const SizedBox(width: gap),
              Flexible(
                child: Text(
                  names.take(shown).join(', '),
                  style: style,
                  maxLines: maxLines,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
              if (rest > 0)
                Text('  +$rest', key: const ValueKey('more'), style: style),
            ],
          );
        },
      ),
    );
  }
}
