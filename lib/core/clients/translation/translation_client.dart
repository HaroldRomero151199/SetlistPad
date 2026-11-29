import 'dart:convert';
import 'package:http/http.dart' as http;
import '../../config/api_config.dart';
import 'models/translation_request.dart';
import 'models/translation_response.dart';

/// HTTP client for querying translation endpoints with Google Translate primary
/// and MyMemory fallback on rate limit or failure
class TranslationClient {
  final http.Client _client;
  final String _googleBaseUrl;
  final String _fallbackBaseUrl;

  TranslationClient({
    http.Client? client,
    String? baseUrl,
    String? fallbackBaseUrl,
  })  : _client = client ?? http.Client(),
        _googleBaseUrl = baseUrl ?? ApiConfig.googleTranslateBaseUrl,
        _fallbackBaseUrl = fallbackBaseUrl ?? ApiConfig.translationBaseUrl;

  /// Translates text according to [request]. Returns [TranslationResponse] or null on failure.
  Future<TranslationResponse?> translate(TranslationRequest request) async {
    if (request.text.trim().isEmpty) {
      return const TranslationResponse(
        translatedText: '',
        statusCode: 200,
      );
    }

    final googleResult = await _translateWithGoogle(request);
    if (googleResult != null && googleResult.isSuccessful) {
      return googleResult;
    }

    return _translateWithMyMemory(request);
  }

  Future<TranslationResponse?> _translateWithGoogle(
    TranslationRequest request,
  ) async {
    try {
      final uri = Uri.parse(_googleBaseUrl).replace(
        queryParameters: request.toGoogleQueryParams(),
      );

      final response = await _client.get(
        uri,
        headers: {
          'User-Agent': ApiConfig.appUserAgent,
          'Accept': 'application/json',
        },
      );

      if (response.statusCode == 200) {
        final data = jsonDecode(response.body);
        final parsed = TranslationResponse.fromGoogleJson(data);
        if (parsed.isSuccessful) {
          return parsed;
        }
      }
    } catch (_) {
      // Fall through to secondary translation provider
    }
    return null;
  }

  Future<TranslationResponse?> _translateWithMyMemory(
    TranslationRequest request,
  ) async {
    try {
      final uri = Uri.parse(_fallbackBaseUrl).replace(
        queryParameters: request.toQueryParams(),
      );

      final response = await _client.get(
        uri,
        headers: {
          'User-Agent': ApiConfig.appUserAgent,
          'Accept': 'application/json',
        },
      );

      if (response.statusCode == 200) {
        final data = jsonDecode(response.body);
        if (data is Map<String, dynamic>) {
          final parsed = TranslationResponse.fromJson(data);
          if (parsed.isSuccessful) {
            return parsed;
          }
        }
      }
    } catch (_) {
      // Graceful fallback on network or parsing failure
    }
    return null;
  }

  /// Convenience method returning translated string directly, or null on error
  Future<String?> translateText({
    required String text,
    required String targetLanguage,
    String? sourceLanguage,
    bool autoDetectSource = false,
  }) async {
    final cleanTarget = targetLanguage.toLowerCase().trim();
    final hasExplicitSource =
        sourceLanguage != null && sourceLanguage.trim().isNotEmpty;
    final resolvedSource = hasExplicitSource
        ? sourceLanguage.toLowerCase().trim()
        : (cleanTarget == 'en' ? 'es' : 'en');

    final response = await translate(
      TranslationRequest(
        text: text,
        targetLanguage: cleanTarget,
        sourceLanguage: resolvedSource,
        autoDetectSource: autoDetectSource,
      ),
    );

    if (response != null && response.isSuccessful) {
      return response.translatedText;
    }
    return null;
  }
}
