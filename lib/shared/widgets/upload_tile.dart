import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/files/file_types.dart';
import '../../core/files/uploads.dart';

/// A file uploading in the background: its name and progress, or why it failed with Retry and Remove.
class UploadTile extends ConsumerWidget {
  const UploadTile({super.key, required this.upload, this.onRemove});

  final Upload upload;

  /// Runs after a failed upload is removed, e.g. to let go of it in a form.
  final VoidCallback? onRemove;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final uploads = ref.read(uploadsProvider.notifier);
    final failed = upload.status == UploadStatus.failed;
    final pdf = upload.contentType == pdfContentType;
    final progress = upload.progress;

    return Material(
      color: failed ? scheme.errorContainer : Colors.white,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
        side: BorderSide(color: failed ? scheme.errorContainer : scheme.outlineVariant),
      ),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 12, 8, 12),
        child: Row(
          children: [
            Icon(
              failed ? Icons.error_outline : (pdf ? Icons.picture_as_pdf_outlined : Icons.image_outlined),
              color: failed ? scheme.onErrorContainer : scheme.primary,
            ),
            const SizedBox(width: 16),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(upload.fileName, maxLines: 1, overflow: TextOverflow.ellipsis, style: theme.textTheme.bodyLarge),
                  const SizedBox(height: 4),
                  if (failed)
                    Text(upload.error ?? 'Upload failed.', style: TextStyle(color: scheme.onErrorContainer))
                  else ...[
                    Semantics(
                      label: progress == null ? 'Preparing upload' : 'Uploading, ${(progress * 100).round()} percent',
                      child: LinearProgressIndicator(value: progress, borderRadius: BorderRadius.circular(4)),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      progress == null
                          ? 'Preparing…'
                          : progress >= 1
                              ? 'Finishing…'
                              : 'Uploading · ${(progress * 100).round()}% of ${formatFileSize(upload.sizeBytes)}',
                      style: theme.textTheme.labelSmall?.copyWith(color: scheme.onSurfaceVariant),
                    ),
                  ],
                ],
              ),
            ),
            if (failed) ...[
              IconButton(tooltip: 'Retry upload', icon: const Icon(Icons.refresh), onPressed: () => uploads.retry(upload.id)),
              IconButton(
                tooltip: 'Remove',
                icon: const Icon(Icons.close),
                onPressed: () {
                  uploads.dismiss(upload.id);
                  onRemove?.call();
                },
              ),
            ] else
              const SizedBox(width: 8),
          ],
        ),
      ),
    );
  }
}
