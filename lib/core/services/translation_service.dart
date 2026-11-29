import 'package:hive/hive.dart';
import '../clients/translation/translation_client.dart';
import '../../features/songs/domain/models/bilingual_line.dart';
import '../../features/songs/presentation/utils/bilingual_lyrics_parser.dart';
import 'utils/language_detector.dart';

/// Domain service managing lyrics translation, interlinear alignment, and Hive caching
class TranslationService {
  /// Cache key prefix identifying translations from the v2 (context-aware) engine
  static const String cacheVersionPrefix = 'v2_';
  static const int _maxBatchChars = 1200;
  static const int _maxBatchLines = 30;

  final TranslationClient _client;
  final Box<String>? _cacheBox;
  final BilingualLyricsParser _parser;
  final LanguageDetector _languageDetector;

  TranslationService({
    TranslationClient? client,
    Box<String>? cacheBox,
    BilingualLyricsParser? parser,
    LanguageDetector? languageDetector,
  })  : _client = client ?? TranslationClient(),
        _cacheBox = cacheBox,
        _parser = parser ?? const BilingualLyricsParser(),
        _languageDetector = languageDetector ?? const LanguageDetector();

  /// Removes legacy pre-v2 cached translations so stale results are re-fetched
  static Future<void> clearLegacyCache(Box<String>? cacheBox) async {
    if (cacheBox == null || !cacheBox.isOpen) return;
    final legacyKeys = cacheBox.keys
        .where((key) => key is! String || !key.startsWith(cacheVersionPrefix))
        .toList();
    if (legacyKeys.isNotEmpty) {
      await cacheBox.deleteAll(legacyKeys);
    }
  }

  /// Computes a unique cache key including version prefix, song ID (if present),
  /// lyrics fingerprint hash, and target language
  String computeCacheKey({
    String? songId,
    required String lyrics,
    required String targetLanguage,
  }) {
    final lyricsHash = lyrics.trim().hashCode.abs();
    final cleanLang = targetLanguage.toLowerCase().trim();
    if (songId != null && songId.isNotEmpty) {
      return '$cacheVersionPrefix${songId}_${lyricsHash}_$cleanLang';
    }
    return '${cacheVersionPrefix}hash_${lyricsHash}_$cleanLang';
  }

  /// Translates full lyrics preserving structure, empty lines, and verse order.
  /// Sends batches of lines together to preserve lyrical context, falling back
  /// to per-line translation if line alignment diverges.
  Future<List<BilingualLine>> translateLyrics({
    required String lyrics,
    required String targetLanguage,
    String? songId,
    String? sourceLanguage,
  }) async {
    if (lyrics.trim().isEmpty) return const [];

    final cacheKey = computeCacheKey(
      songId: songId,
      lyrics: lyrics,
      targetLanguage: targetLanguage,
    );

    // 1. Check local Hive cache (v2 entries only)
    if (_cacheBox != null && _cacheBox.isOpen) {
      final cached = _cacheBox.get(cacheKey);
      if (cached != null && cached.isNotEmpty) {
        return _parser.parse(originalLyrics: lyrics, translatedLyrics: cached);
      }
    }

    // Resolve ISO source language for fallback providers, while allowing
    // primary provider auto-detection when sourceLanguage is unspecified.
    final hasExplicitSource = sourceLanguage != null &&
        sourceLanguage.trim().isNotEmpty &&
        sourceLanguage != 'autodetect';
    final resolvedSource = hasExplicitSource
        ? sourceLanguage.toLowerCase().trim()
        : _languageDetector.detectLanguage(
            lyrics,
            targetLanguage: targetLanguage,
          );
    final autoDetectSource = !hasExplicitSource;

    final rawLines = _parser.splitLines(lyrics);
    final nonEmptyIndices = <int>[
      for (var i = 0; i < rawLines.length; i++)
        if (rawLines[i].trim().isNotEmpty) i,
    ];

    if (nonEmptyIndices.isEmpty) return const [];

    // 2. Partition non-empty lines into context-preserving batches
    final batches = _buildBatches(nonEmptyIndices, rawLines);
    final translatedByIndex = <int, String>{};

    for (final batchIndices in batches) {
      final handledAsBatch = await _tryTranslateBatch(
        batchIndices: batchIndices,
        rawLines: rawLines,
        targetLanguage: targetLanguage,
        sourceLanguage: resolvedSource,
        autoDetectSource: autoDetectSource,
        translatedByIndex: translatedByIndex,
      );

      if (!handledAsBatch) {
        await _translateBatchIndividually(
          batchIndices: batchIndices,
          rawLines: rawLines,
          targetLanguage: targetLanguage,
          sourceLanguage: resolvedSource,
          autoDetectSource: autoDetectSource,
          translatedByIndex: translatedByIndex,
        );
      }
    }

    // 3. Assemble full translated text matching original line positions
    final translatedLyrics = List.generate(rawLines.length, (i) {
      if (rawLines[i].trim().isEmpty) return '';
      return translatedByIndex[i] ?? '';
    }).join('\n');

    // 4. Cache translation in Hive ONLY if all non-empty lines succeeded
    final isComplete = translatedByIndex.length == nonEmptyIndices.length;
    if (isComplete && _cacheBox != null && _cacheBox.isOpen) {
      await _cacheBox.put(cacheKey, translatedLyrics);
    }

    return _parser.parse(
      originalLyrics: lyrics,
      translatedLyrics: translatedLyrics,
    );
  }

