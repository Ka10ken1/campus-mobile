import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../../core/files/file_types.dart';
import '../../../core/files/uploads.dart';
import '../../../core/network/api_exception.dart';
import '../../../shared/widgets/attachment_picker.dart';
import '../../../shared/widgets/feedback.dart';
import '../../service_tier/service_tier_providers.dart';
import '../../service_tier/widgets/limit_dialog.dart';
import '../data/models.dart';
import '../study_plans_providers.dart';

/// Lets the user pick a photo or PDF and checks it against their upload limit; uploading is up to the caller.
/// Returns null when nothing was picked or the file can't be used (already explained to them).
Future<SelectedFile?> pickStudyFile(BuildContext context, WidgetRef ref) async {
  final navigator = Navigator.of(context);

  try {
    final picked = await pickPhotoOrPdf(context);

    if (picked == null || !context.mounted) return null;

    final maxBytes = await readUploadMaxBytes(ref);

    if (maxBytes != null && picked.bytes.length > maxBytes) {
      showUploadTooLarge(navigator, maxBytes);
      return null;
    }

    return picked;
  } catch (e) {
    if (context.mounted) showInfoSnack(context, 'Couldn\'t open that file. ${ApiException.from(e).message}');

    return null;
  }
}

/// Starts uploading [file] in the background, for something on the current screen to use.
String startStudyUpload(WidgetRef ref, SelectedFile file, {required String tag, AfterUpload? then}) =>
    ref.read(uploadsProvider.notifier).start(
          bytes: file.bytes,
          contentType: file.contentType,
          fileName: file.fileName,
          tag: tag,
          then: then,
        );

/// The tag of uploads going to [topicId]'s files.
String topicUploadTag(String topicId) => 'topic:$topicId';

/// Uploads [file] in the background and attaches it to the topic, even if the user leaves the screen meanwhile.
void uploadTopicFile(WidgetRef ref, SelectedFile file, {required String planId, required String topicId}) {
  startStudyUpload(
    ref,
    file,
    tag: topicUploadTag(topicId),
    then: (ref, fileId) async {
      await ref.read(studyPlansRepositoryProvider).addAttachment(planId, topicId, fileId);
      refreshStudyPlansFrom(ref);
    },
  );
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
    final pdf = file.contentType == pdfContentType;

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
