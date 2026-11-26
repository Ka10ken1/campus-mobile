import 'dart:async';

import 'package:campus_mobile/core/files/files_repository.dart';
import 'package:campus_mobile/core/files/uploads.dart';
import 'package:campus_mobile/core/network/api_exception.dart';
import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

/// Uploads finish when the test says so.
class _FakeFiles extends FilesRepository {
  _FakeFiles() : super(Dio(), Dio());

  final calls = <Completer<String>>[];
  final progress = <ValueChanged<double>?>[];

  @override
  Future<String> upload({required Uint8List bytes, required String contentType, String? fileName, ValueChanged<double>? onProgress}) {
    final completer = Completer<String>();

    calls.add(completer);
    progress.add(onProgress);

    return completer.future;
  }
}

(ProviderContainer, _FakeFiles) _setUp() {
  final files = _FakeFiles();
  final container = ProviderContainer(overrides: [filesRepositoryProvider.overrideWithValue(files)]);

  addTearDown(container.dispose);

  return (container, files);
}

String _start(ProviderContainer container, {AfterUpload? then}) => container.read(uploadsProvider.notifier).start(
      bytes: Uint8List(10),
      contentType: 'application/pdf',
      fileName: 'notes.pdf',
      tag: 'topic:t1',
      then: then,
    );

void main() {
  test('an upload is listed with its progress, runs its follow-up, then leaves the list', () async {
    final (container, files) = _setUp();
    final attached = <String>[];

    final id = _start(container, then: (_, fileId) async => attached.add(fileId));

    expect(container.read(uploadsProvider).single.fileName, 'notes.pdf');
    expect(container.read(uploadsProvider).single.progress, isNull);

    files.progress.single!(0.5);
    expect(container.read(uploadsProvider).single.progress, 0.5);

    files.calls.single.complete('f1');

    expect(await container.read(uploadsProvider.notifier).result(id), 'f1');
    expect(attached, ['f1']);
    expect(container.read(uploadsProvider), isEmpty);
  });

  test('a failed upload stays listed with the reason and can be retried', () async {
    final (container, files) = _setUp();
    final uploads = container.read(uploadsProvider.notifier);

    final id = _start(container);
    files.calls.single.completeError(ApiException(message: 'Offline'));
    await pumpEventQueue();

    final failed = container.read(uploadsProvider).single;
    expect(failed.status, UploadStatus.failed);
    expect(failed.error, 'Offline');

    uploads.retry(id);
    expect(container.read(uploadsProvider).single.status, UploadStatus.uploading);

    files.calls.last.complete('f1');
    expect(await uploads.result(id), 'f1');
  });

  test('if only the follow-up fails, a retry redoes it without uploading the file again', () async {
    final (container, files) = _setUp();
    final uploads = container.read(uploadsProvider.notifier);
    var attempts = 0;

    final id = _start(container, then: (_, _) async {
      if (++attempts == 1) throw ApiException(message: 'Topic is busy');
    });
    files.calls.single.complete('f1');
    await pumpEventQueue();

    expect(container.read(uploadsProvider).single.error, 'Topic is busy');

    uploads.retry(id);
    expect(await uploads.result(id), 'f1');
    expect(files.calls, hasLength(1));
    expect(attempts, 2);
  });

  test('removing a failed upload takes it off the list', () async {
    final (container, files) = _setUp();

    final id = _start(container);
    files.calls.single.completeError(ApiException(message: 'Offline'));
    await pumpEventQueue();

    container.read(uploadsProvider.notifier).dismiss(id);
    expect(container.read(uploadsProvider), isEmpty);
  });
}
