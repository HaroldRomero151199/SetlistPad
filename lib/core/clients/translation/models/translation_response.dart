/// Normalized response object containing translated text and status
class TranslationResponse {
  final String translatedText;
  final int statusCode;
  final String? statusDetails;

  const TranslationResponse({
    required this.translatedText,
    required this.statusCode,
    this.statusDetails,
  });

  bool get isSuccessful => statusCode == 200 && translatedText.isNotEmpty;

  /// Parses a Google Translate GTX nested JSON array response
  factory TranslationResponse.fromGoogleJson(dynamic json) {
    if (json is! List || json.isEmpty || json[0] is! List) {
      return const TranslationResponse(translatedText: '', statusCode: 500);
    }

    final buffer = StringBuffer();
    for (final chunk in json[0] as List) {
      if (chunk is List && chunk.isNotEmpty && chunk[0] is String) {
        buffer.write(chunk[0] as String);
      }
    }

    final translated = buffer.toString();
    return TranslationResponse(
      translatedText: translated,
      statusCode: translated.isNotEmpty ? 200 : 500,
    );
  }

  /// Parses a MyMemory JSON object response
  factory TranslationResponse.fromJson(Map<String, dynamic> json) {
    final responseData = json['responseData'] as Map<String, dynamic>?;
    final translated = responseData?['translatedText'] as String? ?? '';
    final status = json['responseStatus'] is int
        ? json['responseStatus'] as int
        : int.tryParse(json['responseStatus']?.toString() ?? '200') ?? 200;
    final details = json['responseDetails'] as String?;

    return TranslationResponse(
      translatedText: translated,
      statusCode: status,
      statusDetails: details,
    );
  }
}
