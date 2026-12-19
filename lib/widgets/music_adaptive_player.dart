import 'package:audio_service/audio_service.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:mornye/controllers/player_metadata_controller.dart';
import 'package:mornye/l10n/l10n.dart';
import 'package:mornye/providers/music_player_provider.dart';
import 'package:mornye/providers/settings_provider.dart';
import 'package:mornye/theme/cover_palette.dart';
import 'package:mornye/theme/music_theme.dart';
import 'package:mornye/utils/playback_seek_preview.dart';
import 'package:mornye/widgets/audio_output_button.dart';
import 'package:mornye/widgets/deezer_player.dart' show deezerColors;
import 'package:mornye/widgets/link/link_devices_sheet.dart';
import 'package:mornye/widgets/mornye_player_favorite_button.dart';
import 'package:mornye/widgets/music_source_header.dart';
import 'package:mornye/widgets/player_artwork.dart';
import 'package:mornye/widgets/player_gesture_regions.dart';
import 'package:mornye/widgets/player_kinds/player_kind_actions.dart';
import 'package:mornye/widgets/player_kinds/player_kind_state.dart';
import 'package:mornye/widgets/player_kinds/player_kind_widgets.dart';
import 'package:mornye/widgets/player_playback_controls.dart';
import 'package:mornye/widgets/player_track_swipe.dart';
import 'package:mornye/widgets/player_volume_control.dart';
import 'package:mornye/widgets/spotify_player.dart' show spotifyCoverTint;

/// The route owns page selection, playback and seek preview across rotation.
class MusicAdaptivePlayer extends ConsumerWidget {
  const MusicAdaptivePlayer({
    super.key,
    required this.music,
    required this.item,
    required this.wide,
    required this.metadata,
    required this.preview,
    required this.reader,
    required this.onClose,
    required this.onMore,
    required this.onQueue,
    required this.onText,
    required this.onAlbum,
    required this.onArtist,
    required this.onPlaylist,
    required this.onAudioInfo,
  });

