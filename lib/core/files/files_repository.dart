import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../network/api_exception.dart';
import '../providers.dart';

final filesRepositoryProvider = Provider<FilesRepository>(
  (ref) => FilesRepository(ref.watch(apiClientProvider).dio, Dio()),
);

/// Uploads go straight to storage: ask the API for an upload slot, PUT the bytes there, then tell the API it's done.
/// The returned file id is then passed to whatever uses the file (a message, an avatar, a group photo),
/// and the API decides where it's kept.
class FilesRepository {
  FilesRepository(this._api, this._uploader);

  final Dio _api;

  /// A bare client without the API's base URL or bearer token, because the upload URL is signed.
  final Dio _uploader;

  /// Returns the id of the uploaded file. [onProgress] gets the fraction of the bytes sent so far, from 0 to 1.
  Future<String> upload({
    required Uint8List bytes,
    required String contentType,
    String? fileName,
    ValueChanged<double>? onProgress,
  }) async {
    final slot = await _api.post<Map<String, dynamic>>('/files', data: {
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
      throw ApiException(message: 'Could not upload the file (invalid upload address).');
    }

    try {
      await _uploader.put<void>(
        uploadUrl,
        // Sent in chunks so progress moves as the upload goes, rather than jumping from 0 to done.
        data: _chunks(bytes),
        options: Options(headers: {
          Headers.contentTypeHeader: signedContentType,
          Headers.contentLengthHeader: bytes.length,
        }),
        onSendProgress: onProgress == null || bytes.isEmpty ? null : (sent, _) => onProgress(sent / bytes.length),
      );
    } on DioException catch (e) {
      final status = e.response?.statusCode;

      if (kDebugMode) debugPrint('Storage upload failed: status=$status body=${e.response?.data}');

      throw ApiException(
        message: status == null
            ? "Can't reach storage. Check your connection and try again."
            : 'Could not upload the file (storage error $status).',
        statusCode: status,
      );
    }

    await _api.post<void>('/files/$fileId/complete');

    return fileId;
  }

  static const _chunkSize = 64 * 1024;

  static Stream<Uint8List> _chunks(Uint8List bytes) async* {
    for (var start = 0; start < bytes.length; start += _chunkSize) {
      yield Uint8List.sublistView(bytes, start, (start + _chunkSize).clamp(0, bytes.length));
    }
  }
}
