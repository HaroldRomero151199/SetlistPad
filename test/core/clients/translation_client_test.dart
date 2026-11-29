import 'dart:convert';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:setlist_pad/core/clients/clients.dart';

void main() {
  group('TranslationClient Tests', () {
    test('translate uses Google GTX as primary and parses nested JSON array',
        () async {
      final mockClient = MockClient((request) async {
        expect(request.url.host, 'translate.googleapis.com');
        expect(request.url.queryParameters['client'], 'gtx');
        expect(request.url.queryParameters['q'], 'Hello World');
        expect(request.url.queryParameters['sl'], 'en');
        expect(request.url.queryParameters['tl'], 'es');
        expect(request.url.queryParameters['dt'], 't');
        return http.Response(
          jsonEncode([
            [
              ['Hola Mundo', 'Hello World', null, null, 3],
            ],
            null,
            'en',
          ]),
          200,
        );
      });

      final client = TranslationClient(client: mockClient);
      final response = await client.translate(
        const TranslationRequest(
          text: 'Hello World',
          targetLanguage: 'es',
          sourceLanguage: 'en',
        ),
      );

      expect(response, isNotNull);
      expect(response!.isSuccessful, isTrue);
      expect(response.translatedText, 'Hola Mundo');
      expect(response.statusCode, 200);
    });

    test('translate sends sl=auto to Google GTX when autoDetectSource is true',
        () async {
      final mockClient = MockClient((request) async {
        expect(request.url.queryParameters['sl'], 'auto');
        return http.Response(
          jsonEncode([
            [
              ['Hola', 'Hello'],
            ],
          ]),
          200,
        );
      });

      final client = TranslationClient(client: mockClient);
      final text = await client.translateText(
        text: 'Hello',
        targetLanguage: 'es',
        sourceLanguage: 'en',
        autoDetectSource: true,
      );

      expect(text, 'Hola');
    });

    test('translate falls back to MyMemory when Google GTX fails or rate-limits',
        () async {
      final calledHosts = <String>[];
      final mockClient = MockClient((request) async {
        calledHosts.add(request.url.host);
        if (request.url.host == 'translate.googleapis.com') {
          return http.Response('Too Many Requests', 429);
        }
        expect(request.url.host, 'api.mymemory.translated.net');
        expect(request.url.queryParameters['q'], 'Hello World');
        expect(request.url.queryParameters['langpair'], 'en|es');
        return http.Response(
          jsonEncode({
            'responseData': {'translatedText': 'Hola Mundo', 'match': 1},
            'responseStatus': 200,
          }),
          200,
        );
      });

      final client = TranslationClient(client: mockClient);
      final response = await client.translate(
        const TranslationRequest(
          text: 'Hello World',
          targetLanguage: 'es',
          sourceLanguage: 'en',
          autoDetectSource: true,
        ),
      );

      expect(calledHosts, [
        'translate.googleapis.com',
        'api.mymemory.translated.net',
      ]);
      expect(response, isNotNull);
      expect(response!.isSuccessful, isTrue);
      expect(response.translatedText, 'Hola Mundo');
    });

    test('translate returns empty text without HTTP call when text is empty',
        () async {
      var called = false;
      final mockClient = MockClient((request) async {
        called = true;
        return http.Response('', 200);
      });

      final client = TranslationClient(client: mockClient);
      final response = await client.translate(
        const TranslationRequest(
          text: '   ',
          targetLanguage: 'es',
          sourceLanguage: 'en',
        ),
      );

      expect(called, isFalse);
      expect(response, isNotNull);
      expect(response!.translatedText, '');
    });

    test('translate returns null when both Google GTX and MyMemory fail',
        () async {
      final mockClient = MockClient((request) async {
        return http.Response('Error', 500);
      });

      final client = TranslationClient(client: mockClient);
      final response = await client.translate(
        const TranslationRequest(
          text: 'Hello',
          targetLanguage: 'es',
          sourceLanguage: 'en',
        ),
      );

      expect(response, isNull);
    });

    test('translate returns null on client exception', () async {
      final mockClient = MockClient((request) async {
        throw Exception('Network disconnected');
      });

      final client = TranslationClient(client: mockClient);
      final response = await client.translate(
        const TranslationRequest(
          text: 'Hello',
          targetLanguage: 'es',
          sourceLanguage: 'en',
        ),
      );

      expect(response, isNull);
    });

    test('translateText concatenates multiple Google GTX chunks cleanly',
        () async {
      final mockClient = MockClient((request) async {
        return http.Response(
          jsonEncode([
            [
              ['Hola\n', 'Hello\n'],
              ['Mundo', 'World'],
            ],
          ]),
          200,
        );
      });

      final client = TranslationClient(client: mockClient);
      final text = await client.translateText(
        text: 'Hello\nWorld',
        targetLanguage: 'es',
      );

      expect(text, 'Hola\nMundo');
    });
  });
}