  final MusicTheme music;
  final MediaItem item;
  final bool wide;
  final PlayerMetadataController metadata;
  final PlaybackSeekPreview preview;
  final Widget Function(ColorScheme)? reader;
  final VoidCallback onClose,
      onMore,
      onQueue,
      onText,
      onAlbum,
      onArtist,
      onPlaylist,
      onAudioInfo;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final kind = mediaKindOf(item);
    final l = context.l10n;
    final queue = ref.watch(playQueueProvider).value ?? const <MediaItem>[];
    final index = ref.watch(currentQueueIndexProvider);
    final volume = ref.watch(
      settingsProvider.select((s) => s.playerShowVolume),
    );
    return CoverSourceColorBuilder(
      imageSource: item.artUri?.toString(),
      builder: (context, source) {
        final deezer = deezerColors(source);
        final ink = music.deezer ? deezer.ink : Colors.white;
        final fill = music.deezer ? deezer.fill : music.surface;
        final muted = ink.withValues(alpha: .76);
        final tint = music.tidal && source == null
            ? const Color(0xff181818)
            : spotifyCoverTint(source);
        final scheme = Theme.of(context).colorScheme.copyWith(
          brightness: ink == Colors.black ? Brightness.light : Brightness.dark,
          onSurface: ink,
          onSurfaceVariant: muted,
          surface: fill,
          primary: music.spotify ? music.accent : ink,
          onPrimary: ink == Colors.black ? Colors.white : Colors.black,
          secondaryContainer: ink.withValues(alpha: .24),
          surfaceContainerHigh: Color.alphaBlend(
            ink.withValues(alpha: .11),
            fill,
          ),
        );
        final header = Row(
          children: [
            IconButton(
              tooltip: l.nowPlayingMinimize,
              onPressed: onClose,
              icon: Icon(Icons.keyboard_arrow_down, color: ink, size: 30),
            ),
            Expanded(
              child: kind.isSong
                  ? Center(
                      child: MusicSourceHeader(
                        item: item,
                        ink: ink,
                        openAlbum: onAlbum,
                      ),
                    )
                  : _SpokenHeading(kind: kind, music: music, ink: ink),
            ),
            LinkDevicesButton(color: ink),
            IconButton(
              tooltip: MaterialLocalizations.of(context).moreButtonTooltip,
              onPressed: onMore,
              icon: Icon(
                music.tidal ? Icons.more_horiz : Icons.more_vert,
                color: ink,
              ),
            ),
          ],
        );
        final visual =
            reader?.call(scheme) ??
            _Artwork(item: item, music: music, scheme: scheme, wide: wide);
        final body = LayoutBuilder(
          builder: (context, box) {
            final compact = wide && box.maxHeight < 385;
            final controls = Padding(
              padding: EdgeInsets.symmetric(horizontal: compact ? 12 : 20),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  if (music.deezer && !compact) const SizedBox(height: 12),
                  _Details(
                    item: item,
                    music: music,
                    scheme: scheme,
                    compact: compact,
                    onArtist: onArtist,
                  ),
                  PlayerPlaybackControls(
                    mediaId: item.id,
                    duration: item.duration ?? Duration.zero,
                    seekPreview: preview,
                    colorScheme: scheme,
                    metadata: metadata,
                    kind: kind,
                    edgeAligned: true,
                    compact: compact,
                    transportTopPadding: compact ? 0 : 6,
                  ),
                  SizedBox(height: compact ? 2 : 12),
                  PlayerQueueSwipeRegion(
                    onOpenQueue: onQueue,
                    child: _Tools(
                      item: item,
                      scheme: scheme,
                      music: music,
                      reading: reader != null,
                      onQueue: onQueue,
                      onText: onText,
                      onPlaylist: onPlaylist,
                      onAudioInfo: onAudioInfo,
                    ),
                  ),
                  if (volume)
                    Theme(
                      data: Theme.of(context).copyWith(colorScheme: scheme),
                      child: PlayerVolumeControl(
                        foreground: ink,
                        compact: compact,
                      ),
                    ),
                  const SizedBox(height: 6),
                ],
              ),
            );
            // Only the controls scroll on a short window or with large fonts.
            // The artwork and the text reader keep their own gestures.
            if (wide) {
              return Row(
                key: ValueKey('music-wide-${music.style.name}'),
                children: [
                  Expanded(flex: reader == null ? 42 : 48, child: visual),
                  Expanded(
                    flex: reader == null ? 58 : 52,
                    child: Center(
                      child: SingleChildScrollView(
                        child: ConstrainedBox(
                          constraints: const BoxConstraints(maxWidth: 570),
                          child: controls,
                        ),
                      ),
                    ),
                  ),
                ],
              );
            }
            return Column(
              key: ValueKey('music-portrait-${music.style.name}'),
              children: [
                Expanded(child: visual),
                ConstrainedBox(
                  constraints: BoxConstraints(
                    maxHeight: box.maxHeight * (reader == null ? .64 : .48),
                  ),
                  child: SingleChildScrollView(child: controls),
                ),
              ],
            );
          },
        );
        return AnnotatedRegion<SystemUiOverlayStyle>(
          value: ink == Colors.black
              ? SystemUiOverlayStyle.dark
              : SystemUiOverlayStyle.light,
          child: Scaffold(
            key: const ValueKey('music-player-backdrop'),
            backgroundColor: fill,
            body: DecoratedBox(
              decoration: BoxDecoration(
                gradient: music.deezer
                    ? null
                    : LinearGradient(
                        begin: wide ? Alignment.topLeft : Alignment.topCenter,
                        end: wide
                            ? Alignment.bottomRight
                            : Alignment.bottomCenter,
                        colors: music.spotify
                            ? [
                                tint,
                                Color.alphaBlend(
                                  tint.withValues(alpha: .42),
                                  fill,
                                ),
                                fill,
                              ]
                            : [
                                Color.alphaBlend(
                                  tint.withValues(alpha: .72),
                                  fill,
                                ),
                                fill,
                              ],
                      ),
              ),
              child: SafeArea(
                child: PlayerTrackSwipe(
                  queue: queue,
                  currentIndex: index,
                  onSelected: (target) async {
                    final current = ref.read(playQueueProvider).value;
                    final i =
                        current?.indexWhere((e) => identical(e, target)) ?? -1;
                    if (i >= 0) {
                      await ref.read(musicPlayerControllerProvider).jumpTo(i);
                    }
                  },
                  child: Column(
                    children: [
                      header,
                      Expanded(child: body),
                    ],
                  ),
                ),
              ),
            ),
          ),
        );
      },
    );
  }
}

class _SpokenHeading extends StatelessWidget {
  const _SpokenHeading({
    required this.kind,
    required this.music,
    required this.ink,
  });
  final MediaKind kind;
  final MusicTheme music;
  final Color ink;

