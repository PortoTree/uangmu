import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:uangmu/features/voice/data/services/gemini_proxy_client.dart';

void main() {
  group('GeminiProxyClient', () {
    test(
      'sends the user session and one request identity to the proxy',
      () async {
        final client = GeminiProxyClient(
          endpoint: Uri.parse(
            'https://project.supabase.co/functions/v1/gemini-proxy',
          ),
          publishableKey: 'publishable-test',
          accessTokenProvider: () async => 'user-jwt',
          httpClient: MockClient((request) async {
            expect(request.headers['authorization'], 'Bearer user-jwt');
            expect(request.headers['apikey'], 'publishable-test');
            final body = jsonDecode(request.body) as Map<String, dynamic>;
            expect(body['requestId'], 'f98c1d73-9181-4f3a-8fd5-d50f82dcb8ef');
            expect(body['callKind'], 'primary');
            expect(body['request'], {'contents': []});
            return http.Response('{"candidates":[]}', 200);
          }),
        );

        final response = await client.send(
          requestId: 'f98c1d73-9181-4f3a-8fd5-d50f82dcb8ef',
          callKind: GeminiProxyCallKind.primary,
          request: {'contents': []},
        );

        expect(response.statusCode, 200);
        expect(response.body, '{"candidates":[]}');
      },
    );

    test(
      'returns quota details when the server rejects an exhausted prompt',
      () async {
        final client = GeminiProxyClient(
          endpoint: Uri.parse(
            'https://project.supabase.co/functions/v1/gemini-proxy',
          ),
          publishableKey: 'publishable-test',
          accessTokenProvider: () async => 'user-jwt',
          httpClient: MockClient(
            (_) async => http.Response(
              jsonEncode({
                'code': 'PROMPT_QUOTA_EXHAUSTED',
                'message': 'Jatah habis',
                'used': 5,
                'limit': 5,
                'resetAt': '2026-12-07T17:00:00.000Z',
              }),
              429,
            ),
          ),
        );

        await expectLater(
          client.send(
            requestId: 'f98c1d73-9181-4f3a-8fd5-d50f82dcb8ef',
            callKind: GeminiProxyCallKind.primary,
            request: {'contents': []},
          ),
          throwsA(
            isA<GeminiProxyException>()
                .having((error) => error.code, 'code', 'PROMPT_QUOTA_EXHAUSTED')
                .having((error) => error.used, 'used', 5)
                .having((error) => error.limit, 'limit', 5),
          ),
        );
      },
    );

    test('does not send requests without a signed-in session token', () async {
      final client = GeminiProxyClient(
        endpoint: Uri.parse(
          'https://project.supabase.co/functions/v1/gemini-proxy',
        ),
        publishableKey: 'publishable-test',
        accessTokenProvider: () async => null,
        httpClient: MockClient((_) async => throw StateError('must not send')),
      );

      await expectLater(
        client.send(
          requestId: 'f98c1d73-9181-4f3a-8fd5-d50f82dcb8ef',
          callKind: GeminiProxyCallKind.primary,
          request: {'contents': []},
        ),
        throwsA(
          isA<GeminiProxyException>().having(
            (error) => error.code,
            'code',
            'AUTH_REQUIRED',
          ),
        ),
      );
    });
  });
}
