/// Configuration and endpoint constants for external API clients
abstract final class ApiConfig {
  // LRCLIB API Configuration
  static const String lrclibBaseUrl = 'https://lrclib.net/api';
  static const String lrclibGetPath = '/get';
  static const String lrclibSearchPath = '/search';
  static const String appUserAgent =
      'SetlistPad/1.0 (https://github.com/HaroldRomero151199/SetlistPad)';

  // Lyrics.ovh API Configuration (fallback open lyrics provider)
  static const String lyricsOvhBaseUrl = 'https://api.lyrics.ovh/v1';

  // YouTube API Configuration
  static const String youtubeOembedBaseUrl = 'https://www.youtube.com/oembed';
  static const String youtubeWatchBaseUrl = 'https://www.youtube.com/watch';
  static const String youtubePlaylistBaseUrl = 'https://www.youtube.com/playlist';
  static const String youtubeFeedsVideosUrl =
      'https://www.youtube.com/feeds/videos.xml';
  static const String youtubeiBrowseUrl =
      'https://www.youtube.com/youtubei/v1/browse';

  // Translation API Configuration (Google Translate primary + MyMemory fallback)
  static const String googleTranslateBaseUrl =
      'https://translate.googleapis.com/translate_a/single';
  static const String translationBaseUrl =
      'https://api.mymemory.translated.net/get';
}
