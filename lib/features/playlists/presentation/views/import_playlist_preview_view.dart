import 'package:flutter/material.dart';
import '../../../../core/theme/app_theme.dart';
import '../../../../core/services/models/youtube_playlist_metadata.dart';
import '../widgets/import_playlist_track_tile.dart';
import '../widgets/playlist_cover_painter.dart';
import '../widgets/playlist_heading.dart';

class ImportPlaylistPreviewView extends StatelessWidget {
  const ImportPlaylistPreviewView({
    super.key,
    required this.metadata,
    required this.selectedIndices,
    required this.playlistNameController,
    required this.createPlaylist,
    required this.onCreatePlaylistChanged,
    required this.onToggleSelectAll,
    required this.onToggleItem,
    required this.errorMessage,
    required this.onCancel,
    required this.onImport,
    this.onBack,
  });

  final YouTubePlaylistMetadata metadata;
  final Set<int> selectedIndices;
  final TextEditingController playlistNameController;
  final bool createPlaylist;
  final ValueChanged<bool?> onCreatePlaylistChanged;
  final VoidCallback onToggleSelectAll;
  final ValueChanged<int> onToggleItem;
  final String? errorMessage;
  final VoidCallback onCancel;
  final VoidCallback onImport;
  final VoidCallback? onBack;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final allSelected = selectedIndices.length == metadata.items.length;
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Flexible(
          child: CustomScrollView(
            shrinkWrap: true,
            slivers: [
              SliverToBoxAdapter(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    PlaylistHeading(title: l10n.playlistPreviewTitle),
                    const SizedBox(height: 18),
                    Row(
                      children: [
                        ClipRRect(
                          borderRadius: BorderRadius.circular(8),
                          child: CustomPaint(
                            size: const Size(54, 54),
                            painter: PlaylistCoverPainter(metadata.title),
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                metadata.title.isEmpty
                                    ? l10n.importFromYoutubePlaylist
                                    : metadata.title,
                                style: const TextStyle(
                                  fontSize: 17,
                                  height: 1.15,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                              Text(
                                metadata.author ?? 'YouTube',
                                style: TextStyle(
                                  color: context.colorScheme.onSurfaceVariant,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                    if (onBack == null)
                      CheckboxListTile(
                        contentPadding: EdgeInsets.zero,
                        dense: true,
                        value: createPlaylist,
                        onChanged: onCreatePlaylistChanged,
                        title: Text(l10n.createPlaylistWithSongs),
                        controlAffinity: ListTileControlAffinity.leading,
                      ),
                    if (createPlaylist)
                      Padding(
                        padding: const EdgeInsets.only(top: 20, bottom: 12),
                        child: TextField(
                          controller: playlistNameController,
                          decoration: InputDecoration(
                            labelText: l10n.playlistName,
                          ),
                        ),
                      ),
                    Wrap(
                      alignment: WrapAlignment.spaceBetween,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      children: [
                        Text(
                          l10n.songsCount(selectedIndices.length),
                          style: const TextStyle(fontWeight: FontWeight.w700),
                        ),
                        TextButton(
                          onPressed: onToggleSelectAll,
                          child: Text(
                            allSelected ? l10n.deselectAll : l10n.selectAll,
                          ),
                        ),
                      ],
                    ),
                    const Divider(height: 1),
                  ],
                ),
              ),
              SliverList.separated(
                itemCount: metadata.items.length,
                separatorBuilder: (_, _) => const Divider(height: 1),
                itemBuilder: (context, index) => ImportPlaylistTrackTile(
                  item: metadata.items[index],
                  index: index,
                  isSelected: selectedIndices.contains(index),
                  onChanged: (_) => onToggleItem(index),
                ),
              ),
              if (errorMessage != null)
                SliverToBoxAdapter(
                  child: Semantics(
                    liveRegion: true,
                    child: Text(
                      errorMessage!,
                      style: TextStyle(color: context.colorScheme.error),
                    ),
                  ),
                ),
            ],
          ),
        ),
        const Divider(height: 1),
        const SizedBox(height: 8),
        SizedBox(
          width: double.infinity,
          child: OverflowBar(
            alignment: MainAxisAlignment.spaceBetween,
            children: [
              TextButton(
                onPressed: onBack ?? onCancel,
                child: Text(
                  onBack == null
                      ? l10n.cancel
                      : MaterialLocalizations.of(context).backButtonTooltip,
                ),
              ),
              FilledButton(
                onPressed: selectedIndices.isEmpty ? null : onImport,
                child: Text(l10n.importSelectedSongs(selectedIndices.length)),
              ),
            ],
          ),
        ),
      ],
    );
  }
}
