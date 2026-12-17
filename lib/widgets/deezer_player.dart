import 'package:audio_service/audio_service.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:mornye/l10n/l10n.dart';
import 'package:mornye/providers/music_player_provider.dart';
import 'package:mornye/providers/settings_provider.dart';
import 'package:mornye/services/link/features/link_phone_client.dart';
import 'package:mornye/theme/cover_palette.dart';
import 'package:mornye/widgets/link/link_devices_sheet.dart';
import 'package:mornye/widgets/player_volume_control.dart';
import 'package:mornye/utils/playback_seek_preview.dart';
import 'package:mornye/widgets/audio_output_button.dart';
import 'package:mornye/widgets/mornye_player_favorite_button.dart';
import 'package:mornye/widgets/playback_seek_slider.dart';
import 'package:mornye/widgets/player_artwork.dart';
import 'package:mornye/widgets/player_gesture_regions.dart';
import 'package:mornye/widgets/player_playback_controls.dart';
import 'package:mornye/widgets/player_track_swipe.dart';
import 'package:mornye/widgets/song_share_sheet.dart';

/// Keep neutral artwork neutral and deepen saturated covers for the controls.
({Color fill, Color ink}) deezerColors(Color? source) {
  var fill = const Color(0xff392050);
  if (source != null) {
    final hsl = HSLColor.fromColor(source);
    if (isNearGrayscaleCover(source)) {
      fill = hsl.lightness > .68 ? const Color(0xfff6f4f8) : source;
    } else {
      final pale = hsl.lightness > .82;
      fill = hsl
          .withSaturation((hsl.saturation * 1.18).clamp(0.0, 1.0))
          .withLightness(pale ? .91 : hsl.lightness.clamp(.22, .32))
          .toColor();
    }
  }
  // Black and white have equal WCAG contrast at relative luminance 0.179.
  return (
    fill: fill,
    ink: fill.computeLuminance() > .179 ? Colors.black : Colors.white,
  );
}

class _Heart extends ConsumerWidget {
  const _Heart(this.item, this.color);
  final MediaItem item;
  final Color color;
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final loved = watchPlayerItemLoved(ref, item);
    return Semantics(
      toggled: loved,
      child: IconButton(
        tooltip: loved
            ? 'Remover das mais queridas'
            : 'Adicionar às mais queridas',
        onPressed: () => togglePlayerItemLoved(context, ref, item),
        icon: Icon(
          loved ? Icons.favorite : Icons.favorite_border,
          color: color,
        ),
      ),
    );
  }
}

class _Play extends ConsumerWidget {
  const _Play(this.ink, {this.small = false});
  final Color ink;
  final bool small;
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final playing = ref.watch(playbackPlayingProvider);
    final loading = ref.watch(playbackLoadingProvider);
    return IconButton(
      key: ValueKey(small ? 'music-mini-toggle' : 'music-play-pause'),
      tooltip: playing ? context.l10n.actionPause : context.l10n.tooltipPlay,
      padding: EdgeInsets.zero,
      iconSize: small ? 32 : 54,
      color: ink,
      icon: loading
          ? SizedBox.square(
              dimension: 20,
              child: CircularProgressIndicator(color: ink, strokeWidth: 2),
            )
          : Icon(playing ? Icons.pause_rounded : Icons.play_arrow_rounded),
      onPressed: loading
          ? null
          : () => ref
                .read(musicPlayerControllerProvider)
                .togglePlayPause(playing),
    );
  }
}

class DeezerMini extends ConsumerWidget {
  const DeezerMini({super.key, required this.item, required this.onOpen});
  final MediaItem item;
  final VoidCallback onOpen;
  @override
  Widget build(BuildContext context, WidgetRef ref) => CoverSourceColorBuilder(
    imageSource: item.artUri?.toString(),
    builder: (context, source) {
      final (:fill, :ink) = deezerColors(source);
      return Material(
        key: const ValueKey('music-mini-surface'),
        clipBehavior: Clip.antiAlias,
        color: fill,
        animationDuration: Duration.zero,
        borderRadius: BorderRadius.circular(16),
        child: InkWell(
          onTap: onOpen,
          child: ConstrainedBox(
            constraints: const BoxConstraints(minHeight: 58),
            child: Row(
              children: [
                _Play(ink, small: true),
                const SizedBox(width: 7),
                Expanded(
                  child: PlayerTrackSwipeTitles(
                    current: item,
                    builder: (song) => Column(
                      mainAxisSize: MainAxisSize.min,
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          song.title,
                          style: TextStyle(
                            color: ink,
                            fontWeight: FontWeight.w600,
                            fontSize: 14,
                          ),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                        Text(
                          song.artist ?? '',
                          style: TextStyle(color: ink, fontSize: 12),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ],
                    ),
                  ),
                ),
                _Heart(item, ink),
                IconButton(
                  tooltip: 'Próxima faixa',
                  onPressed: ref.read(musicPlayerControllerProvider).next,
                  icon: Icon(Icons.skip_next_rounded, size: 29, color: ink),
                ),
              ],
            ),
          ),
        ),
      );
    },
  );
}

