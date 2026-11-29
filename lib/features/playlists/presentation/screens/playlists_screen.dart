import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../../core/theme/app_theme.dart';
import '../../../../core/widgets/confirm_delete_dialog.dart';
import '../../domain/models/playlist_model.dart';
import '../providers/playlists_notifier.dart';
import '../widgets/import_playlist_dialog.dart';
import '../widgets/playlist_card.dart';
import '../widgets/playlist_heading.dart';
import 'playlist_detail_screen.dart';

class PlaylistsScreen extends ConsumerWidget {
  const PlaylistsScreen({super.key});

  Future<void> _confirmDeletePlaylist(
    BuildContext context,
    WidgetRef ref,
    Playlist playlist,
  ) async {
    final l10n = context.l10n;
    final messenger = ScaffoldMessenger.of(context);
    final notifier = ref.read(playlistsNotifierProvider.notifier);

    final confirmed = await ConfirmDeleteDialog.show(
      context: context,
      title: l10n.deletePlaylistTitle,
      message: l10n.deletePlaylistMessage(playlist.name),
      confirmLabel: l10n.delete,
    );

    if (!confirmed) return;

    await notifier.deletePlaylist(playlist.id);
    messenger
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(content: Text(l10n.playlistDeleted(playlist.name))),
      );
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final playlists = ref.watch(playlistsNotifierProvider);
    return Scaffold(
      body: SafeArea(
        bottom: false,
        child: Align(
          alignment: Alignment.topCenter,
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 560),
            child: CustomScrollView(
              slivers: [
                SliverPadding(
                  padding: const EdgeInsets.fromLTRB(20, 20, 20, 24),
                  sliver: SliverToBoxAdapter(
                    child: PlaylistHeading(
                      showBrand: true,
                      title: context.l10n.playlistsTitle,
                      action: FilledButton.icon(
                        onPressed: () => showDialog<Object?>(
                          context: context,
                          barrierDismissible: false,
                          builder: (_) =>
                              const ImportPlaylistDialog(fromNewPlaylist: true),
                        ),
                        style: FilledButton.styleFrom(
                          minimumSize: const Size(0, 34),
                          tapTargetSize: MaterialTapTargetSize.padded,
                          padding: const EdgeInsets.symmetric(horizontal: 12),
                          textStyle: context.theme.textTheme.labelLarge
                              ?.copyWith(
                                fontWeight: FontWeight.w700,
                                fontSize: 13,
                              ),
                        ),
                        icon: const Icon(Icons.add, size: 16),
                        label: Text(context.l10n.newPlaylist),
                      ),
                    ),
                  ),
                ),
                playlists.when(
                  loading: () => const SliverFillRemaining(
                    hasScrollBody: false,
                    child: Center(child: CircularProgressIndicator()),
                  ),
                  error: (error, _) => SliverToBoxAdapter(
                    child: Center(
                      child: Text(context.l10n.errorPrefix(error.toString())),
                    ),
                  ),
                  data: (items) {
                    if (items.isEmpty) {
                      return SliverFillRemaining(
                        hasScrollBody: false,
                        child: Column(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            Icon(
                              Icons.queue_music_rounded,
                              size: 48,
                              color: context.colorScheme.primary,
                            ),
                            const SizedBox(height: 12),
                            Text(
                              context.l10n.noPlaylistsYet,
                              style: context.theme.textTheme.titleMedium,
                            ),
                            Text(
                              context.l10n.tapToCreatePlaylist,
                              style: TextStyle(
                                color: context.colorScheme.onSurfaceVariant,
                              ),
                            ),
                          ],
                        ),
                      );
                    }
                    return SliverPadding(
                      padding: const EdgeInsets.fromLTRB(20, 0, 20, 20),
                      sliver: SliverList.separated(
                        itemCount: items.length,
                        separatorBuilder: (_, _) => const SizedBox(height: 14),
                        itemBuilder: (context, index) {
                          final playlist = items[index];
                          return PlaylistCard(
                            playlist: playlist,
                            onDelete: () =>
                                _confirmDeletePlaylist(context, ref, playlist),
                            onOpen: () => Navigator.of(context).push(
                              MaterialPageRoute<void>(
                                builder: (_) =>
                                    PlaylistDetailScreen(playlist: playlist),
                              ),
                            ),
                          );
                        },
                      ),
                    );
                  },
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
