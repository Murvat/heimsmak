import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;

import 'session.dart';

typedef JsonObject = Map<String, dynamic>;

class ApiFailure implements Exception {
  const ApiFailure(this.status, this.message);
  final int status;
  final String message;
  @override
  String toString() => message;
}

class ApiClient {
  ApiClient(this.session, {http.Client? client})
    : _client = client ?? http.Client(),
      origin = Uri.parse(
        const String.fromEnvironment(
          'API_BASE',
          defaultValue: 'http://10.0.2.2:8080',
        ),
      );

  final Session session;
  final Uri origin;
  final http.Client _client;

  Future<dynamic> request(
    String path, {
    JsonObject? body,
    bool auth = true,
  }) async {
    final uri = origin.resolve('/api$path');
    if (!origin.hasAuthority ||
        origin.userInfo.isNotEmpty ||
        (origin.scheme != 'https' &&
            !(kDebugMode && origin.scheme == 'http')) ||
        uri.origin != origin.origin ||
        !uri.path.startsWith('/api/')) {
      throw const ApiFailure(0, 'Set a reachable Heimsmak HTTPS API address.');
    }
    final token = auth ? await session.token() : null;
    final request = http.Request(body == null ? 'GET' : 'POST', uri)
      ..followRedirects = false;
    request.headers['Accept'] = 'application/json';
    if (token != null) request.headers['Authorization'] = 'Bearer $token';
    if (body != null) {
      request.headers['Content-Type'] = 'application/json';
      request.body = jsonEncode(body);
    }
    final response =
        await (() async => http.Response.fromStream(
          await _client.send(request),
        ))().timeout(
          const Duration(seconds: 20),
          onTimeout: () =>
              throw const ApiFailure(0, 'The server took too long to respond.'),
        );
    dynamic value;
    try {
      value = jsonDecode(utf8.decode(response.bodyBytes));
    } on FormatException {
      if (response.statusCode < 400) {
        throw const ApiFailure(
          0,
          'The server returned an unexpected response.',
        );
      }
    }
    if (response.statusCode >= 300) {
      throw ApiFailure(
        response.statusCode,
        value is JsonObject && value['error'] is String
            ? value['error']
            : response.statusCode == 401
            ? 'Please sign in again.'
            : 'The request could not be completed.',
      );
    }
    return value;
  }

  Future<List<JsonObject>> list(String path) async =>
      (await request(path) as List).cast<JsonObject>();
  void close() => _client.close();
}

String money(int cents) {
  final whole = cents ~/ 100;
  final fraction = cents % 100;
  return fraction == 0
      ? '$whole zł'
      : '$whole,${fraction.toString().padLeft(2, '0')} zł';
}
