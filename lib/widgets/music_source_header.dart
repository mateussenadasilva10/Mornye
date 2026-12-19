import 'package:audio_service/audio_service.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:mornye/controllers/player_metadata_controller.dart';
import 'package:mornye/l10n/l10n.dart';
import 'package:mornye/providers/library_collections_provider.dart';
import 'package:mornye/screens/library_tracks_folder_screen.dart';

/// The album tag is not evidence of the queue's origin.
class MusicSourceHeader extends ConsumerWidget {
  const MusicSourceHeader({
    super.key,
    required this.item,
    required this.ink,
    required this.openAlbum,
  });
  final MediaItem item;
  final Color ink;
  final VoidCallback openAlbum;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final raw = item.extras?['collectionOrigin'];
    final key = raw is String ? raw : '';
    final playlist = key.startsWith('playlist:') ? key.substring(9) : null;
    final l = context.l10n;
    final mode = switch (key) {
      'loved' => LibraryTracksFolderMode.loved,
      'wishlist' => LibraryTracksFolderMode.wishlist,
      _ => playlist == null ? null : LibraryTracksFolderMode.playlist,
    };
    final title = switch (mode) {
      LibraryTracksFolderMode.loved => l.collectionLoved,
      LibraryTracksFolderMode.wishlist => l.collectionWishlist,
      LibraryTracksFolderMode.playlist => ref.watch(
        libraryCollectionsProvider.select(
          (v) => v.playlistById(playlist!)?.name,
        ),
      ),
      null => item.album?.trim(),
    };
    final known = title != null && title.isNotEmpty;
    final label = !known || mode == null
        ? l.nowPlayingTitle
        : playlist == null
        ? l.queueFromLibrary
        : l.queueFromPlaylist;
    return InkWell(
      onTap: !known
          ? null
          : mode == null
          ? openAlbum
          : () => Navigator.of(context).push(
              MaterialPageRoute<void>(
                builder: (_) => LibraryTracksFolderScreen(
                  mode: mode,
                  playlistId: playlist,
                  focusTrackId: item.extras?['originTrackId'] is String
                      ? item.extras!['originTrackId'] as String
                      : null,
                ),
              ),
            ),
      child: ConstrainedBox(
        constraints: const BoxConstraints(minHeight: 48),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Text(
              label,
              style: TextStyle(color: ink, fontSize: 12),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
            if (known)
              Text(
                title,
                style: TextStyle(
                  color: ink,
                  fontSize: 13,
                  fontWeight: FontWeight.bold,
                ),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
          ],
        ),
      ),
    );
  }
}

class MusicQualityLine extends StatelessWidget {
  const MusicQualityLine({
    super.key,
    required this.metadata,
    required this.ink,
    required this.onTap,
  });
  final Color ink;
  final PlayerMetadataController metadata;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: metadata,
    builder: (context, _) {
      final label = metadata.qualityLabel;
      if (label == null || label.trim().isEmpty) return const SizedBox.shrink();
      return Semantics(
        button: true,
        label: context.l10n.audioInfoTitle,
        child: InkWell(
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 6),
            child: Text(
              label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              textAlign: TextAlign.center,
              style: TextStyle(
                color: ink,
                fontWeight: FontWeight.w600,
                fontSize: 12,
              ),
            ),
          ),
        ),
      );
    },
  );
}