class DeezerPlayer extends ConsumerWidget {
  const DeezerPlayer({
    super.key,
    required this.item,
    required this.seekPreview,
    required this.onClose,
    required this.onMore,
    required this.onQueue,
    required this.onLyrics,
    required this.onPlaylist,
    required this.onArtist,
    required this.onAudioInfo,
  });
  final MediaItem item;
  final PlaybackSeekPreview seekPreview;
  final VoidCallback onAudioInfo;
  final VoidCallback onClose, onMore, onQueue, onLyrics, onPlaylist, onArtist;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final controller = ref.read(musicPlayerControllerProvider);
    final queue = ref.watch(playQueueProvider).value ?? const <MediaItem>[];
    final index = ref.watch(currentQueueIndexProvider);
    final paired = ref.watch(linkPhoneClientProvider) != null;
    final volume = ref.watch(
      settingsProvider.select((s) => s.playerShowVolume),
    );
    return CoverSourceColorBuilder(
      imageSource: item.artUri?.toString(),
      builder: (context, source) {
        final (:fill, :ink) = deezerColors(source);
        final light = ink == Colors.black;
        final caption = item.album?.trim();
        final label = caption == null || caption.isEmpty
            ? context.l10n.nowPlayingTitle
            : 'Álbum';
        Widget button(
          IconData icon,
          String tooltip,
          VoidCallback action, {
          double size = 24,
        }) => IconButton(
          tooltip: tooltip,
          icon: Icon(icon, color: ink, size: size),
          onPressed: action,
        );
        return AnnotatedRegion<SystemUiOverlayStyle>(
          value: light ? SystemUiOverlayStyle.dark : SystemUiOverlayStyle.light,
          child: Scaffold(
            key: const ValueKey('music-player-backdrop'),
            backgroundColor: fill,
            body: SafeArea(
              child: PlayerTrackSwipe(
                queue: queue,
                currentIndex: index,
                onSelected: (target) async {
                  final latest = ref.read(playQueueProvider).value;
                  final i =
                      latest?.indexWhere((entry) => identical(entry, target)) ??
                      -1;
                  if (i >= 0) await controller.jumpTo(i);
                },
                child: LayoutBuilder(
                  builder: (context, box) {
                    final scale =
                        MediaQuery.textScalerOf(context).scale(16) / 16;
                    final height = box.maxHeight;
                    final size = (height - 375 - 92 * (scale - 1)).clamp(
                      120.0,
                      box.maxWidth * .83,
                    );
                    final gap =
                        (height - size - 344 - 85 * (scale - 1)).clamp(
                          0.0,
                          200.0,
                        ) /
                        6;
                    Widget cover(MediaItem track) => Container(
                      width: size,
                      height: size,
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(14),
                        boxShadow: const [
                          BoxShadow(
                            color: Colors.black26,
                            blurRadius: 14,
                            offset: Offset(0, 5),
                          ),
                        ],
                      ),
                      clipBehavior: Clip.antiAlias,
                      child: PlayerArtwork(
                        artUri: track.artUri?.toString(),
                        colorScheme: Theme.of(context).colorScheme,
                        cacheWidth:
                            (size * MediaQuery.devicePixelRatioOf(context))
                                .round(),
                      ),
                    );
                    return SingleChildScrollView(
                      child: Padding(
                        padding: const EdgeInsets.symmetric(vertical: 6),
                        child: Column(
                          children: [
                            Padding(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 6,
                              ),
                              child: Row(
                                children: [
                                  button(
                                    Icons.keyboard_arrow_down,
                                    context.l10n.nowPlayingMinimize,
                                    onClose,
                                    size: 32,
                                  ),
                                  Expanded(
                                    child: Column(
                                      children: [
                                        Text(
                                          label,
                                          maxLines: 1,
                                          overflow: TextOverflow.ellipsis,
                                          style: TextStyle(
                                            color: ink,
                                            fontSize: 12,
                                          ),
                                        ),
                                        if (caption != null &&
                                            caption.isNotEmpty)
                                          Text(
                                            caption,
                                            maxLines: 1,
                                            overflow: TextOverflow.ellipsis,
                                            style: TextStyle(
                                              color: ink,
                                              fontSize: 14,
                                              fontWeight: FontWeight.w600,
                                            ),
                                          ),
                                      ],
                                    ),
                                  ),
                                  button(
                                    Icons.more_vert,
                                    MaterialLocalizations.of(
                                      context,
                                    ).moreButtonTooltip,
                                    onMore,
                                  ),
                                ],
                              ),
                            ),
                            SizedBox(height: gap * 1.5),
                            PlayerArtworkDragRegion(
                              child: SizedBox(
                                height: size + 24,
                                width: box.maxWidth,
                                child: Stack(
                                  alignment: Alignment.center,
                                  children: [
                                    if (index > 0 && index < queue.length)
                                      Positioned(
                                        right: (box.maxWidth + size) / 2 + 15,
                                        child: cover(queue[index - 1]),
                                      ),
                                    if (index >= 0 && index + 1 < queue.length)
                                      Positioned(
                                        left: (box.maxWidth + size) / 2 + 15,
                                        child: cover(queue[index + 1]),
                                      ),
                                    Stack(
                                      children: [
                                        cover(item),
                                        Positioned(
                                          bottom: 6,
                                          right: 9,
                                          child: TextButton.icon(
                                            key: const ValueKey(
                                              'music-lyrics-toggle',
                                            ),
                                            style: TextButton.styleFrom(
                                              foregroundColor: Colors.black,
                                              backgroundColor: Colors.white,
                                              shape: RoundedRectangleBorder(
                                                borderRadius:
                                                    BorderRadius.circular(7),
                                              ),
                                            ),
                                            onPressed: onLyrics,
                                            icon: const Icon(
                                              Icons.mic_none,
                                              size: 18,
                                            ),
                                            label: Text(
                                              context.l10n.nowPlayingTabLyrics,
                                            ),
                                          ),
                                        ),
                                      ],
                                    ),
                                  ],
                                ),
                              ),
                            ),
                            SizedBox(height: gap * .5),
                            Padding(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 20,
                              ),
                              child: SizedBox(
                                width: double.infinity,
                                child: Wrap(
                                  alignment: WrapAlignment.spaceBetween,
                                  crossAxisAlignment: WrapCrossAlignment.center,
                                  children: [
                                    button(
                                      Icons.share_outlined,
                                      context.l10n.trackMetadataShare,
                                      () => showSongShare(
                                        context,
                                        title: item.title,
                                        artist: item.artist ?? '',
                                      ),
                                    ),
                                    if (paired) LinkDevicesButton(color: ink),
                                    button(
                                      Icons.graphic_eq,
                                      context.l10n.audioInfoTitle,
                                      onAudioInfo,
                                    ),
                                    if (volume)
                                      button(
                                        Icons.volume_up_outlined,
                                        'Volume',
                                        () => showModalBottomSheet<void>(
                                          context: context,
                                          useRootNavigator: true,
                                          builder: (_) => const SafeArea(
                                            child: Padding(
                                              padding: EdgeInsets.all(20),
                                              child: PlayerVolumeControl(),
                                            ),
                                          ),
                                        ),
                                      ),
                                    button(
                                      Icons.add_circle_outline,
                                      'Adicionar à playlist',
                                      onPlaylist,
                                    ),
                                    _Heart(item, ink),
                                  ],
                                ),
                              ),
                            ),
                            _Timeline(item, ink, seekPreview),
                            SizedBox(height: gap * .4),
                            PlayerTrackSwipeTitles(
                              current: item,
                              builder: (track) => Padding(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 16,
                                ),
                                child: Column(
                                  children: [
                                    Text(
                                      track.title,
                                      style: TextStyle(
                                        fontSize: 20,
                                        fontWeight: FontWeight.w600,
                                        color: ink,
                                      ),
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                    ),
                                    if (track.artist?.isNotEmpty == true)
                                      InkWell(
                                        onTap: onArtist,
                                        child: Padding(
                                          padding: const EdgeInsets.symmetric(
                                            vertical: 8,
                                          ),
                                          child: Text(
                                            [track.artist, track.album]
                                                .whereType<String>()
                                                .where((s) => s.isNotEmpty)
                                                .join(' – '),
                                            maxLines: 1,
                                            overflow: TextOverflow.ellipsis,
                                            style: TextStyle(
                                              fontSize: 14,
                                              color: ink,
                                            ),
                                          ),
                                        ),
                                      ),
                                  ],
                                ),
                              ),
                            ),
                            SizedBox(height: gap * .7),
                            Padding(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 10,
                              ),
                              child: FittedBox(
                                fit: BoxFit.scaleDown,
                                child: SizedBox(
                                  width: (box.maxWidth - 20).clamp(
                                    270.0,
                                    480.0,
                                  ),
                                  child: Row(
                                    mainAxisAlignment:
                                        MainAxisAlignment.spaceBetween,
                                    children: [
                                      _Mode(
                                        PlayerPlaybackMode.repeat,
                                        ink,
                                        fill,
                                      ),
                                      button(
                                        Icons.skip_previous_rounded,
                                        'Faixa anterior',
                                        controller.previous,
                                        size: 38,
                                      ),
                                      _Play(ink),
                                      button(
                                        Icons.skip_next_rounded,
                                        'Próxima faixa',
                                        controller.next,
                                        size: 38,
                                      ),
                                      _Mode(
                                        PlayerPlaybackMode.shuffle,
                                        ink,
                                        fill,
                                      ),
                                    ],
                                  ),
                                ),
                              ),
                            ),
                            SizedBox(height: gap * 1.2),
                            PlayerQueueSwipeRegion(
                              onOpenQueue: onQueue,
                              child: Padding(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 11,
                                ),
                                child: Row(
                                  mainAxisAlignment:
                                      MainAxisAlignment.spaceBetween,
                                  children: [
                                    AudioOutputButton(
                                      color: ink,
                                      backgroundColor: Colors.transparent,
                                      width: 48,
                                    ),
                                    Flexible(
                                      child: _Mode(
                                        PlayerPlaybackMode.autoplay,
                                        ink,
                                        fill,
                                      ),
                                    ),
                                    button(
                                      Icons.queue_music,
                                      context.l10n.nowPlayingUpNext,
                                      onQueue,
                                    ),
                                  ],
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    );
                  },
                ),
              ),
            ),
          ),
        );
      },
    );
  }
}

