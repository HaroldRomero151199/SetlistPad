import 'dart:convert';
import 'package:http/http.dart' as http;
import '../../config/api_config.dart';
import 'models/youtube_oembed_request.dart';
import 'models/youtube_oembed_response.dart';
import 'models/youtube_playlist_request.dart';
import 'models/youtube_playlist_response.dart';
import 'models/youtube_playlist_track_item.dart';

/// HTTP client responsible for making direct requests to YouTube open endpoints
class YouTubeClient {
  final http.Client _client;

  YouTubeClient({http.Client? client}) : _client = client ?? http.Client();

  /// Fetches video metadata from YouTube's oEmbed open endpoint using [YouTubeOembedRequest].
  Future<YouTubeOembedResponse> fetchOEmbedData(
    YouTubeOembedRequest request,
  ) async {
    final oembedUri = Uri.parse(ApiConfig.youtubeOembedBaseUrl).replace(
      queryParameters: request.toQueryParameters(),
    );

    final response = await _client.get(oembedUri);
    if (response.statusCode != 200) {
      throw Exception(
        'Failed to fetch YouTube oEmbed data: ${response.statusCode}',
      );
    }

    final data = jsonDecode(response.body) as Map<String, dynamic>;
    return YouTubeOembedResponse.fromJson(data);
  }

  /// Fetches playlist metadata and tracks for a YouTube playlist using [YouTubePlaylistRequest].
  /// Employs a resilient approach: tries parsing the public playlist page (`ytInitialData`)
  /// and falls back to YouTube's Atom XML feed (`feeds/videos.xml?playlist_id=...`).
  Future<YouTubePlaylistResponse> fetchPlaylistData(
    YouTubePlaylistRequest request,
  ) async {
    final playlistId = request.playlistId.trim();
    if (playlistId.isEmpty) {
      throw const FormatException('Playlist ID cannot be empty');
    }

    YouTubePlaylistResponse? untitledWebPlaylist;
    // 1. Try parsing ytInitialData from the web playlist page
    try {
      final webUri = Uri.parse(ApiConfig.youtubePlaylistBaseUrl).replace(
        queryParameters: {'list': playlistId},
      );
      final webResponse = await _client.get(
        webUri,
        headers: {
          'User-Agent':
              'Mozilla/5.0 (Windows NT 10.0; Win64; x64) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/120.0.0.0 Safari/537.36',
          'Accept-Language': 'en-US,en;q=0.9',
        },
      );

      if (webResponse.statusCode == 200) {
        final parsed = await _fetchAndParseWebPlaylist(
          webResponse.body,
          playlistId,
        );
        if (parsed != null && parsed.tracks.isNotEmpty) {
          if (parsed.title.isNotEmpty) return parsed;
          untitledWebPlaylist = parsed;
        }
      }
    } catch (_) {
      // Fall through to Atom feed fallback
    }

    // 2. Fallback: Parse YouTube's official Atom XML feed
    try {
      final feedUri = Uri.parse(ApiConfig.youtubeFeedsVideosUrl).replace(
        queryParameters: {'playlist_id': playlistId},
      );
      final feedResponse = await _client.get(feedUri);

      if (feedResponse.statusCode == 200) {
        final parsed = _parseAtomFeed(feedResponse.body, playlistId);
        if (untitledWebPlaylist != null && parsed.title.isNotEmpty) {
          return YouTubePlaylistResponse(
            playlistId: playlistId,
            title: parsed.title,
            author: untitledWebPlaylist.author ?? parsed.author,
            tracks: untitledWebPlaylist.tracks,
            isComplete: untitledWebPlaylist.isComplete,
          );
        }
        if (untitledWebPlaylist != null) return untitledWebPlaylist;
        if (parsed.tracks.isNotEmpty) {
          return parsed;
        }
      }
    } catch (_) {
      // Fall through to error
    }

    if (untitledWebPlaylist != null) return untitledWebPlaylist;
    throw Exception(
      'Failed to fetch tracks for YouTube playlist ID: $playlistId',
    );
  }

