import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:image_picker/image_picker.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../core/api_exception.dart';
import '../../core/widgets/feedback.dart';
import '../files/content_types.dart';
import '../files/files_repository.dart';
import '../service_tier/limit_dialog.dart';
import '../service_tier/service_tier_providers.dart';
import 'models.dart';

const _photoMaxSide = 2048.0;
const _photoQuality = 85;

/// Lets the user pick a photo or PDF, checks it against their upload limit and uploads it.
/// Returns the uploaded file's id, or null when nothing was picked or the upload failed (already explained to them).
Future<String?> pickAndUploadStudyFile(BuildContext context, WidgetRef ref) async {
  final navigator = Navigator.of(context);

  final source = await showModalBottomSheet<String>(
    context: context,
    showDragHandle: true,
    builder: (context) => SafeArea(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          ListTile(
            leading: const Icon(Icons.photo_library_outlined),
            title: const Text('Photo from gallery'),
            onTap: () => Navigator.pop(context, 'gallery'),
          ),
          ListTile(
            leading: const Icon(Icons.photo_camera_outlined),
            title: const Text('Take a photo'),
            onTap: () => Navigator.pop(context, 'camera'),
          ),
          ListTile(
            leading: const Icon(Icons.picture_as_pdf_outlined),
            title: const Text('PDF document'),
            onTap: () => Navigator.pop(context, 'pdf'),
          ),
        ],
      ),
    ),
  );

  if (source == null || !context.mounted) return null;

  try {
    final (bytes, contentType, fileName) = switch (source) {
      'pdf' => await () async {
        final file = await FilePicker.pickFile(type: FileType.custom, allowedExtensions: ['pdf']);

        return file == null ? (null, null, null) : (await file.xFile.readAsBytes(), 'application/pdf', file.name);
      }(),
      _ => await () async {
        final image = await ImagePicker().pickImage(
          source: source == 'camera' ? ImageSource.camera : ImageSource.gallery,
          maxWidth: _photoMaxSide,
          maxHeight: _photoMaxSide,
          imageQuality: _photoQuality,
        );

        return image == null ? (null, null, null) : (await image.readAsBytes(), contentTypeOf(image.name), image.name);
      }(),
    };

    if (bytes == null || !context.mounted) return null;

    if (contentType == null) {
      showInfoSnack(context, 'Choose a JPEG, PNG, WebP or PDF file.');
      return null;
    }

    final maxBytes = await _uploadMaxBytes(ref);

    if (maxBytes != null && bytes.length > maxBytes) {
      showUploadTooLarge(navigator, maxBytes);
      return null;
    }

    return await ref.read(filesRepositoryProvider).upload(bytes: bytes, contentType: contentType, fileName: fileName);
  } catch (e) {
    if (context.mounted && !showServiceTierLimit(navigator, e)) {
      showInfoSnack(context, 'Couldn\'t add that file. ${ApiException.from(e).message}');
    }

    return null;
  }
}

Future<int?> _uploadMaxBytes(WidgetRef ref) async {
  try {
    return (await ref.read(serviceTierProvider.future))?.uploadMaxBytes;
  } catch (_) {
    return null;
  }
}

/// Opens a study file in the browser or a viewer app.
Future<void> openStudyFile(BuildContext context, StudyFile file) async {
  final url = file.url;
  final opened = url != null && await launchUrl(Uri.parse(url), mode: LaunchMode.externalApplication);

  if (!opened && context.mounted) showInfoSnack(context, 'Couldn\'t open that file.');
}

/// A tappable row for a study file, with an optional remove button.
class StudyFileTile extends StatelessWidget {
  const StudyFileTile({super.key, required this.file, this.onRemove});

  final StudyFile file;
  final VoidCallback? onRemove;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final pdf = file.contentType == 'application/pdf';

    return Material(
      color: Colors.white,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16), side: BorderSide(color: scheme.outlineVariant)),
      child: ListTile(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        leading: Icon(pdf ? Icons.picture_as_pdf_outlined : Icons.image_outlined, color: scheme.primary),
        title: Text(file.fileName ?? (pdf ? 'Document' : 'Photo'), maxLines: 1, overflow: TextOverflow.ellipsis),
        subtitle: Text(formatFileSize(file.sizeBytes)),
        onTap: () => openStudyFile(context, file),
        trailing: onRemove == null
            ? null
            : IconButton(tooltip: 'Remove file', icon: const Icon(Icons.close), onPressed: onRemove),
      ),
    );
  }
}
