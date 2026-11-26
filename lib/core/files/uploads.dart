import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../network/api_exception.dart';
import 'files_repository.dart';

/// Uploads running in the background, for as long as the app is open.
/// Screens start them and can be left at once; an upload carries on and finishes on its own.
final uploadsProvider = NotifierProvider<UploadsController, List<Upload>>(UploadsController.new);

enum UploadStatus { uploading, failed }

/// A file being uploaded, or one whose upload (or the work after it) failed.
@immutable
class Upload {
  const Upload({
    required this.id,
    required this.tag,
    required this.fileName,
    required this.contentType,
    required this.sizeBytes,
    this.status = UploadStatus.uploading,
    this.progress,
    this.error,
    this.cause,
  });

  final String id;

  /// What the file is for, e.g. `topic:<id>`, so a screen can show just its own uploads.
  final String tag;
  final String fileName;
  final String contentType;
  final int sizeBytes;
  final UploadStatus status;

  /// From 0 to 1 once bytes are going out; null while the upload is being set up.
  final double? progress;

  /// Why it failed, for the user.
  final String? error;

  /// The error it failed with, e.g. for showing a service tier limit.
  final Object? cause;

  Upload copyWith({UploadStatus? status, double? Function()? progress, String? Function()? error, Object? cause}) => Upload(
        id: id,
        tag: tag,
        fileName: fileName,
        contentType: contentType,
        sizeBytes: sizeBytes,
        status: status ?? this.status,
        progress: progress == null ? this.progress : progress(),
        error: error == null ? this.error : error(),
        cause: cause ?? this.cause,
      );
}

/// Work to do with an uploaded file's id once it's stored, such as attaching it to something.
/// Runs even if the screen that started the upload is gone, so it gets the controller's [Ref], not a widget's.
typedef AfterUpload = Future<void> Function(Ref ref, String fileId);

class UploadsController extends Notifier<List<Upload>> {
  final _jobs = <String, _Job>{};
  var _nextId = 0;

  @override
  List<Upload> build() => const [];

  /// Starts uploading [bytes] and returns the upload's id at once. [then] runs after the upload succeeds;
  /// if either fails, the upload stays listed as failed so it can be retried or removed.
  String start({
    required Uint8List bytes,
    required String contentType,
    required String fileName,
    required String tag,
    AfterUpload? then,
  }) {
    final id = 'upload-${_nextId++}';
    final job = _Job(bytes, then);

    _jobs[id] = job;
    state = [
      ...state,
      Upload(id: id, tag: tag, fileName: fileName, contentType: contentType, sizeBytes: bytes.length),
    ];
    unawaited(_run(id, job));

    return id;
  }

  /// The id of the stored file once [uploadId] finishes; throws if it fails. Completes at once if already done.
  Future<String> result(String uploadId) {
    final job = _jobs[uploadId];

    if (job == null) return Future.error(StateError('No upload $uploadId'));

    return job.result.future;
  }

  /// Tries a failed upload again; a file that already reached storage isn't sent twice.
  void retry(String uploadId) {
    final job = _jobs[uploadId];

    if (job == null || _find(uploadId)?.status != UploadStatus.failed) return;

    job.reset();
    _update(uploadId, (upload) => upload.copyWith(status: UploadStatus.uploading, progress: () => null, error: () => null));
    unawaited(_run(uploadId, job));
  }

  /// Forgets an upload: removes a failed one from the list, or stops tracking one still running.
  void dismiss(String uploadId) {
    _jobs.remove(uploadId);
    state = [...state.where((upload) => upload.id != uploadId)];
  }

  Future<void> _run(String id, _Job job) async {
    try {
      final fileId = job.fileId ??= await ref.read(filesRepositoryProvider).upload(
            bytes: job.bytes!,
            contentType: _find(id)?.contentType ?? 'application/octet-stream',
            fileName: _find(id)?.fileName,
            onProgress: (fraction) => _update(id, (upload) => upload.copyWith(progress: () => fraction)),
          );

      // Stored; a retry only needs the id now.
      job.bytes = null;

      await job.then?.call(ref, fileId);

      job.result.complete(fileId);
      // Done: whatever it was for now shows the file itself.
      state = [...state.where((upload) => upload.id != id)];
    } catch (e, stackTrace) {
      if (kDebugMode) debugPrint('Upload $id failed: $e');

      job.result.completeError(e, stackTrace);
      // Nobody may be waiting on the result; that's fine, the failure shows in the list.
      job.result.future.ignore();
      _update(
        id,
        (upload) => upload.copyWith(status: UploadStatus.failed, error: () => ApiException.from(e).message, cause: e),
      );
    }
  }

  Upload? _find(String id) => state.where((upload) => upload.id == id).firstOrNull;

  void _update(String id, Upload Function(Upload) change) {
    if (!_jobs.containsKey(id)) return;

    state = [for (final upload in state) upload.id == id ? change(upload) : upload];
  }
}

class _Job {
  _Job(this.bytes, this.then);

  Uint8List? bytes;
  final AfterUpload? then;

  /// Set once the bytes are stored, so a retry only redoes [then].
  String? fileId;
  var result = Completer<String>();

  void reset() => result = Completer<String>();
}
