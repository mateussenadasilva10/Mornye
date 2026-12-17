import 'package:audio_service/audio_service.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:mornye/controllers/player_metadata_controller.dart';
import 'package:mornye/l10n/l10n.dart';
import 'package:mornye/providers/music_player_provider.dart';
import 'package:mornye/providers/settings_provider.dart';
import 'package:mornye/theme/cover_palette.dart';
import 'package:mornye/utils/playback_seek_preview.dart';
import 'package:mornye/widgets/audio_output_button.dart';
import 'package:mornye/widgets/link/link_devices_sheet.dart';
import 'package:mornye/widgets/mornye_player_favorite_button.dart';
import 'package:mornye/widgets/playback_seek_slider.dart';
import 'package:mornye/widgets/player_artwork.dart';
import 'package:mornye/widgets/player_gesture_regions.dart';
import 'package:mornye/widgets/player_lyric_preview.dart';
import 'package:mornye/widgets/player_playback_controls.dart';
import 'package:mornye/widgets/player_track_swipe.dart';
import 'package:mornye/widgets/player_volume_control.dart';
import 'package:mornye/widgets/song_share_sheet.dart';

const _green = Color(0xff1ed760);

Color spotifyCoverTint(Color? source) {
  final color = HSLColor.fromColor(source ?? const Color(0xff235544));
  final tint = color.withLightness(color.lightness.clamp(.14, .30)).toColor();
  // Keep the artwork hue while leaving room for white subtitles.
  return tint.computeLuminance() <= .12
      ? tint
      : Color.alphaBlend(Colors.black38, tint);
}

class _Save extends ConsumerWidget {
  const _Save(this.item);
  final MediaItem item;
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final saved = watchPlayerItemLoved(ref, item);
    return Semantics(
      toggled: saved,
      child: IconButton(
        tooltip: saved ? 'Remover das músicas curtidas' : 'Curtir música',
        onPressed: () => togglePlayerItemLoved(context, ref, item),
        icon: Icon(
          saved ? Icons.check_circle : Icons.add_circle_outline,
          size: 31,
          color: saved ? _green : Colors.white,
        ),
      ),
    );
  }
}

class _Play extends ConsumerWidget {
  const _Play({this.mini = false});
  final bool mini;
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final playing = ref.watch(playbackPlayingProvider);
    final busy = ref.watch(playbackLoadingProvider);
    final color = mini ? Colors.white : Colors.black;
    return IconButton(
      key: ValueKey(mini ? 'music-mini-toggle' : 'music-play-pause'),
      tooltip: playing ? context.l10n.actionPause : context.l10n.tooltipPlay,
      style: IconButton.styleFrom(
        backgroundColor: mini ? Colors.transparent : Colors.white,
        disabledBackgroundColor: mini ? Colors.transparent : Colors.white,
        shape: const CircleBorder(),
        fixedSize: Size.square(mini ? 48 : 66),
        padding: EdgeInsets.zero,
      ),
      onPressed: busy
          ? null
          : () => ref
                .read(musicPlayerControllerProvider)
                .togglePlayPause(playing),
      icon: busy
          ? SizedBox.square(
              dimension: 20,
              child: CircularProgressIndicator(color: color),
            )
          : Icon(
              playing ? Icons.pause_rounded : Icons.play_arrow_rounded,
              size: mini ? 32 : 43,
              color: color,
            ),
    );
  }
}

Widget _thumbnail(BuildContext context, MediaItem item, double size) =>
    ClipRRect(
      borderRadius: BorderRadius.circular(4),
      child: SizedBox.square(
        dimension: size,
        child: PlayerArtwork(
          artUri: item.artUri?.toString(),
          colorScheme: Theme.of(context).colorScheme,
          cacheWidth: 160,
        ),
      ),
    );

