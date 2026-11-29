import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../../core/theme/app_theme.dart';
import '../../../../core/providers/providers.dart';
import '../../../../core/services/models/youtube_playlist_metadata.dart';
import '../../../songs/presentation/providers/songs_notifier.dart';
import '../providers/playlists_notifier.dart';
import '../utils/playlist_name_helper.dart';
import '../views/import_playlist_preview_view.dart';
import '../views/import_playlist_progress_view.dart';
import '../views/import_playlist_url_view.dart';
part 'import_playlist_dialog_state.dart';

/// Modal dialog coordinating the import of YouTube playlists into SetlistPad.
class ImportPlaylistDialog extends ConsumerStatefulWidget {
  final YouTubePlaylistMetadata? initialMetadata;
  final String? initialUrl;
  final bool fromNewPlaylist;

  const ImportPlaylistDialog({
    super.key,
    this.initialMetadata,
    this.initialUrl,
    this.fromNewPlaylist = false,
  });

  @override
  ConsumerState<ImportPlaylistDialog> createState() =>
      _ImportPlaylistDialogState();
}
