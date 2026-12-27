/// VCTCrypt - File Selection Card
/// Displays file state, handles tap + drag-and-drop on desktop

import 'package:desktop_drop/desktop_drop.dart';
import 'package:flutter/widgets.dart';
import 'package:path/path.dart' as p;

import '../platform/vfs.dart';
import '../ui/vct_ui.dart';

class FileSelectionCard extends StatefulWidget {
  final String? filePath;

  /// v1.3.0: when non-null, the card shows "selected" state with this
  /// label instead of a single file name (batch mode).
  final String? multiLabel;
  final String hint;
  final Glyph icon;
  final VoidCallback onTap;
  final ValueChanged<String> onFileDropped;

  const FileSelectionCard({
    super.key,
    this.filePath,
    this.multiLabel,
    required this.hint,
    this.icon = VctGlyphs.upload_file,
    required this.onTap,
    required this.onFileDropped,
  });

  @override
  State<FileSelectionCard> createState() => _FileSelectionCardState();
}

class _FileSelectionCardState extends State<FileSelectionCard> {
  bool _isDragging = false;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final hasFile = widget.filePath != null && widget.filePath!.isNotEmpty;
    final isMulti = widget.multiLabel != null;
    final selected = hasFile || isMulti;
    final fileName = hasFile ? p.basename(widget.filePath!) : null;

    final scheme = theme.colorScheme;
    final glass = LiquidGlassScope.of(context);
    final tint = _isDragging
        ? scheme.primaryContainer
        : selected
            ? scheme.secondaryContainer
            : null;
    final style = vctGlassStyle(scheme, tint: tint);
    final shadows = [
      BoxShadow(
        color: scheme.shadow.withValues(alpha: 0.14),
        blurRadius: 22,
        offset: const Offset(0, 8),
      ),
    ];

    final content = PressRegion(
      onTap: widget.onTap,
      shape: AppShape.all(AppCorner.xl),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 200),
        constraints: const BoxConstraints(minHeight: 130),
        padding: const EdgeInsets.all(24),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(AppCorner.xl),
          border: _isDragging
              ? Border.all(color: scheme.primary, width: 2)
              : null,
        ),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            GlyphIcon(
              selected ? VctGlyphs.check_circle_rounded : widget.icon,
              size: 48,
              color: selected
                  ? scheme.primary
                  : scheme.onSurfaceVariant,
            ),
            const SizedBox(height: 12),
            if (hasFile) ...[
              Text(
                fileName!,
                style: theme.textTheme.titleSmall?.copyWith(
                  fontWeight: FontWeight.w600,
                  color: scheme.onSurface,
                ),
                textAlign: TextAlign.center,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
              ),
              const SizedBox(height: 4),
              Text(
                widget.filePath!,
                style: theme.textTheme.bodySmall?.copyWith(
                  color: scheme.onSurfaceVariant,
                ),
                textAlign: TextAlign.center,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
            ] else if (isMulti) ...[
              Text(
                widget.multiLabel!,
                style: theme.textTheme.titleSmall?.copyWith(
                  fontWeight: FontWeight.w600,
                  color: scheme.onSurface,
                ),
                textAlign: TextAlign.center,
              ),
            ] else ...[
              Text(
                widget.hint,
                style: theme.textTheme.bodyMedium?.copyWith(
                  color: scheme.onSurfaceVariant,
                ),
                textAlign: TextAlign.center,
              ),
            ],
          ],
        ),
      ),
    );

    return DropTarget(
      onDragEntered: (_) => setState(() => _isDragging = true),
      onDragExited: (_) => setState(() => _isDragging = false),
      onDragDone: (details) {
        if (details.files.isNotEmpty) {
          final file = details.files.first;
          importDroppedFile(file.path, file.name).then((path) {
            if (path != null && mounted) widget.onFileDropped(path);
          });
        }
        setState(() => _isDragging = false);
      },
      child: glass
          ? LiquidGlass(
              style: style,
              borderRadius: AppRadius.xl,
              shadows: shadows,
              child: content,
            )
          : DecoratedBox(
              decoration: BoxDecoration(
                color: tint ?? scheme.surfaceContainerLow,
                borderRadius: AppRadius.xl,
                border: Border.all(
                  color: scheme.outlineVariant.withValues(alpha: 0.6),
                ),
                boxShadow: shadows,
              ),
              child: content,
            ),
    );
  }
}