class _Title extends StatelessWidget {
  const _Title(this.item, {this.mini = false, this.onArtist});
  final MediaItem item;
  final bool mini;
  final VoidCallback? onArtist;
  @override
  Widget build(BuildContext context) => PlayerTrackSwipeTitles(
    current: item,
    builder: (song) => Row(
      children: [
        _thumbnail(context, song, mini ? 41 : 50),
        SizedBox(width: mini ? 10 : 12),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                song.title,
                style: TextStyle(
                  fontSize: mini ? 14 : 19,
                  color: Colors.white,
                  fontWeight: FontWeight.w700,
                ),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
              if (song.artist?.isNotEmpty == true)
                InkWell(
                  onTap: onArtist,
                  child: Text(
                    song.artist!,
                    style: TextStyle(
                      fontSize: mini ? 12 : 15,
                      color: Colors.white.withValues(alpha: .82),
                    ),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
            ],
          ),
        ),
      ],
    ),
  );
}

class SpotifyMini extends StatelessWidget {
  const SpotifyMini({super.key, required this.item, required this.onOpen});
  final MediaItem item;
  final VoidCallback onOpen;
  @override
  Widget build(BuildContext context) => CoverSourceColorBuilder(
    imageSource: item.artUri?.toString(),
    builder: (context, source) => Material(
      key: const ValueKey('music-mini-surface'),
      color: spotifyCoverTint(source),
      borderRadius: BorderRadius.circular(8),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onOpen,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(8, 4, 4, 4),
          child: Row(
            children: [
              Expanded(child: _Title(item, mini: true)),
              const AudioOutputButton(
                color: Colors.white,
                backgroundColor: Colors.transparent,
                width: 48,
              ),
              const _Play(mini: true),
            ],
          ),
        ),
      ),
    ),
  );
}

