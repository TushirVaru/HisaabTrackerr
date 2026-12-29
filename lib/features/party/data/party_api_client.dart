import 'dart:convert';
import 'package:http/http.dart' as http;

/// Typed error returned by the PartyTracker website API client.
class PartyApiException implements Exception {
  final int? statusCode;
  final String message;

  const PartyApiException(this.message, {this.statusCode});

  bool get isUnauthorized => statusCode == 401;

  @override
  String toString() => message;
}

/// Thin HTTP client for the PartyTracker Netlify Functions API.
class PartyApiClient {
  final String baseUrl;
  final http.Client _http;
  final Future<String?> Function() _readToken;
  final Future<void> Function()? _onUnauthorized;

  PartyApiClient({
    required this.baseUrl,
    required Future<String?> Function() readToken,
    Future<void> Function()? onUnauthorized,
    http.Client? httpClient,
  })  : _readToken = readToken,
        _onUnauthorized = onUnauthorized,
        _http = httpClient ?? http.Client();

  String get _normalizedBase => baseUrl.trim().replaceAll(RegExp(r'/+$'), '');

  Uri _buildUri(String path, [Map<String, String>? query]) {
    if (_normalizedBase.isEmpty) {
      throw const PartyApiException(
        'PartyTracker API URL is not configured. Set PARTYTRACKER_API_BASE_URL.',
      );
    }
    final cleanPath = path.startsWith('/') ? path : '/$path';
    final uri = Uri.parse('$_normalizedBase$cleanPath');
    if (query == null || query.isEmpty) return uri;
    return uri.replace(queryParameters: query);
  }

  Future<Map<String, dynamic>> get(
    String path, {
    Map<String, String>? query,
    bool auth = true,
  }) =>
      _send('GET', path, query: query, auth: auth);

  Future<Map<String, dynamic>> post(
    String path, {
    Map<String, dynamic>? body,
    bool auth = true,
  }) =>
      _send('POST', path, body: body, auth: auth);

  Future<Map<String, dynamic>> patch(
    String path, {
    Map<String, dynamic>? body,
    bool auth = true,
  }) =>
      _send('PATCH', path, body: body, auth: auth);

  Future<Map<String, dynamic>> _send(
    String method,
    String path, {
    Map<String, String>? query,
    Map<String, dynamic>? body,
    bool auth = true,
  }) async {
    final uri = _buildUri(path, query);
    final headers = <String, String>{
      'Content-Type': 'application/json',
      'Accept': 'application/json',
    };

    if (auth) {
      final token = await _readToken();
      if (token != null && token.isNotEmpty) {
        headers['Authorization'] = 'Bearer $token';
      }
    }

    late http.Response response;
    try {
      final encoded = body == null ? null : jsonEncode(body);
      switch (method) {
        case 'GET':
          response = await _http.get(uri, headers: headers);
          break;
        case 'POST':
          response = await _http.post(uri, headers: headers, body: encoded);
          break;
        case 'PATCH':
          response = await _http.patch(uri, headers: headers, body: encoded);
          break;
        default:
          throw PartyApiException('Unsupported HTTP method: $method');
      }
    } catch (e) {
      if (e is PartyApiException) rethrow;
      throw PartyApiException('Unable to reach PartyTracker server: $e');
    }

    Map<String, dynamic> decoded = const {};
    if (response.body.isNotEmpty) {
      try {
        final raw = jsonDecode(response.body);
        if (raw is Map<String, dynamic>) {
          decoded = raw;
        }
      } catch (_) {
        // Non-JSON response body
      }
    }

    if (response.statusCode == 401 && auth) {
      await _onUnauthorized?.call();
      throw PartyApiException(
        decoded['error']?.toString() ?? 'Session expired. Please sign in again.',
        statusCode: 401,
      );
    }

    if (response.statusCode < 200 || response.statusCode >= 300) {
      throw PartyApiException(
        decoded['error']?.toString() ?? 'Request failed (${response.statusCode})',
        statusCode: response.statusCode,
      );
    }

    return decoded;
  }
}
