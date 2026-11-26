import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../../core/files/file_types.dart';
import '../../../core/theme.dart';
import '../../../shared/widgets/sized_image.dart';
import '../data/models.dart';

/// Photos in a bubble are shown in a square this many logical pixels wide.
const _photoSize = 240.0;

/// The photo or document in a message: a preview for photos, a file row for PDFs.
/// While the message is sending, a progress ring shows how much of the file has uploaded.
class MessageAttachmentView extends StatelessWidget {
  const MessageAttachmentView({super.key, required this.message, required this.mine, this.uploadProgress});

  final ChatMessage message;
  final bool mine;

  /// From 0 to 1 while uploading; null once uploaded or when not known.
  final double? uploadProgress;

  bool get _sending => message.status == MessageStatus.sending;

  @override
  Widget build(BuildContext context) {
    final attachment = message.attachment;
    final pending = message.pendingAttachment;
    final isImage = attachment?.isImage ?? pending!.isImage;

    final content = isImage ? _photo(context, attachment, pending) : _document(context, attachment, pending);

    return Padding(padding: EdgeInsets.only(bottom: message.body.isEmpty ? 2 : 6), child: content);
  }

  Widget _photo(BuildContext context, MessageAttachment? attachment, PendingAttachment? pending) {
    final placeholder = Container(
      color: Theme.of(context).colorScheme.surfaceContainerHighest,
      child: const Center(child: Icon(Icons.image_outlined, size: 40)),
    );

    final image = pending != null
        ? Image.memory(pending.bytes, fit: BoxFit.cover)
        : attachment?.url == null
            ? placeholder
            : Image(
                image: sizedNetworkImage(context, attachment!.url!, _photoSize),
                fit: BoxFit.cover,
                loadingBuilder: (context, child, progress) => progress == null ? child : placeholder,
                errorBuilder: (_, _, _) => placeholder,
              );

    return GestureDetector(
      onTap: attachment?.url == null && pending == null
          ? null
          : () => Navigator.of(context).push(MaterialPageRoute<void>(
                builder: (_) => PhotoViewer(url: attachment?.url, bytes: pending?.bytes),
              )),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(14),
        child: SizedBox(
          width: _photoSize,
          height: _photoSize,
          child: Stack(
            fit: StackFit.expand,
            children: [
              image,
              if (_sending)
                ColoredBox(
                  color: Colors.black38,
                  child: Center(child: _ProgressRing(value: uploadProgress, color: Colors.white, size: 48)),
                ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _document(BuildContext context, MessageAttachment? attachment, PendingAttachment? pending) {
    final theme = Theme.of(context);
    final foreground = mine ? Colors.white : AppColors.ink;
    final name = attachment?.fileName ?? pending?.fileName ?? 'Document.pdf';
    final size = attachment?.sizeBytes ?? pending!.bytes.length;
    final url = attachment?.url;

    return InkWell(
      borderRadius: BorderRadius.circular(12),
      onTap: url == null ? null : () => launchUrl(Uri.parse(url), mode: LaunchMode.externalApplication),
      child: Container(
        padding: const EdgeInsets.all(10),
        decoration: BoxDecoration(
          color: mine ? Colors.white.withValues(alpha: 0.16) : theme.colorScheme.primaryContainer.withValues(alpha: 0.5),
          borderRadius: BorderRadius.circular(12),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (_sending)
              _ProgressRing(value: uploadProgress, color: mine ? Colors.white : AppColors.coral, size: 32)
            else
              Icon(Icons.picture_as_pdf_rounded, size: 32, color: mine ? Colors.white : AppColors.coral),
            const SizedBox(width: 10),
            Flexible(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    name,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: theme.textTheme.bodyMedium?.copyWith(color: foreground, fontWeight: FontWeight.w700),
                  ),
                  Text(
                    'PDF · ${formatFileSize(size)}',
                    style: theme.textTheme.labelSmall?.copyWith(color: foreground.withValues(alpha: 0.85)),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Upload progress in a circle, with the percentage inside once it's known.
class _ProgressRing extends StatelessWidget {
  const _ProgressRing({required this.value, required this.color, required this.size});

  final double? value;
  final Color color;
  final double size;

  @override
  Widget build(BuildContext context) {
    final percent = value == null ? null : (value! * 100).round();

    return Semantics(
      label: percent == null ? 'Sending' : 'Uploading, $percent percent',
      excludeSemantics: true,
      child: SizedBox.square(
        dimension: size,
        child: Stack(
          alignment: Alignment.center,
          children: [
            SizedBox.expand(
              child: CircularProgressIndicator(value: value, strokeWidth: 3, color: color, backgroundColor: color.withValues(alpha: 0.25)),
            ),
            if (percent != null && size >= 40)
              Text('$percent%', style: TextStyle(color: color, fontSize: 11, fontWeight: FontWeight.w700)),
          ],
        ),
      ),
    );
  }
}

/// A photo full screen, with pinch to zoom.
class PhotoViewer extends StatelessWidget {
  const PhotoViewer({super.key, this.url, this.bytes});

  final String? url;
  final Uint8List? bytes;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.black,
      appBar: AppBar(backgroundColor: Colors.black, foregroundColor: Colors.white),
      body: Center(
        child: InteractiveViewer(
          maxScale: 5,
          child: bytes != null ? Image.memory(bytes!) : Image.network(url!),
        ),
      ),
    );
  }
}

/// The picked file above the input, waiting to be sent.
class AttachmentDraft extends StatelessWidget {
  const AttachmentDraft({super.key, required this.attachment, required this.onRemove});

  final PendingAttachment attachment;
  final VoidCallback onRemove;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return Container(
      margin: const EdgeInsets.only(bottom: 6, right: 4),
      padding: const EdgeInsets.fromLTRB(8, 8, 0, 8),
      decoration: BoxDecoration(
        color: theme.colorScheme.primaryContainer.withValues(alpha: 0.6),
        borderRadius: BorderRadius.circular(14),
      ),
      child: Row(
        children: [
          ClipRRect(
            borderRadius: BorderRadius.circular(8),
            child: SizedBox(
              width: 44,
              height: 44,
              child: attachment.isImage
                  ? Image.memory(attachment.bytes, fit: BoxFit.cover)
                  : const Icon(Icons.picture_as_pdf_rounded, color: AppColors.coral, size: 32),
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  attachment.fileName,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: theme.textTheme.labelMedium?.copyWith(fontWeight: FontWeight.w700),
                ),
                Text(
                  '${attachmentLabel(attachment.contentType)} · ${formatFileSize(attachment.bytes.length)}',
                  style: theme.textTheme.bodySmall,
                ),
              ],
            ),
          ),
          IconButton(tooltip: 'Remove file', icon: const Icon(Icons.close_rounded), onPressed: onRemove),
        ],
      ),
    );
  }
}