class SpotifyPlayer extends ConsumerWidget {
  const SpotifyPlayer({
    super.key,
    required this.item,
    required this.metadata,
    required this.seekPreview,
    required this.onClose,
    required this.onArtist,
    required this.onMore,
    required this.onLyrics,
    required this.onTimer,
    required this.onQueue,
    required this.onPlaylist,
    required this.onAudioInfo,
  });
  final MediaItem item;
  final PlayerMetadataController metadata;
  final PlaybackSeekPreview seekPreview;
  final VoidCallback onClose,
      onArtist,
      onMore,
      onLyrics,
      onTimer,
      onQueue,
      onPlaylist,
      onAudioInfo;
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final player = ref.read(musicPlayerControllerProvider);
    final queue = ref.watch(playQueueProvider).value ?? const <MediaItem>[];
    final index = ref.watch(currentQueueIndexProvider);
    final volume = ref.watch(
      settingsProvider.select((s) => s.playerShowVolume),
    );
    final album = item.album?.trim() ?? '';
    final shuffle = watchPlaybackMode(context, ref, PlayerPlaybackMode.shuffle);
    final repeat = watchPlaybackMode(context, ref, PlayerPlaybackMode.repeat);
    Widget action(
      IconData icon,
      String title,
      VoidCallback tap, {
      double size = 25,
    }) => IconButton(
      tooltip: title,
      onPressed: tap,
      icon: Icon(icon, size: size, color: Colors.white),
    );
    Widget cover(Color tint, double top, double height, BoxConstraints box) =>
        PlayerArtworkDragRegion(
          child: SizedBox(
            height: height + top,
            width: double.infinity,
            child: Stack(
              fit: StackFit.expand,
              children: [
                ColoredBox(color: tint),
                if (item.artUri != null)
                  PlayerArtwork(
                    artUri: item.artUri.toString(),
                    colorScheme: Theme.of(context).colorScheme,
                    cacheWidth:
                        (box.maxWidth * MediaQuery.devicePixelRatioOf(context))
                            .round(),
                  ),
                DecoratedBox(
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      begin: Alignment.topCenter,
                      end: Alignment.bottomCenter,
                      colors: [
                        Colors.black.withValues(alpha: .75),
                        tint.withValues(alpha: .12),
                        tint.withValues(alpha: .55),
                        tint,
                      ],
                      stops: const [0, .35, .74, 1],
                    ),
                  ),
                ),
                Padding(
                  padding: EdgeInsets.fromLTRB(9, top + 7, 9, 0),
                  child: Column(
                    children: [
                      Row(
                        children: [
                          action(
                            Icons.keyboard_arrow_down,
                            context.l10n.nowPlayingMinimize,
                            onClose,
                            size: 34,
                          ),
                          Expanded(
                            child: Column(
                              children: [
                                Text(
                                  album.isEmpty
                                      ? context.l10n.nowPlayingTitle
                                      : 'Tocando do álbum',
                                  style: const TextStyle(
                                    color: Colors.white,
                                    fontSize: 12,
                                  ),
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                ),
                                if (album.isNotEmpty)
                                  Text(
                                    album,
                                    style: const TextStyle(
                                      color: Colors.white,
                                      fontSize: 13,
                                      fontWeight: FontWeight.bold,
                                    ),
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                  ),
                              ],
                            ),
                          ),
                          action(
                            Icons.more_vert,
                            MaterialLocalizations.of(context).moreButtonTooltip,
                            onMore,
                          ),
                        ],
                      ),
                      const Spacer(),
                      Padding(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 16,
                          vertical: 12,
                        ),
                        child: PlayerLyricPreview(
                          metadata: metadata,
                          seekPreview: seekPreview,
                          colorScheme: Theme.of(context).colorScheme.copyWith(
                            onSurface: Colors.white,
                            onSurfaceVariant: Colors.white,
                          ),
                          onTap: onLyrics,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        );
    Widget controls(Color tint) => Container(
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [tint, const Color(0xff121212)],
        ),
      ),
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 10),
      child: Column(
        children: [
          Padding(
            padding: const EdgeInsets.only(left: 8),
            child: Row(
              children: [
                Expanded(child: _Title(item, onArtist: onArtist)),
                action(Icons.playlist_add, 'Adicionar à playlist', onPlaylist),
                _Save(item),
              ],
            ),
          ),
          _Timeline(item, seekPreview),
          const SizedBox(height: 8),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Semantics(
                toggled: shuffle.selected,
                child: IconButton(
                  tooltip: shuffle.tooltip,
                  onPressed: shuffle.onPressed,
                  icon: Icon(
                    shuffle.icon,
                    color: shuffle.selected ? _green : Colors.white,
                  ),
                ),
              ),
              action(
                Icons.skip_previous_rounded,
                'Faixa anterior',
                player.previous,
                size: 38,
              ),
              const _Play(),
              action(
                Icons.skip_next_rounded,
                'Próxima faixa',
                player.next,
                size: 38,
              ),
              action(
                Icons.timer_outlined,
                context.l10n.nowPlayingSleepTimer,
                onTimer,
              ),
            ],
          ),
          const SizedBox(height: 14),
          PlayerQueueSwipeRegion(
            onOpenQueue: onQueue,
            child: Row(
              children: [
                const AudioOutputButton(
                  color: Colors.white,
                  backgroundColor: Colors.transparent,
                  width: 48,
                ),
                const LinkDevicesButton(color: Colors.white),
                const Spacer(),
                action(
                  Icons.share_outlined,
                  context.l10n.trackMetadataShare,
                  () => showSongShare(
                    context,
                    title: item.title,
                    artist: item.artist ?? '',
                  ),
                ),
                action(
                  Icons.queue_music,
                  context.l10n.nowPlayingUpNext,
                  onQueue,
                ),
              ],
            ),
          ),
        ],
      ),
    );
    Widget details(Color tint) => SafeArea(
      top: false,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 0, 16, 20),
        child: Column(
          children: [
            Material(
              color: tint,
              clipBehavior: Clip.antiAlias,
              borderRadius: BorderRadius.circular(12),
              child: InkWell(
                key: const ValueKey('music-lyrics-toggle'),
                onTap: onLyrics,
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Row(
                        children: [
                          Expanded(
                            child: Text(
                              'Prévia da letra',
                              style: TextStyle(
                                fontSize: 16,
                                color: Colors.white,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                          ),
                          Icon(
                            Icons.open_in_full,
                            size: 20,
                            color: Colors.white,
                          ),
                        ],
                      ),
                      const SizedBox(height: 14),
                      ListenableBuilder(
                        listenable: metadata,
                        builder: (_, _) {
                          final lyrics = metadata.lyrics;
                          final snippet = lyrics.lines.isNotEmpty
                              ? lyrics.lines
                                    .take(4)
                                    .map((l) => l.text)
                                    .join('\n')
                              : lyrics.plainText.trim();
                          return Text(
                            snippet.isEmpty ? 'Abrir letras' : snippet,
                            maxLines: 4,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              color: Colors.white,
                              fontSize: 18,
                              height: 1.45,
                              fontWeight: FontWeight.w600,
                            ),
                          );
                        },
                      ),
                    ],
                  ),
                ),
              ),
            ),
            Row(
              children: [
                IconButton(
                  tooltip: repeat.tooltip,
                  onPressed: repeat.onPressed,
                  icon: Icon(
                    repeat.icon,
                    color: repeat.selected ? _green : Colors.white,
                  ),
                ),
                action(
                  Icons.graphic_eq,
                  context.l10n.audioInfoTitle,
                  onAudioInfo,
                ),
                if (volume) const Expanded(child: PlayerVolumeControl()),
              ],
            ),
          ],
        ),
      ),
    );
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle.light,
      child: Scaffold(
        key: const ValueKey('music-player-backdrop'),
        backgroundColor: const Color(0xff121212),
        body: CoverSourceColorBuilder(
          imageSource: item.artUri?.toString(),
          builder: (context, source) {
            final tint = spotifyCoverTint(source);
            return PlayerTrackSwipe(
              queue: queue,
              currentIndex: index,
              onSelected: (target) async {
                final i =
                    ref
                        .read(playQueueProvider)
                        .value
                        ?.indexWhere((e) => identical(e, target)) ??
                    -1;
                if (i >= 0) await player.jumpTo(i);
              },
              child: LayoutBuilder(
                builder: (context, box) {
                  final top = MediaQuery.paddingOf(context).top;
                  final height = (box.maxHeight - top - 355).clamp(
                    195.0,
                    box.maxHeight < 195 ? 195.0 : box.maxHeight,
                  );
                  return SingleChildScrollView(
                    child: Column(
                      children: [
                        cover(tint, top, height, box),
                        controls(tint),
                        details(tint),
                      ],
                    ),
                  );
                },
              ),
            );
          },
        ),
      ),
    );
  }
}

