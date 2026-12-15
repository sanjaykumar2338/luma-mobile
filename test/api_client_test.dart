import 'dart:convert';

import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:luma_mobile/core/api_client.dart';
import 'package:luma_mobile/core/sermon_companion_api.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'dart:io';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  FlutterSecureStorage.setMockInitialValues({});
  test('parses Bible chapters, verses, ranges, and books with spaces', () {
    expect(parseBibleReaderReference('Nehemiah 1'), {
      'translation': 'WEB',
      'book': 'Nehemiah',
      'chapter': 1,
    });
    expect(parseBibleReaderReference('KJV: 1 Corinthians 13:4-7'), {
      'translation': 'KJV',
      'book': '1 Corinthians',
      'chapter': 13,
      'verse_start': 4,
      'verse_end': 7,
    });
  });
  test('decodes a successful API envelope and forwards query parameters',
      () async {
    Uri? requested;
    final client = MockClient((request) async {
      requested = request.url;
      return http.Response(
          jsonEncode({
            'data': {'id': 4}
          }),
          200);
    });
    final api = ApiClient(client: client);

    final result = await api.request('/user', query: {'page': '2'});

    expect(result['data'], {'id': 4});
    expect(requested?.queryParameters['page'], '2');
  });

  test('turns server validation errors into ApiException', () async {
    final api = ApiClient(
        client: MockClient((_) async => http.Response(
              jsonEncode({
                'message': 'Invalid input',
                'errors': {
                  'email': ['Invalid email']
                }
              }),
              422,
            )));

    expect(
        () => api
            .request('/user/profile', method: 'PATCH', body: {'email': 'bad'}),
        throwsA(isA<ApiException>()
            .having((e) => e.message, 'message', 'Invalid input')));
  });

  test('reports malformed successful responses as an API error', () async {
    final api = ApiClient(
        client: MockClient((_) async => http.Response('not-json', 200)));

    expect(
        () => api.request('/user'),
        throwsA(isA<ApiException>().having(
            (e) => e.message, 'message', contains('invalid response'))));
  });

  test('sends JSON bodies with DELETE requests', () async {
    String? body;
    final api = ApiClient(client: MockClient((request) async {
      body = request.body;
      return http.Response(
          jsonEncode({'message': 'Account permanently deleted.'}), 200);
    }));

    await api
        .request('/user', method: 'DELETE', body: {'confirmation': 'DELETE'});
    expect(body, jsonEncode({'confirmation': 'DELETE'}));
  });

  test('maps sermon questions to the Laravel conversation contract', () async {
    Map<String, dynamic>? payload;
    final api = ApiClient(client: MockClient((request) async {
      payload = jsonDecode(request.body).cast<String, dynamic>();
      return http.Response(jsonEncode({'data': {}}), 201);
    }));

    await api.askSermonQuestion(7, 'What is this sermon about?');

    expect(payload?['question'], 'What is this sermon about?');
    expect(payload?.containsKey('content'), isFalse);
    expect(
        payload?['client_request_id'],
        matches(RegExp(
            r'^[0-9a-f]{8}-[0-9a-f]{4}-4[0-9a-f]{3}-[89ab][0-9a-f]{3}-[0-9a-f]{12}$')));
  });

  test('uploads sermon media with a Laravel boolean and reports progress',
      () async {
    final file = File('${Directory.systemTemp.path}/luma-upload-contract.wav');
    await file.writeAsBytes([1, 2, 3, 4]);
    String? body;
    final progress = <int>[];
    final api = ApiClient(client: MockClient((request) async {
      body = request.body;
      return http.Response(
          jsonEncode({
            'data': {'id': 1}
          }),
          201);
    }));
    try {
      await api.uploadSermon(file.path,
          onProgress: (sent, total) => progress.add(sent));
      expect(body, contains('name="auto_process"'));
      expect(body, contains('\r\n1\r\n'));
      expect(body, contains('name="media"'));
      expect(body, contains('content-type: audio/wav'));
      expect(progress.last, 4);
    } finally {
      await file.delete();
    }
  });

  test('submits ordered memory answers to the new endpoint', () async {
    Uri? path;
    Map<String, dynamic>? body;
    final api =
        SermonCompanionApi(ApiClient(client: MockClient((request) async {
      path = request.url;
      body = jsonDecode(request.body).cast<String, dynamic>();
      return http.Response(
          jsonEncode({
            'data': {
              'correct': false,
              'blank_results': [true, false],
              'attempts': 1,
              'completed': false
            }
          }),
          200);
    })));
    final result = await api.submitMemoryAnswers(17, ['For', 'wrong']);
    expect(path!.path, '/api/v1/sermon-companion-memory-cards/17/answers');
    expect(body, {
      'answers': ['For', 'wrong']
    });
    expect(result.blankResults, [true, false]);
  });

  test('sends optional audio language and defaults to detection', () async {
    final file = File('${Directory.systemTemp.path}/luma-language-test.wav');
    await file.writeAsBytes([1, 2, 3]);
    final bodies = <String>[];
    final api = ApiClient(client: MockClient((request) async {
      bodies.add(request.body);
      return http.Response(jsonEncode({'data': {}}), 201);
    }));
    try {
      await api.uploadSermonCompanionAttachment(
          companionId: 1, filePath: file.path, kind: 'audio');
      await api.uploadSermonCompanionAttachment(
          companionId: 1, filePath: file.path, kind: 'audio', language: 'en');
      expect(bodies.first, isNot(contains('name="language"')));
      expect(bodies.last, contains('name="language"'));
      expect(bodies.last, contains('en'));
      expect(bodies.last, contains('content-type: audio/wav'));
    } finally {
      await file.delete();
    }
  });

  test('uploads documents with the Laravel kind and content type', () async {
    final file = File('${Directory.systemTemp.path}/luma-notes.pdf');
    await file.writeAsBytes([1, 2, 3]);
    String? body;
    final progress = <int>[];
    final api = ApiClient(client: MockClient((request) async {
      body = request.body;
      return http.Response(jsonEncode({'data': {}}), 201);
    }));
    try {
      await api.uploadSermonCompanionAttachment(
          companionId: 4,
          filePath: file.path,
          kind: 'document',
          onProgress: (sent, total) => progress.add(sent));
      expect(body, contains('name="kind"'));
      expect(body, contains('document'));
      expect(body, contains('content-type: application/pdf'));
      expect(progress.last, 3);
    } finally {
      await file.delete();
    }
  });

  test('shows the server retry delay for 429 responses', () async {
    final api = ApiClient(
        client: MockClient((_) async => http.Response(
            jsonEncode({'message': 'Too many requests.', 'retry_after': 42}),
            429,
            headers: {'retry-after': '42'})));
    await expectLater(
        api.request('/sermons/1/devotional', method: 'POST'),
        throwsA(isA<ApiException>()
            .having((e) => e.retryAfterSeconds, 'retry', 42)
            .having((e) => e.toString(), 'guidance', contains('42 seconds'))));
  });
}
