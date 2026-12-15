import 'dart:async';
import 'dart:io';
import 'dart:convert';
import 'dart:math';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:http/http.dart' as http;
import 'package:http_parser/http_parser.dart';
import 'config.dart';

int? retryAfter(Map<String, dynamic> payload, Map<String, String> headers) {
  final value = payload['retry_after'] ?? headers['retry-after'];
  if (value is num) return value.ceil();
  return int.tryParse(value?.toString() ?? '');
}

class ApiException implements Exception {
  const ApiException(this.message,
      {this.statusCode, this.fields = const {}, this.retryAfterSeconds});
  final String message;
  final int? statusCode;
  final Map<String, dynamic> fields;
  final int? retryAfterSeconds;
  @override
  String toString() => retryAfterSeconds == null
      ? message
      : '$message Try again in $retryAfterSeconds seconds.';
}

Map<String, dynamic>? parseBibleReaderReference(String value,
    {String translation = 'WEB'}) {
  final match =
      RegExp(r'^(?:(WEB|KJV|ASV)\s*:\s*)?(.+?)\s+(\d+)(?::(\d+)(?:-(\d+))?)?$')
          .firstMatch(value.trim());
  if (match == null) return null;
  final start = match.group(4);
  final end = match.group(5);
  return {
    'translation': match.group(1) ?? translation,
    'book': match.group(2)!.trim(),
    'chapter': int.parse(match.group(3)!),
    if (start != null) 'verse_start': int.parse(start),
    if (end != null) 'verse_end': int.parse(end),
  };
}

class ApiClient {
  ApiClient({FlutterSecureStorage? storage, http.Client? client})
      : _storage = storage ?? const FlutterSecureStorage(),
        _client = client ?? http.Client();
  final FlutterSecureStorage _storage;
  final http.Client _client;

  MediaType? audioContentType(String filePath) {
    final extension = filePath.split('.').last.toLowerCase();
    final mime = switch (extension) {
      'wav' => 'audio/wav',
      'mp3' || 'mpga' || 'mpeg' => 'audio/mpeg',
      'm4a' => 'audio/mp4',
      'mp4' => 'video/mp4',
      'flac' => 'audio/flac',
      'ogg' => 'audio/ogg',
      'webm' => 'audio/webm',
      'aac' => 'audio/aac',
      _ => null,
    };
    return mime == null ? null : MediaType.parse(mime);
  }

  MediaType? attachmentContentType(String filePath) {
    final extension = filePath.split('.').last.toLowerCase();
    return switch (extension) {
      'pdf' => MediaType.parse('application/pdf'),
      'docx' => MediaType.parse(
          'application/vnd.openxmlformats-officedocument.wordprocessingml.document'),
      'txt' => MediaType.parse('text/plain'),
      _ => audioContentType(filePath),
    };
  }

  Future<Map<String, dynamic>> uploadSermon(String filePath,
      {String? title, void Function(int sent, int total)? onProgress}) async {
    final file = File(filePath);
    final fileLength = await file.length();
    var sent = 0;
    final request = http.MultipartRequest(
        'POST', Uri.parse('${AppConfig.apiBaseUrl}/sermons'));
    request.headers['Accept'] = 'application/json';
    final token = await _storage.read(key: 'luma_access_token');
    if (token != null) request.headers['Authorization'] = 'Bearer $token';
    request.fields['source_type'] = 'upload';
    request.fields['auto_process'] = '1';
    if (title != null && title.trim().isNotEmpty) {
      request.fields['title'] = title.trim();
    }
    request.files.add(http.MultipartFile(
        'media',
        file.openRead().map((chunk) {
          sent += chunk.length;
          onProgress?.call(sent, fileLength);
          return chunk;
        }),
        fileLength,
        filename: file.uri.pathSegments.last,
        contentType: audioContentType(filePath)));
    late http.StreamedResponse response;
    try {
      response =
          await _client.send(request).timeout(const Duration(seconds: 90));
    } on TimeoutException {
      throw const ApiException('The upload timed out. Please try again.');
    } on SocketException {
      throw const ApiException(
          'You appear to be offline. Check your connection and try again.');
    } on http.ClientException {
      throw const ApiException(
          'LUMA could not reach the server. Please try again.');
    }
    final body = await response.stream.bytesToString();
    dynamic payload;
    try {
      payload = body.isEmpty ? <String, dynamic>{} : jsonDecode(body);
    } on FormatException {
      throw ApiException('The server returned an invalid upload response.',
          statusCode: response.statusCode);
    }
    if (response.statusCode < 200 || response.statusCode >= 300) {
      final map = payload is Map
          ? payload.cast<String, dynamic>()
          : <String, dynamic>{};
      throw ApiException(
          map['message'] as String? ?? 'Upload failed. Please try again.',
          statusCode: response.statusCode,
          fields: (map['errors'] as Map?)?.cast<String, dynamic>() ?? {},
          retryAfterSeconds: retryAfter(map, response.headers));
    }
    return payload is Map
        ? payload.cast<String, dynamic>()
        : <String, dynamic>{'data': payload};
  }

  Future<Map<String, dynamic>> askSermonQuestion(
      int sermonId, String question) {
    final random = Random.secure();
    final bytes = List<int>.generate(16, (_) => random.nextInt(256));
    bytes[6] = (bytes[6] & 0x0f) | 0x40;
    bytes[8] = (bytes[8] & 0x3f) | 0x80;
    final hex =
        bytes.map((byte) => byte.toRadixString(16).padLeft(2, '0')).join();
    final requestId =
        '${hex.substring(0, 8)}-${hex.substring(8, 12)}-${hex.substring(12, 16)}-${hex.substring(16, 20)}-${hex.substring(20)}';
    return request('/sermons/$sermonId/conversation/messages',
        method: 'POST',
        auth: true,
        body: {'question': question.trim(), 'client_request_id': requestId});
  }

