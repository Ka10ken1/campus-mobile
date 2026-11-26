import 'package:file_picker/file_picker.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';

import '../../core/files/file_types.dart';
import 'feedback.dart';

const _photoMaxSide = 2048.0;
const _photoQuality = 85;

/// A file the user picked, read into memory and ready to upload.
class SelectedFile {
  const SelectedFile({required this.bytes, required this.contentType, required this.fileName});

  final Uint8List bytes;
  final String contentType;
  final String fileName;
}

enum _Source { gallery, camera, pdf }

/// Asks whether to attach a gallery photo, a new camera photo or a PDF, and reads the chosen file.
/// Photos are scaled down before they're read. Returns null when the user cancels, or after telling them
/// the photo's format isn't supported. Failures to open the file are thrown for the caller to explain.
Future<SelectedFile?> pickPhotoOrPdf(BuildContext context) async {
  final source = await showModalBottomSheet<_Source>(
    context: context,
    showDragHandle: true,
    builder: (context) => SafeArea(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          ListTile(
            leading: const Icon(Icons.photo_library_outlined),
            title: const Text('Photo from gallery'),
            onTap: () => Navigator.pop(context, _Source.gallery),
          ),
          ListTile(
            leading: const Icon(Icons.photo_camera_outlined),
            title: const Text('Take a photo'),
            onTap: () => Navigator.pop(context, _Source.camera),
          ),
          ListTile(
            leading: const Icon(Icons.picture_as_pdf_outlined),
            title: const Text('PDF document'),
            onTap: () => Navigator.pop(context, _Source.pdf),
          ),
        ],
      ),
    ),
  );

  if (source == null || !context.mounted) return null;

  if (source == _Source.pdf) {
    final file = await FilePicker.pickFile(type: FileType.custom, allowedExtensions: ['pdf']);

    if (file == null) return null;

    return SelectedFile(bytes: await file.xFile.readAsBytes(), contentType: pdfContentType, fileName: file.name);
  }

  try {
    return await pickPhoto(source: source == _Source.camera ? ImageSource.camera : ImageSource.gallery);
  } on UnsupportedPhotoException catch (e) {
    if (context.mounted) showInfoSnack(context, e.message);
    return null;
  }
}

/// Thrown by [pickPhoto] when the picked image isn't a format the API accepts.
class UnsupportedPhotoException implements Exception {
  const UnsupportedPhotoException();

  String get message => 'Choose a JPEG, PNG or WebP photo.';
}

/// Picks a photo scaled down to fit [maxSide], and reads it. Returns null when the user cancels.
/// Throws [UnsupportedPhotoException] for formats other than JPEG, PNG and WebP.
Future<SelectedFile?> pickPhoto({ImageSource source = ImageSource.gallery, double maxSide = _photoMaxSide}) async {
  final image = await ImagePicker().pickImage(
    source: source,
    maxWidth: maxSide,
    maxHeight: maxSide,
    imageQuality: _photoQuality,
  );

  if (image == null) return null;

  final contentType = contentTypeOf(image.name);

  if (contentType == null || contentType == pdfContentType) throw const UnsupportedPhotoException();

  return SelectedFile(bytes: await image.readAsBytes(), contentType: contentType, fileName: image.name);
}