  Future<YouTubePlaylistResponse?> _fetchAndParseWebPlaylist(
    String html,
    String playlistId,
  ) async {
    final regex = RegExp(
      r'var ytInitialData\s*=\s*({.*?});</script>|ytInitialData\s*=\s*({.*?});',
      dotAll: true,
    );
    final match = regex.firstMatch(html);
    if (match == null) return null;

    final jsonStr = match.group(1) ?? match.group(2);
    if (jsonStr == null) return null;

    try {
      final data = jsonDecode(jsonStr) as Map<String, dynamic>;

      final title = _playlistTitle(data, html);
      String? author;

      final header = data['header'] as Map<String, dynamic>?;
      if (header != null) {
        final playlistHeader =
            header['playlistHeaderRenderer'] as Map<String, dynamic>?;
        if (playlistHeader != null) {
          final ownerObj = playlistHeader['ownerText'];
          if (ownerObj is Map<String, dynamic>) {
            author = (ownerObj['runs'] as List?)?.firstOrNull?['text'] as String?;
          }
        }
      }

      final tracks = <YouTubePlaylistTrackItem>[];
      _collectPlaylistVideoRenderers(data, tracks);

      // Extract Innertube API Key from HTML if present
      final keyRegex = RegExp(
        r'"INNERTUBE_API_KEY":\s*"([^"]+)"|"innertubeApiKey":\s*"([^"]+)"',
      );
      final keyMatch = keyRegex.firstMatch(html);
      final apiKey = keyMatch?.group(1) ?? keyMatch?.group(2);

      // Follow pagination / continuation tokens to avoid silent truncation of long playlists
      var continuationToken = _extractContinuationToken(data);
      final seenTokens = <String>{};
      int pageCount = 0;
      const maxPages = 25; // Safely supports up to ~2,500 tracks
      bool isComplete = true;

      while (continuationToken != null &&
          continuationToken.isNotEmpty &&
          !seenTokens.contains(continuationToken) &&
          pageCount < maxPages) {
        seenTokens.add(continuationToken);
        pageCount++;

        try {
          final nextToken = await _fetchContinuationPage(
            continuationToken: continuationToken,
            apiKey: apiKey,
            tracks: tracks,
          );
          continuationToken = nextToken;
        } catch (_) {
          isComplete = false;
          break;
        }
      }

      if (continuationToken != null && continuationToken.isNotEmpty) {
        isComplete = false;
      }

      return YouTubePlaylistResponse(
        playlistId: playlistId,
        title: title,
        author: author,
        tracks: tracks,
        isComplete: isComplete,
      );
    } catch (_) {
      return null;
    }
  }

  String _playlistTitle(Map<String, dynamic> data, String html) {
    final header = data['header'];
    final legacyTitle = header?['playlistHeaderRenderer']?['title'];
    final runs = legacyTitle?['runs'] as List?;
    final documentTitle = RegExp(r'<title>([^<]*)</title>', caseSensitive: false)
        .firstMatch(html)?.group(1)?.replaceFirst(RegExp(r'\s+- YouTube\s*$'), '');
    final candidates = [
      data['metadata']?['playlistMetadataRenderer']?['title'],
      header?['pageHeaderRenderer']?['pageTitle'],
      legacyTitle?['simpleText'],
      runs?.map((run) => run['text'] ?? '').join(),
      data['microformat']?['microformatDataRenderer']?['title'],
      documentTitle == 'YouTube' ? null : documentTitle,
    ];
    for (final value in candidates.whereType<String>()) {
      if (value.trim().isNotEmpty) return _unescapeHtml(value.trim());
    }
    return '';
  }

  Future<String?> _fetchContinuationPage({
    required String continuationToken,
    required String? apiKey,
    required List<YouTubePlaylistTrackItem> tracks,
  }) async {
    final browseUri = Uri.parse(ApiConfig.youtubeiBrowseUrl).replace(
      queryParameters: (apiKey != null && apiKey.isNotEmpty)
          ? {'key': apiKey}
          : null,
    );

    final headers = <String, String>{
      'Content-Type': 'application/json',
      'Accept-Language': 'en-US,en;q=0.9',
      'User-Agent':
          'Mozilla/5.0 (Windows NT 10.0; Win64; x64) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/120.0.0.0 Safari/537.36',
    };

    final response = await _client.post(
      browseUri,
      headers: headers,
      body: jsonEncode({
        'context': {
          'client': {
            'clientName': 'WEB',
            'clientVersion': '2.20240101.00.00',
          },
        },
        'continuation': continuationToken,
      }),
    );

    if (response.statusCode != 200) {
      throw Exception(
        'Failed to fetch continuation page: HTTP ${response.statusCode}',
      );
    }

    final pageData = jsonDecode(response.body);
    _collectPlaylistVideoRenderers(pageData, tracks);
    return _extractContinuationToken(pageData);
  }

  String? _extractContinuationToken(dynamic node) {
    if (node is Map<String, dynamic>) {
      if (node.containsKey('continuationItemRenderer')) {
        final cir = node['continuationItemRenderer'];
        if (cir is Map<String, dynamic>) {
          final endpoint = cir['continuationEndpoint'];
          if (endpoint is Map<String, dynamic>) {
            final cmd = endpoint['continuationCommand'];
            if (cmd is Map<String, dynamic> && cmd['token'] is String) {
              return cmd['token'] as String;
            }
          }
        }
      }
      if (node.containsKey('continuationCommand')) {
        final cmd = node['continuationCommand'];
        if (cmd is Map<String, dynamic> && cmd['token'] is String) {
          return cmd['token'] as String;
        }
      }
      for (final val in node.values) {
        final token = _extractContinuationToken(val);
        if (token != null && token.isNotEmpty) {
          return token;
        }
      }
    } else if (node is List) {
      for (final item in node) {
        final token = _extractContinuationToken(item);
        if (token != null && token.isNotEmpty) {
          return token;
        }
      }
    }
    return null;
  }

