import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:setlist_pad/core/clients/clients.dart';
import 'package:setlist_pad/core/providers/providers.dart';
import 'package:setlist_pad/features/playlists/playlists.dart';
import 'package:setlist_pad/features/songs/songs.dart';
import 'package:setlist_pad/main.dart';
import '../../../fakes/fake_playlist_repository.dart';
import '../../../fakes/fake_song_repository.dart';

void main() {
  late FakePlaylistRepository playlists;
  late FakeSongRepository songs;
  late List<Uri> requests;

  setUp(() {
    playlists = FakePlaylistRepository();
    songs = FakeSongRepository();
    requests = [];
  });

  Future<void> openForm(WidgetTester tester) async {
    final httpClient = MockClient((request) async {
      requests.add(request.url);
      if (request.url.path != '/playlist') return http.Response('', 404);
      final data = {
        'metadata': {
          'playlistMetadataRenderer': {'title': 'Acoustic Live Concerts'},
        },
        'contents': [
          for (final title in ['Gravity', 'Slow Dancing in a Burning Room'])
            {
              'playlistVideoRenderer': {
                'videoId': title == 'Gravity' ? 'vidAtom001' : 'vidAtom002',
                'title': {'simpleText': title},
                'shortBylineText': {
                  'runs': [
                    {'text': 'John Mayer'},
                  ],
                },
              },
            },
        ],
      };
      return http.Response(
        '<script>var ytInitialData = ${jsonEncode(data)};</script>',
        200,
      );
    });
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          playlistRepositoryProvider.overrideWithValue(playlists),
          songRepositoryProvider.overrideWithValue(songs),
          youtubeClientProvider.overrideWithValue(
            YouTubeClient(client: httpClient),
          ),
          lrclibClientProvider.overrideWithValue(
            LrclibClient(client: httpClient),
          ),
          lyricsOvhClientProvider.overrideWithValue(
            LyricsOvhClient(client: httpClient),
          ),
        ],
        child: const SetlistPadApp(),
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('New Playlist'));
    await tester.pumpAndSettle();
  }

  testWidgets(
    'creates a named empty playlist offline after validating its name',
    (tester) async {
      await openForm(tester);
      expect(find.text('Description (optional)'), findsNothing);
      expect(find.text('Optional'), findsOneWidget);
      await tester.tap(find.text('Create'));
      await tester.pumpAndSettle();
      expect(find.text('Please enter a name'), findsOneWidget);
      await tester.enterText(
        find.byType(TextFormField).first,
        '  Saturday Gig Setlist  ',
      );
      await tester.tap(find.text('Create'));
      await tester.pumpAndSettle();
      final playlist = (await playlists.getAllPlaylists()).single;
      expect(playlist.name, 'Saturday Gig Setlist');
      expect(playlist.youtubePlaylistUrl, isNull);
      expect(playlist.songIds, isEmpty);
      expect(requests, isEmpty);
    },
  );

  testWidgets(
    'validates the link, inherits its title and saves only selected songs',
    (tester) async {
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = const Size(393, 780);
      addTearDown(tester.view.reset);
      await openForm(tester);
      final link = find.byType(TextFormField).last;
      await tester.enterText(link, 'https://example.com/?list=unrelated');
      await tester.pumpAndSettle();
      await tester.tap(find.text('Playlist Preview'));
      await tester.pumpAndSettle();
      expect(find.text('Invalid YouTube playlist URL.'), findsOneWidget);
      expect(requests, isEmpty);

      const url =
          'https://www.youtube.com/watch?v=abcdefghijk&list=PLFallback123';
      await tester.enterText(link, url);
      await tester.pumpAndSettle();
      await tester.tap(find.text('Playlist Preview'));
      await tester.pumpAndSettle();
      expect(find.text('Acoustic Live Concerts'), findsNWidgets(2));
      expect(await playlists.getAllPlaylists(), isEmpty);
      await tester.tap(find.text('Slow Dancing in a Burning Room'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Import 1 Song'));
      await tester.pumpAndSettle();
      final playlist = (await playlists.getAllPlaylists()).single;
      expect(playlist.name, 'Acoustic Live Concerts');
      expect(playlist.youtubePlaylistUrl, url);
      expect(playlist.description, isEmpty);
      final song = (await songs.getAllSongs()).single;
      expect(song.title, 'Gravity');
      expect(playlist.songIds, [song.id]);
    },
  );
}