  @override
  Widget build(BuildContext context) {
    final book = kind == MediaKind.book;
    final label = book
        ? context.l10n.libraryAudiobooks
        : context.l10n.libraryPodcasts;
    return Row(
      mainAxisAlignment: music.spotify
          ? MainAxisAlignment.start
          : MainAxisAlignment.center,
      children: [
        if (!music.tidal) ...[
          Icon(
            book ? Icons.menu_book_rounded : Icons.podcasts,
            color: music.spotify ? music.accent : ink,
            size: 19,
          ),
          const SizedBox(width: 8),
        ],
        Flexible(
          child: Text(
            music.tidal ? label.toUpperCase() : label,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              color: ink,
              fontSize: music.tidal ? 12 : 15,
              letterSpacing: music.tidal ? 1.8 : 0,
              fontWeight: FontWeight.bold,
            ),
          ),
        ),
      ],
    );
  }
}

class _Artwork extends StatelessWidget {
  const _Artwork({
    required this.item,
    required this.music,
    required this.scheme,
    required this.wide,
  });
  final MediaItem item;
  final MusicTheme music;
  final ColorScheme scheme;
  final bool wide;
  @override
  Widget build(BuildContext context) {
    final kind = mediaKindOf(item);
    return PlayerArtworkDragRegion(
      child: Padding(
        padding: EdgeInsets.all(
          wide
              ? 12
              : music.tidal
              ? 22
              : 26,
        ),
        child: Center(
          child: AspectRatio(
            aspectRatio: 1,
            child: LayoutBuilder(
              builder: (context, box) {
                final radius = music.tidal
                    ? 2.0
                    : music.deezer
                    ? 18.0
                    : kind == MediaKind.book
                    ? 6.0
                    : 12.0;
                return DecoratedBox(
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(radius),
                    boxShadow: [
                      BoxShadow(
                        color: Colors.black.withValues(
                          alpha: music.deezer ? .20 : .38,
                        ),
                        blurRadius: 19,
                        offset: const Offset(0, 6),
                      ),
                    ],
                  ),
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(radius),
                    child: item.artUri == null && kind.isSpoken
                        ? ColoredBox(
                            color: scheme.surfaceContainerHigh,
                            child: Center(
                              child: Icon(
                                kind == MediaKind.book
                                    ? Icons.menu_book_rounded
                                    : Icons.podcasts_rounded,
                                color: scheme.primary,
                                size: box.maxWidth * .36,
                              ),
                            ),
                          )
                        : PlayerArtwork(
                            artUri: item.artUri?.toString(),
                            colorScheme: scheme,
                            cacheWidth:
                                (box.maxWidth *
                                        MediaQuery.devicePixelRatioOf(context))
                                    .round()
                                    .clamp(1, 2048),
                          ),
                  ),
                );
              },
            ),
          ),
        ),
      ),
    );
  }
}

class _Details extends ConsumerWidget {
  const _Details({
    required this.item,
    required this.scheme,
    required this.music,
    required this.compact,
    required this.onArtist,
  });
  final MediaItem item;
  final ColorScheme scheme;
  final MusicTheme music;
  final bool compact;
  final VoidCallback onArtist;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final kind = mediaKindOf(item);
    final loved = kind.isSong && watchPlayerItemLoved(ref, item);
    final ink = scheme.onSurface;
    final align = music.deezer ? TextAlign.center : TextAlign.start;
    final title = PlayerTrackSwipeTitles(
      current: item,
      builder: (current) {
        final subtitle = PlayerKindSubtitle(
          item: current,
          textAlign: align,
          style: TextStyle(
            color: scheme.onSurfaceVariant,
            fontSize: compact ? 14 : 16,
          ),
        );
        return SizedBox(
          width: double.infinity,
          child: Column(
            crossAxisAlignment: music.deezer
                ? CrossAxisAlignment.center
                : CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                current.title,
                textAlign: align,
                maxLines: compact ? 1 : 2,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontSize: compact ? 19 : 23,
                  fontWeight: music.spotify
                      ? FontWeight.w800
                      : music.tidal
                      ? FontWeight.w600
                      : FontWeight.w500,
                  color: ink,
                ),
              ),
              if ((current.artist ?? '').isNotEmpty)
                current == item && kind.isSong
                    ? InkWell(onTap: onArtist, child: subtitle)
                    : subtitle,
            ],
          ),
        );
      },
    );
    final hasBookmark =
        kind == MediaKind.book && mediaCollectionOf(item) != null;
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Row(
          children: [
            if (music.deezer && (kind.isSong || hasBookmark))
              const SizedBox(width: 48),
            Expanded(child: title),
            if (kind.isSong)
              IconButton(
                tooltip: loved
                    ? context.l10n.trackOptionRemoveFromLoved
                    : context.l10n.trackOptionAddToLoved,
                onPressed: () => togglePlayerItemLoved(context, ref, item),
                icon: Icon(
                  music.deezer
                      ? (loved ? Icons.favorite : Icons.favorite_border)
                      : (loved ? Icons.check_circle : Icons.add_circle_outline),
                  color: loved && music.spotify ? music.accent : ink,
                  size: 28,
                ),
              ),
            if (hasBookmark)
              IconButton(
                tooltip: context.l10n.playerAddBookmark,
                onPressed: () => addPlayerBookmark(context, ref, item),
                icon: Icon(Icons.bookmark_add_outlined, color: ink),
              ),
          ],
        ),
        if (kind.isSpoken)
          Align(
            alignment: music.deezer
                ? Alignment.center
                : AlignmentDirectional.centerStart,
            child: PlayerSpokenDetails(
              kind: kind,
              color: scheme.onSurfaceVariant,
            ),
          ),
      ],
    );
  }
}

