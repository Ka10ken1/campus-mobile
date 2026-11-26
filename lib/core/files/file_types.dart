const imageContentTypes = {'image/jpeg', 'image/png', 'image/webp'};
const pdfContentType = 'application/pdf';

/// The content type the API expects for a picked file, from its name; null if it isn't a supported type.
String? contentTypeOf(String fileName) {
  final dot = fileName.lastIndexOf('.');
  final extension = dot == -1 ? '' : fileName.substring(dot + 1).toLowerCase();

  return switch (extension) {
    'jpg' || 'jpeg' => 'image/jpeg',
    'png' => 'image/png',
    'webp' => 'image/webp',
    'pdf' => pdfContentType,
    _ => null,
  };
}

/// "820 KB" or "4.2 MB".
String formatFileSize(int bytes) {
  if (bytes < 1024 * 1024) return '${(bytes / 1024).ceil()} KB';

  return '${(bytes / (1024 * 1024)).toStringAsFixed(1)} MB';
}