  List<List<int>> _buildBatches(
    List<int> nonEmptyIndices,
    List<String> rawLines,
  ) {
    final batches = <List<int>>[];
    var currentBatch = <int>[];
    var currentChars = 0;

    for (final index in nonEmptyIndices) {
      final lineLength = rawLines[index].trim().length + 1;
      final exceedsLimit = currentBatch.isNotEmpty &&
          (currentBatch.length >= _maxBatchLines ||
              currentChars + lineLength > _maxBatchChars);

      if (exceedsLimit) {
        batches.add(currentBatch);
        currentBatch = <int>[];
        currentChars = 0;
      }

      currentBatch.add(index);
      currentChars += lineLength;
    }

    if (currentBatch.isNotEmpty) {
      batches.add(currentBatch);
    }
    return batches;
  }

  Future<bool> _tryTranslateBatch({
    required List<int> batchIndices,
    required List<String> rawLines,
    required String targetLanguage,
    required String sourceLanguage,
    required bool autoDetectSource,
    required Map<int, String> translatedByIndex,
  }) async {
    try {
      final batchLines =
          batchIndices.map((idx) => rawLines[idx].trim()).toList();
      final translatedBlock = await _client.translateText(
        text: batchLines.join('\n'),
        targetLanguage: targetLanguage,
        sourceLanguage: sourceLanguage,
        autoDetectSource: autoDetectSource,
      );

      if (translatedBlock == null || translatedBlock.trim().isEmpty) {
        return false;
      }

      final normalized = translatedBlock
          .replaceAll('\r\n', '\n')
          .replaceAll('\r', '\n');
      final split = normalized.split('\n');
      if (split.length == batchLines.length + 1 && split.last.trim().isEmpty) {
        split.removeLast();
      }

      if (split.length != batchLines.length ||
          split.any((line) => line.trim().isEmpty)) {
        return false;
      }

      for (var i = 0; i < batchIndices.length; i++) {
        translatedByIndex[batchIndices[i]] = split[i].trim();
      }
      return true;
    } catch (_) {
      return false;
    }
  }

  Future<void> _translateBatchIndividually({
    required List<int> batchIndices,
    required List<String> rawLines,
    required String targetLanguage,
    required String sourceLanguage,
    required bool autoDetectSource,
    required Map<int, String> translatedByIndex,
  }) async {
    final lineCache = <String, String>{};
    for (final index in batchIndices) {
      final trimmed = rawLines[index].trim();
      if (lineCache.containsKey(trimmed)) {
        translatedByIndex[index] = lineCache[trimmed]!;
        continue;
      }

      try {
        final translated = await _client.translateText(
          text: trimmed,
          targetLanguage: targetLanguage,
          sourceLanguage: sourceLanguage,
          autoDetectSource: autoDetectSource,
        );
        if (translated != null && translated.trim().isNotEmpty) {
          final clean = translated.trim();
          lineCache[trimmed] = clean;
          translatedByIndex[index] = clean;
        }
      } catch (_) {
        // Keep translating remaining lines even if a single line fails
      }
    }
  }

  /// Evicts the cached translation for a given song and target language
  Future<void> clearCache({
    String? songId,
    required String lyrics,
    required String targetLanguage,
  }) async {
    if (_cacheBox != null && _cacheBox.isOpen) {
      final key = computeCacheKey(
        songId: songId,
        lyrics: lyrics,
        targetLanguage: targetLanguage,
      );
      await _cacheBox.delete(key);
    }
  }
}
