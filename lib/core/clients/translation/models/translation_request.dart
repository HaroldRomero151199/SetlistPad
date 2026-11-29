/// Request parameters for translating text between languages
class TranslationRequest {
  final String text;
  final String targetLanguage;
  final String sourceLanguage;
  final bool autoDetectSource;

  const TranslationRequest({
    required this.text,
    required this.targetLanguage,
    required this.sourceLanguage,
    this.autoDetectSource = false,
  });

  /// Query parameters for the Google Translate GTX endpoint
  Map<String, String> toGoogleQueryParams() {
    final sl = (autoDetectSource || sourceLanguage.trim().isEmpty)
        ? 'auto'
        : sourceLanguage;
    return {
      'client': 'gtx',
      'sl': sl,
      'tl': targetLanguage,
      'dt': 't',
      'q': text,
    };
  }

  /// Query parameters for the MyMemory fallback endpoint
  Map<String, String> toQueryParams() {
    return {
      'q': text,
      'langpair': '$sourceLanguage|$targetLanguage',
    };
  }
}
