import 'dart:convert';
import 'dart:io';
import 'package:flutter_test/flutter_test.dart';
import 'package:hive/hive.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:setlist_pad/core/clients/translation/translation.dart';
import 'package:setlist_pad/core/services/services.dart';

http.Response _googleResponse(String translatedText) {
  return http.Response(
    jsonEncode([
      [
        [translatedText, 'src'],
      ],
    ]),
    200,
  );
}

void main() {
  group('TranslationService Tests', () {
    late Directory tempDir;
    late Box<String> cacheBox;

    setUp(() async {
      tempDir = await Directory.systemTemp.createTemp('hive_trans_test_');
      Hive.init(tempDir.path);
      cacheBox = await Hive.openBox<String>('test_trans_box');
    });

    tearDown(() async {
      await cacheBox.close();
      await Hive.deleteBoxFromDisk('test_trans_box');
      if (tempDir.existsSync()) {
        await tempDir.delete(recursive: true);
      }
    });

    test(
        'translates multi-line lyrics in one context batch preserving blank lines and caches under v2 key',
        () async {
      var callCount = 0;
      final mockClient = MockClient((request) async {
        callCount++;
        final q = request.url.queryParameters['q'];
        expect(q, 'Hello\nWorld');
        return _googleResponse('Hola\nMundo');
      });

      final translationClient = TranslationClient(client: mockClient);
      final service = TranslationService(
        client: translationClient,
        cacheBox: cacheBox,
      );

      const lyrics = 'Hello\n\nWorld';

      // First call - should translate as 1 context-preserving batch
      final lines1 = await service.translateLyrics(
        lyrics: lyrics,
        targetLanguage: 'es',
        songId: 'song-123',
      );

      expect(lines1.length, 3);
      expect(lines1[0].original, 'Hello');
      expect(lines1[0].translation, 'Hola');
      expect(lines1[1].isBlank, isTrue);
      expect(lines1[2].original, 'World');
      expect(lines1[2].translation, 'Mundo');
      expect(callCount, 1);

      // Check cache is populated with v2_ prefix
      final cacheKey = service.computeCacheKey(
        songId: 'song-123',
        lyrics: lyrics,
        targetLanguage: 'es',
      );
      expect(cacheKey, startsWith('v2_'));
      expect(cacheBox.get(cacheKey), 'Hola\n\nMundo');

      // Second call - should use cache with 0 additional calls
      final lines2 = await service.translateLyrics(
        lyrics: lyrics,
        targetLanguage: 'es',
        songId: 'song-123',
      );

      expect(callCount, 1); // Unchanged!
      expect(lines2.length, 3);
      expect(lines2[0].translation, 'Hola');
      expect(lines2[2].translation, 'Mundo');
    });

    test(
        'falls back to line-by-line translation when batch line count diverges',
        () async {
      final queriedTexts = <String>[];
      final mockClient = MockClient((request) async {
        final q = request.url.queryParameters['q'] ?? '';
        queriedTexts.add(q);
        if (q == 'Line 1\nLine 2') {
          // Simulate collapsed newline in batch response (1 line instead of 2)
          return _googleResponse('Línea 1 Línea 2');
        }
        if (q == 'Line 1') return _googleResponse('Línea 1');
        if (q == 'Line 2') return _googleResponse('Línea 2');
        return http.Response('Error', 500);
      });

      final service = TranslationService(
        client: TranslationClient(client: mockClient),
        cacheBox: cacheBox,
      );

      final lines = await service.translateLyrics(
        lyrics: 'Line 1\nLine 2',
        targetLanguage: 'es',
        songId: 'song-mismatch',
      );

      expect(queriedTexts, ['Line 1\nLine 2', 'Line 1', 'Line 2']);
      expect(lines.length, 2);
      expect(lines[0].translation, 'Línea 1');
      expect(lines[1].translation, 'Línea 2');
    });

    test('clearLegacyCache deletes pre-v2 entries while keeping v2 entries',
        () async {
      await cacheBox.put('song-1_12345_es', 'Old bad MyMemory translation');
      await cacheBox.put('hash_99999_es', 'Old hash translation');
      await cacheBox.put('v2_song-1_12345_es', 'New Google translation');

      await TranslationService.clearLegacyCache(cacheBox);

      expect(cacheBox.containsKey('song-1_12345_es'), isFalse);
      expect(cacheBox.containsKey('hash_99999_es'), isFalse);
      expect(cacheBox.get('v2_song-1_12345_es'), 'New Google translation');
    });

    test('clearCache deletes cached translation from Hive', () async {
      final service = TranslationService(
        cacheBox: cacheBox,
      );

      final key = service.computeCacheKey(
        songId: 'song-99',
        lyrics: 'Some text',
        targetLanguage: 'fr',
      );
      await cacheBox.put(key, 'Du texte');
      expect(cacheBox.containsKey(key), isTrue);

      await service.clearCache(
        songId: 'song-99',
        lyrics: 'Some text',
        targetLanguage: 'fr',
      );
      expect(cacheBox.containsKey(key), isFalse);
    });

    test('graceful fallback on API error without throwing', () async {
      final mockClient = MockClient((request) async {
        return http.Response('Server Error', 500);
      });

      final translationClient = TranslationClient(client: mockClient);
      final service = TranslationService(
        client: translationClient,
        cacheBox: cacheBox,
      );

      final lines = await service.translateLyrics(
        lyrics: 'Line 1\nLine 2',
        targetLanguage: 'es',
      );

      expect(lines.length, 2);
      expect(lines[0].original, 'Line 1');
      expect(lines[0].hasTranslation, isFalse);
      expect(lines[1].original, 'Line 2');
    });

    test('different lyrics revisions produce distinct cache keys', () {
      final service = TranslationService(cacheBox: cacheBox);
      final key1 = service.computeCacheKey(
        songId: 'song-1',
        lyrics: 'Original lyrics version 1',
        targetLanguage: 'es',
      );
      final key2 = service.computeCacheKey(
        songId: 'song-1',
        lyrics: 'Updated lyrics version 2 with new chords',
        targetLanguage: 'es',
      );
      expect(key1, isNot(equals(key2)));
    });

    test('partial translation failure does not cache incomplete results',
        () async {
      final mockClient = MockClient((request) async {
        final q = request.url.queryParameters['q'];
        if (q == 'Line 1') {
          return _googleResponse('Línea 1');
        }
        // Batch and Line 2 fail
        return http.Response('Internal Error', 500);
      });

      final translationClient = TranslationClient(client: mockClient);
      final service = TranslationService(
        client: translationClient,
        cacheBox: cacheBox,
      );

      const lyrics = 'Line 1\nLine 2';
      final cacheKey = service.computeCacheKey(
        songId: 'song-partial',
        lyrics: lyrics,
        targetLanguage: 'es',
      );

      final lines = await service.translateLyrics(
        lyrics: lyrics,
        targetLanguage: 'es',
        songId: 'song-partial',
      );

      expect(lines.length, 2);
      expect(lines[0].translation, 'Línea 1');
      expect(lines[1].hasTranslation, isFalse);

      // Verify incomplete result was NOT cached
      expect(cacheBox.containsKey(cacheKey), isFalse);
    });

    test('returns empty list for empty lyrics', () async {
      final service = TranslationService(cacheBox: cacheBox);
      final lines = await service.translateLyrics(
        lyrics: '   ',
        targetLanguage: 'es',
      );
      expect(lines, isEmpty);
    });
  });
}