class _Timeline extends ConsumerWidget {
  const _Timeline(this.item, this.preview);
  final MediaItem item;
  final PlaybackSeekPreview preview;
  String clock(Duration d) =>
      '${d.inMinutes}:${d.inSeconds.remainder(60).toString().padLeft(2, '0')}';
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final position = ref.watch(playbackPositionProvider);
    final duration = item.duration ?? Duration.zero;
    return Directionality(
      textDirection: TextDirection.ltr,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 9),
        child: Column(
          children: [
            SliderTheme(
              data: SliderTheme.of(context).copyWith(
                activeTrackColor: Colors.white,
                inactiveTrackColor: Colors.white30,
                thumbColor: Colors.white,
                thumbShape: const RoundSliderThumbShape(
                  enabledThumbRadius: 4.5,
                ),
                trackHeight: 3,
              ),
              child: PlaybackSeekSlider(
                key: ValueKey(item.id),
                position: position,
                duration: duration,
                onSeek: ref.read(musicPlayerControllerProvider).seek,
                preview: preview,
                playing:
                    ref.watch(playbackPlayingProvider) &&
                    !ref.watch(playbackLoadingProvider),
                edgeAligned: true,
              ),
            ),
            ValueListenableBuilder<Duration?>(
              valueListenable: preview,
              builder: (_, v, _) => DefaultTextStyle.merge(
                style: const TextStyle(fontSize: 12, color: Colors.white70),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [Text(clock(v ?? position)), Text(clock(duration))],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