  void _collectPlaylistVideoRenderers(
    dynamic node,
    List<YouTubePlaylistTrackItem> tracks,
  ) {
    if (node is Map<String, dynamic>) {
      if (node.containsKey('playlistVideoRenderer')) {
        final pvr = node['playlistVideoRenderer'] as Map<String, dynamic>;
        final videoId = pvr['videoId'] as String?;
        if (videoId != null && videoId.isNotEmpty) {
          String videoTitle = 'Unknown Title';
          final titleObj = pvr['title'];
          if (titleObj is Map<String, dynamic>) {
            videoTitle = (titleObj['runs'] as List?)?.firstOrNull?['text']
                    as String? ??
                titleObj['simpleText'] as String? ??
                videoTitle;
          }

          String videoAuthor = 'Unknown Artist';
          final bylineObj = pvr['shortBylineText'];
          if (bylineObj is Map<String, dynamic>) {
            videoAuthor = (bylineObj['runs'] as List?)?.firstOrNull?['text']
                    as String? ??
                videoAuthor;
          }

          String? thumbnail;
          final thumbObj = pvr['thumbnail'];
          if (thumbObj is Map<String, dynamic>) {
            final thumbs = thumbObj['thumbnails'] as List?;
            if (thumbs != null && thumbs.isNotEmpty) {
              thumbnail = (thumbs.last as Map<String, dynamic>?)?['url'] as String?;
            }
          }

          tracks.add(
            YouTubePlaylistTrackItem(
              videoId: videoId,
              title: _unescapeHtml(videoTitle),
              author: _unescapeHtml(videoAuthor),
              thumbnailUrl: thumbnail,
              videoUrl: '${ApiConfig.youtubeWatchBaseUrl}?v=$videoId',
            ),
          );
        }
      }
      for (final val in node.values) {
        _collectPlaylistVideoRenderers(val, tracks);
      }
    } else if (node is List) {
      for (final item in node) {
        _collectPlaylistVideoRenderers(item, tracks);
      }
    }
  }

  YouTubePlaylistResponse _parseAtomFeed(String xml, String playlistId) {
    final firstEntry = xml.indexOf('<entry>');
    final header = firstEntry == -1 ? xml : xml.substring(0, firstEntry);
    final titleMatch = RegExp(r'<title>(.*?)</title>', dotAll: true).firstMatch(header);
    final playlistTitle = _unescapeHtml(titleMatch?.group(1)?.trim() ?? '');

    final authorMatch =
        RegExp(r'<author>\s*<name>(.*?)</name>', dotAll: true).firstMatch(xml);
    final playlistAuthor =
        authorMatch != null ? _unescapeHtml(authorMatch.group(1)!) : null;

    final entryRegex = RegExp(r'<entry>(.*?)</entry>', dotAll: true);
    final entries = entryRegex.allMatches(xml);

    final tracks = <YouTubePlaylistTrackItem>[];

    for (final entry in entries) {
      final entryContent = entry.group(1) ?? '';
      final videoIdMatch =
          RegExp(r'<yt:videoId>(.*?)</yt:videoId>').firstMatch(entryContent);
      final videoId = videoIdMatch?.group(1)?.trim();
      if (videoId == null || videoId.isEmpty) continue;

      final titleMatch =
          RegExp(r'<media:title>(.*?)</media:title>').firstMatch(entryContent) ??
              RegExp(r'<title>(.*?)</title>').firstMatch(entryContent);
      final title = _unescapeHtml(titleMatch?.group(1)?.trim() ?? 'Unknown Title');

      final artistMatch = RegExp(r'<author>\s*<name>(.*?)</name>', dotAll: true)
          .firstMatch(entryContent);
      final artist = _unescapeHtml(artistMatch?.group(1)?.trim() ?? 'Unknown Artist');

      final thumbMatch =
          RegExp(r'<media:thumbnail[^>]+url="([^"]+)"').firstMatch(entryContent);
      final thumb = thumbMatch?.group(1);

      tracks.add(
        YouTubePlaylistTrackItem(
          videoId: videoId,
          title: title,
          author: artist,
          thumbnailUrl: thumb,
          videoUrl: '${ApiConfig.youtubeWatchBaseUrl}?v=$videoId',
        ),
      );
    }

    return YouTubePlaylistResponse(
      playlistId: playlistId,
      title: playlistTitle,
      author: playlistAuthor,
      tracks: tracks,
      isComplete: entries.length < 15,
    );
  }

  static String _unescapeHtml(String text) {
    return text
        .replaceAll('&quot;', '"')
        .replaceAll('&apos;', "'")
        .replaceAll('&#39;', "'")
        .replaceAll('&amp;', '&')
        .replaceAll('&lt;', '<')
        .replaceAll('&gt;', '>');
  }
}
