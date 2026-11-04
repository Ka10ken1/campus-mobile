import 'dart:convert';
import 'dart:typed_data';

import 'package:campus_mobile/features/files/files_repository.dart';
import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';

class _FakeAdapter implements HttpClientAdapter {
  _FakeAdapter(this._respond);

  final Map<String, dynamic>? Function(RequestOptions options) _respond;
  final requests = <RequestOptions>[];

  @override
  Future<ResponseBody> fetch(RequestOptions options, Stream<Uint8List>? requestStream, Future<void>? cancelFuture) async {
    requests.add(options);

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
          'mediaStoreId': 'm1',
          'uploadUrl': 'https://storage.test/m1/f1.jpg?sig=abc',
          'contentType': 'image/jpeg',
          'expiresAt': '2026-11-04T10:00:00Z',
        };
      }

      return {'id': 'f1', 'url': 'https://cdn.test/m1/f1.jpg', 'contentType': 'image/jpeg', 'sizeBytes': 3, 'status': 'Ready'};
    });
    final uploadAdapter = _FakeAdapter((_) => null);

    api.httpClientAdapter = apiAdapter;
    uploader.httpClientAdapter = uploadAdapter;

    final uploaded = await FilesRepository(api, uploader).upload(
      bucket: 'avatars',
      bytes: Uint8List.fromList([1, 2, 3]),
      contentType: 'image/jpeg',
      fileName: 'me.jpg',
    );

    expect(uploaded.id, 'f1');
    expect(uploaded.url, 'https://cdn.test/m1/f1.jpg');

    expect(apiAdapter.requests.map((r) => r.path), ['/files', '/files/f1/complete']);
    expect(apiAdapter.requests.first.data, {
      'bucket': 'avatars',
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
}