class _Tools extends StatelessWidget {
  const _Tools({
    required this.item,
    required this.scheme,
    required this.music,
    required this.reading,
    required this.onQueue,
    required this.onText,
    required this.onPlaylist,
    required this.onAudioInfo,
  });
  final MediaItem item;
  final ColorScheme scheme;
  final MusicTheme music;
  final bool reading;
  final VoidCallback onQueue, onText, onPlaylist, onAudioInfo;

  @override
  Widget build(BuildContext context) {
    final kind = mediaKindOf(item);
    final l = context.l10n;
    final ink = scheme.onSurface;
    final textLabel = reading
        ? l.nowPlayingTabPlayer
        : kind.isSpoken
        ? l.nowPlayingTranscript
        : l.nowPlayingTabLyrics;
    final glyph = reading
        ? Icons.album_outlined
        : kind.isSpoken
        ? Icons.subtitles_outlined
        : Icons.lyrics_outlined;
    return LayoutBuilder(
      builder: (context, box) {
        final full = box.maxWidth >= (kind.isSpoken ? 328 : 390);
        return SizedBox(
          width: box.maxWidth,
          child: Wrap(
            alignment: WrapAlignment.spaceBetween,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              AudioOutputButton(
                color: ink,
                backgroundColor: Colors.transparent,
                width: 48,
              ),
              if (kind.isSong)
                IconButton(
                  tooltip: l.audioInfoTitle,
                  onPressed: onAudioInfo,
                  icon: Icon(Icons.graphic_eq, color: ink),
                ),
              if (music.deezer && full)
                SizedBox(
                  width: box.maxWidth - (kind.isSpoken ? 152 : 200),
                  child: TextButton.icon(
                    key: const ValueKey('music-lyrics-toggle'),
                    onPressed: onText,
                    style: TextButton.styleFrom(
                      backgroundColor: ink.withValues(alpha: .09),
                      foregroundColor: ink,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(10),
                      ),
                    ),
                    icon: Icon(glyph, size: 18),
                    label: Text(
                      textLabel,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                )
              else
                IconButton(
                  key: const ValueKey('music-lyrics-toggle'),
                  tooltip: textLabel,
                  onPressed: onText,
                  style: IconButton.styleFrom(
                    backgroundColor: music.tidal ? Colors.white12 : null,
                  ),
                  icon: Icon(
                    glyph,
                    color: reading && music.spotify ? music.accent : ink,
                  ),
                ),
              if (kind.isSong)
                IconButton(
                  tooltip: l.tooltipAddToPlaylist,
                  onPressed: onPlaylist,
                  icon: Icon(Icons.playlist_add, color: ink),
                )
              else
                PlayerSleepButton(colorScheme: scheme, width: 48),
              IconButton(
                tooltip: l.nowPlayingUpNext,
                onPressed: onQueue,
                icon: Icon(
                  music.deezer
                      ? Icons.queue_music
                      : Icons.format_list_bulleted_rounded,
                  color: ink,
                ),
              ),
            ],
          ),
        );
      },
    );
  }
}
