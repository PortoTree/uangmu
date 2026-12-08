import 'dart:convert';

import 'package:http/http.dart' as http;

enum GeminiProxyCallKind { primary, synthesis }

class GeminiProxyException implements Exception {
  final String code;
  final String message;
  final int statusCode;
  final int? used;
  final int? limit;
  final DateTime? resetAt;

  const GeminiProxyException({
    required this.code,
    required this.message,
    required this.statusCode,
    this.used,
    this.limit,
    this.resetAt,
  });

  @override
  String toString() => message;
}

class GeminiProxyClient {
  final Uri endpoint;
  final String publishableKey;
  final Future<String?> Function() accessTokenProvider;
  final http.Client _httpClient;

  GeminiProxyClient({
    required this.endpoint,
    required this.publishableKey,
    required this.accessTokenProvider,
    http.Client? httpClient,
  }) : _httpClient = httpClient ?? http.Client();

  Future<http.Response> send({
    required String requestId,
    required GeminiProxyCallKind callKind,
    required Map<String, dynamic> request,
  }) async {
    final accessToken = await accessTokenProvider();
    if (accessToken == null || accessToken.trim().isEmpty) {
      throw const GeminiProxyException(
        code: 'AUTH_REQUIRED',
        message: 'Sesi tamu belum siap. Periksa koneksi lalu coba lagi.',
        statusCode: 401,
      );
    }

    final http.Response response;
    try {
      response = await _httpClient
          .post(
            endpoint,
            headers: {
              'authorization': 'Bearer ${accessToken.trim()}',
              'apikey': publishableKey,
              'content-type': 'application/json',
            },
            body: jsonEncode({
              'requestId': requestId,
              'callKind': callKind.name,
              'request': request,
            }),
          )
          .timeout(const Duration(seconds: 55));
    } catch (error) {
      throw GeminiProxyException(
        code: 'PROXY_UNAVAILABLE',
        message: 'Layanan asisten tidak dapat dihubungi: $error',
        statusCode: 503,
      );
    }

    if (response.statusCode >= 200 && response.statusCode < 300) {
      return response;
    }

    Map<String, dynamic> errorJson = const {};
    try {
      final decoded = jsonDecode(response.body);
      if (decoded is Map<String, dynamic>) errorJson = decoded;
    } catch (_) {}

    throw GeminiProxyException(
      code: errorJson['code'] as String? ?? 'PROXY_REQUEST_FAILED',
      message:
          errorJson['message'] as String? ??
          'Asisten gagal memproses permintaan. Silakan coba lagi.',
      statusCode: response.statusCode,
      used: (errorJson['used'] as num?)?.toInt(),
      limit: (errorJson['limit'] as num?)?.toInt(),
      resetAt: DateTime.tryParse(errorJson['resetAt'] as String? ?? ''),
    );
  }
}