class _Timeline extends ConsumerWidget {
  const _Timeline(this.item, this.ink, this.preview);
  final MediaItem item;
  final Color ink;
  final PlaybackSeekPreview preview;
  String clock(Duration d) =>
      '${d.inMinutes}:${d.inSeconds.remainder(60).toString().padLeft(2, '0')}';
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final duration = item.duration ?? Duration.zero;
    final position = ref.watch(playbackPositionProvider);
    return Directionality(
      textDirection: TextDirection.ltr,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 25),
        child: Column(
          children: [
            ValueListenableBuilder<Duration?>(
              valueListenable: preview,
              builder: (_, v, _) => DefaultTextStyle.merge(
                style: TextStyle(color: ink, fontSize: 12),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [Text(clock(v ?? position)), Text(clock(duration))],
                ),
              ),
            ),
            SliderTheme(
              data: SliderTheme.of(context).copyWith(
                activeTrackColor: ink,
                inactiveTrackColor: ink.withValues(alpha: .25),
                thumbColor: ink,
                thumbShape: const RoundSliderThumbShape(enabledThumbRadius: 6),
                trackHeight: 2.5,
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
          ],
        ),
      ),
    );
  }
}

class _Mode extends ConsumerWidget {
  const _Mode(this.mode, this.ink, this.fill);
  final PlayerPlaybackMode mode;
  final Color ink, fill;
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final action = watchPlaybackMode(context, ref, mode);
    return Semantics(
      toggled: action.selected,
      child: mode == PlayerPlaybackMode.autoplay
          ? TextButton.icon(
              style: TextButton.styleFrom(
                backgroundColor: ink.withValues(alpha: .07),
                foregroundColor: ink,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(9),
                ),
              ),
              onPressed: action.onPressed,
              icon: Icon(action.icon, size: 18),
              label: Text(
                action.selected
                    ? 'Automático ativado'
                    : 'Ativar reprodução automática',
                maxLines: 2,
                textAlign: TextAlign.center,
                overflow: TextOverflow.ellipsis,
              ),
            )
          : IconButton(
              tooltip: action.tooltip,
              style: IconButton.styleFrom(
                backgroundColor: action.selected ? ink : Colors.transparent,
                foregroundColor: action.selected ? fill : ink,
              ),
              onPressed: action.onPressed,
              icon: Icon(action.icon),
            ),
    );
  }
}
