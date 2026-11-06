import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/api_exception.dart';
import '../../core/providers.dart';

final filesRepositoryProvider = Provider<FilesRepository>(
  (ref) => FilesRepository(ref.watch(apiClientProvider).dio, Dio()),
);

class UploadedFile {
  const UploadedFile({required this.id, this.url});

  final String id;

  /// Set for files in a public bucket.
  final String? url;
}

/// Uploads go straight to storage: ask the API for an upload slot, PUT the bytes there, then tell the API it's done.
class FilesRepository {
  FilesRepository(this._api, this._uploader);

  final Dio _api;

  /// A bare client without the API's base URL or bearer token, because the upload URL is signed.
  final Dio _uploader;

  Future<UploadedFile> upload({
    required String bucket,
    required Uint8List bytes,
    required String contentType,
    String? fileName,
  }) async {
    final slot = await _api.post<Map<String, dynamic>>('/files', data: {
      'bucket': bucket,
      'fileName': fileName,
      'contentType': contentType,
      'sizeBytes': bytes.length,
    });

    final fileId = slot.data!['fileId'] as String;
    final uploadUrl = slot.data!['uploadUrl'] as String;
    final signedContentType = slot.data!['contentType'] as String;

    // The bytes are PUT to whatever URL the API returned, so refuse anything that isn't HTTPS.
    // Plain HTTP is only tolerated outside release builds, for local storage emulators.
    final scheme = Uri.tryParse(uploadUrl)?.scheme;

    if (scheme != 'https' && !(scheme == 'http' && !kReleaseMode)) {
      throw ApiException(message: 'Could not upload the image (invalid upload address).');
    }

    try {
      await _uploader.put<void>(
        uploadUrl,
        data: Stream.value(bytes),
        options: Options(headers: {
          Headers.contentTypeHeader: signedContentType,
          Headers.contentLengthHeader: bytes.length,
        }),
      );
    } on DioException catch (e) {
      final status = e.response?.statusCode;

      if (kDebugMode) debugPrint('Storage upload failed: status=$status body=${e.response?.data}');

      throw ApiException(
        message: status == null
            ? "Can't reach storage. Check your connection and try again."
            : 'Could not upload the image (storage error $status).',
        statusCode: status,
      );
    }

    final done = await _api.post<Map<String, dynamic>>('/files/$fileId/complete');

    return UploadedFile(id: fileId, url: done.data!['url'] as String?);
  }
}
