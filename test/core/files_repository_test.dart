import 'dart:convert';
import 'dart:typed_data';

import 'package:campus_mobile/core/files/files_repository.dart';
import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';

class _FakeAdapter implements HttpClientAdapter {
  _FakeAdapter(this._respond);

  final Map<String, dynamic>? Function(RequestOptions options) _respond;
  final requests = <RequestOptions>[];
  final received = <int>[];

  @override
  Future<ResponseBody> fetch(RequestOptions options, Stream<Uint8List>? requestStream, Future<void>? cancelFuture) async {
    requests.add(options);
    // Reading the body is what lets Dio report upload progress.
    if (requestStream != null) received.add(await requestStream.fold<int>(0, (sum, chunk) => sum + chunk.length));

    final body = _respond(options);

    return ResponseBody.fromString(
      body == null ? '' : jsonEncode(body),
      200,
      headers: {
        Headers.contentTypeHeader: [Headers.jsonContentType],
      },
    );
  }

  @override
  void close({bool force = false}) {}
}

void main() {
  test('Upload asks for a slot, puts the bytes to the signed URL, then completes', () async {
    final api = Dio(BaseOptions(baseUrl: 'https://api.test'));
    final uploader = Dio();

    final apiAdapter = _FakeAdapter((options) {
      if (options.path == '/files') {
        return {
          'fileId': 'f1',
          'uploadUrl': 'https://storage.test/m1/f1.jpg?sig=abc',
          'contentType': 'image/jpeg',
          'expiresAt': '2026-11-04T10:00:00Z',
        };
      }

      return {'id': 'f1', 'contentType': 'image/jpeg', 'sizeBytes': 3, 'status': 'Ready'};
    });
    final uploadAdapter = _FakeAdapter((_) => null);

    api.httpClientAdapter = apiAdapter;
    uploader.httpClientAdapter = uploadAdapter;

    final fileId = await FilesRepository(api, uploader).upload(
      bytes: Uint8List.fromList([1, 2, 3]),
      contentType: 'image/jpeg',
      fileName: 'me.jpg',
    );

    expect(fileId, 'f1');

    expect(apiAdapter.requests.map((r) => r.path), ['/files', '/files/f1/complete']);
    // The app only describes the file; where it's kept is up to the API.
    expect(apiAdapter.requests.first.data, {
      'fileName': 'me.jpg',
      'contentType': 'image/jpeg',
      'sizeBytes': 3,
    });

    final put = uploadAdapter.requests.single;

    expect(put.method, 'PUT');
    expect(put.uri.toString(), 'https://storage.test/m1/f1.jpg?sig=abc');
    expect(put.headers[Headers.contentTypeHeader], 'image/jpeg');
    expect(put.headers.containsKey('Authorization'), isFalse);
  });

  test('Upload reports progress as the bytes are sent, ending at all of them', () async {
    final api = Dio(BaseOptions(baseUrl: 'https://api.test'));
    final uploader = Dio();
    final uploadAdapter = _FakeAdapter((_) => null);

    api.httpClientAdapter = _FakeAdapter((options) => options.path == '/files'
        ? {'fileId': 'f1', 'uploadUrl': 'https://storage.test/f1.pdf?sig=abc', 'contentType': 'application/pdf'}
        : {'id': 'f1'});
    uploader.httpClientAdapter = uploadAdapter;

    final bytes = Uint8List(200 * 1024);
    final progress = <double>[];

    await FilesRepository(api, uploader).upload(
      bytes: bytes,
      contentType: 'application/pdf',
      fileName: 'notes.pdf',
      onProgress: progress.add,
    );

    expect(uploadAdapter.received.single, bytes.length);
    // Several steps, not one jump, never going backwards.
    expect(progress.length, greaterThan(2));
    expect(progress, orderedEquals([...progress]..sort()));
    expect(progress.last, 1.0);
  });
}