  Future<Map<String, dynamic>> uploadSermonCompanionAttachment(
      {required int companionId,
      required String filePath,
      required String kind,
      String? language,
      void Function(int sent, int total)? onProgress}) async {
    final request = http.MultipartRequest(
        'POST',
        Uri.parse(
            '${AppConfig.apiBaseUrl}/sermon-companions/$companionId/attachments'));
    request.headers['Accept'] = 'application/json';
    final token = await _storage.read(key: 'luma_access_token');
    if (token != null) request.headers['Authorization'] = 'Bearer $token';
    request.fields['kind'] = kind;
    if (kind == 'audio' && language != null) {
      request.fields['language'] = language;
    }
    final file = File(filePath);
    final length = await file.length();
    var sent = 0;
    request.files.add(http.MultipartFile(
        'file',
        file.openRead().map((chunk) {
          sent += chunk.length;
          onProgress?.call(sent, length);
          return chunk;
        }),
        length,
        filename: file.uri.pathSegments.last,
        contentType: attachmentContentType(filePath)));
    final response =
        await _client.send(request).timeout(const Duration(seconds: 90));
    final body = await response.stream.bytesToString();
    dynamic payload = body.isEmpty ? <String, dynamic>{} : jsonDecode(body);
    if (response.statusCode < 200 || response.statusCode >= 300) {
      final map = payload is Map
          ? payload.cast<String, dynamic>()
          : <String, dynamic>{};
      throw ApiException(
          map['message'] as String? ??
              'Attachment upload failed. Please try again.',
          statusCode: response.statusCode,
          fields: (map['errors'] as Map?)?.cast<String, dynamic>() ?? {},
          retryAfterSeconds: retryAfter(map, response.headers));
    }
    return payload is Map
        ? payload.cast<String, dynamic>()
        : <String, dynamic>{'data': payload};
  }

  Future<dynamic> requestAny(String path,
      {String method = 'GET',
      Map<String, dynamic>? body,
      bool auth = false,
      Map<String, String>? query,
      String? idempotencyKey}) async {
    if (path == '/bible-studies' && method == 'POST' && body != null) {
      body = {...body};
      final reference = body['reader_reference'];
      if (reference is String) {
        final parsed = parseBibleReaderReference(reference);
        if (parsed != null) {
          body['reader_reference'] = parsed;
        } else {
          body.remove('reader_reference');
        }
      }
      body['depth'] = body['depth'] == 'quick'
          ? 'quick_read'
          : body['depth'] == 'deep'
              ? 'go_deeper'
              : body['depth'];
    }
    final uri = Uri.parse('${AppConfig.apiBaseUrl}$path')
        .replace(queryParameters: query);
    final headers = <String, String>{
      'Accept': 'application/json',
      'Content-Type': 'application/json'
    };
    if (idempotencyKey != null) headers['Idempotency-Key'] = idempotencyKey;
    if (auth) {
      final token = await _storage.read(key: 'luma_access_token');
      if (token != null) headers['Authorization'] = 'Bearer $token';
    }
    late http.Response response;
    try {
      response = await (switch (method) {
        'POST' => _client.post(uri,
            headers: headers, body: body == null ? null : jsonEncode(body)),
        'PATCH' => _client.patch(uri,
            headers: headers, body: body == null ? null : jsonEncode(body)),
        'PUT' => _client.put(uri,
            headers: headers, body: body == null ? null : jsonEncode(body)),
        'DELETE' => _client.delete(uri,
            headers: headers, body: body == null ? null : jsonEncode(body)),
        _ => _client.get(uri, headers: headers),
      })
          .timeout(const Duration(seconds: 60));
    } on TimeoutException {
      throw const ApiException(
          'The server took too long to respond. Please try again.');
    } on SocketException {
      throw const ApiException(
          'You appear to be offline. Check your connection and try again.');
    } on http.ClientException {
      throw const ApiException(
          'LUMA could not reach the server. Please try again.');
    }
    dynamic payload = <String, dynamic>{};
    if (response.body.isNotEmpty) {
      try {
        payload = jsonDecode(response.body);
      } on FormatException {
        throw ApiException(
          'The server returned an invalid response. Please try again.',
          statusCode: response.statusCode,
        );
      }
    }
    if (response.statusCode < 200 || response.statusCode >= 300) {
      final map = payload is Map
          ? payload.cast<String, dynamic>()
          : <String, dynamic>{};
      throw ApiException(
          map['message'] as String? ??
              'Something went wrong. Please try again.',
          statusCode: response.statusCode,
          fields: (map['errors'] as Map?)?.cast<String, dynamic>() ?? {},
          retryAfterSeconds: retryAfter(map, response.headers));
    }
    return payload;
  }

  Future<Map<String, dynamic>> request(String path,
      {String method = 'GET',
      Map<String, dynamic>? body,
      bool auth = false,
      Map<String, String>? query,
      String? idempotencyKey}) async {
    final result = await requestAny(path,
        method: method,
        body: body,
        auth: auth,
        query: query,
        idempotencyKey: idempotencyKey);
    return result is Map
        ? result.cast<String, dynamic>()
        : <String, dynamic>{'data': result};
  }
}
