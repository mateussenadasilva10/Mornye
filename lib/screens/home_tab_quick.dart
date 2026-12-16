part of 'home_tab.dart';

/// Songs in Quick play: three rows of three.
const _homeQuickSongCount = 9;

/// Songs one stretch of the Library gives the day's picks.
const _homeQuickSongStretch = 30;

/// The page width from which Quick play is a shelf rather than a grid.
const _homeQuickGridMaxWidth = 600.0;

/// Space between Quick play boxes, across and down.
const _homeQuickGap = 4.0;

/// The stretches of a Library of [trackCount] songs the day's picks are
/// read from: all of a small one, else three places that move daily.
@visibleForTesting
List<({int offset, int limit})> homeQuickSongStretches(
  int trackCount,
  String day,
) {
  const whole = 3 * _homeQuickSongStretch;
  if (trackCount <= whole) return const [(offset: 0, limit: whole)];
  final starts = trackCount - _homeQuickSongStretch + 1;
  return [
    for (var stretch = 0; stretch < 3; stretch++)
      (
        offset: stableTextHash('$day|$stretch') % starts,
        limit: _homeQuickSongStretch,
      ),
  ];
}

/// Up to [limit] songs for Quick play: [played] first, then [pool] in the
/// day's order, one song per album while albums are left. Each song has its
/// own place in that order, so a Library change swaps a tile, not the grid.
@visibleForTesting
List<UnifiedLibraryItem> homeQuickSongPicks({
  required List<UnifiedLibraryItem> played,
  required List<UnifiedLibraryItem> pool,
  required String day,
  int limit = _homeQuickSongCount,
}) {
  String album(UnifiedLibraryItem song) => song.albumName.trim().isEmpty
      ? song.filePath
      : '${song.artistName}/${song.albumName}'.toLowerCase();
  final picks = <String, UnifiedLibraryItem>{};
  for (final song in played) {
    if (picks.length == limit) break;
    picks.putIfAbsent(song.filePath, () => song);
  }
  final order = {
    for (final song in pool)
      if (!picks.containsKey(song.filePath))
        song.filePath: stableTextHash('$day|${song.id}'),
  };
  final rest =
      [
        for (final song in pool)
          if (order.containsKey(song.filePath)) song,
      ]..sort((a, b) {
        final byOrder = order[a.filePath]!.compareTo(order[b.filePath]!);
        return byOrder != 0 ? byOrder : a.id.compareTo(b.id);
      });
  final albums = {for (final song in picks.values) album(song)};
  final repeats = <UnifiedLibraryItem>[];
  for (final song in rest) {
    if (picks.length == limit) break;
    if (picks.containsKey(song.filePath)) continue;
    if (albums.add(album(song))) {
      picks[song.filePath] = song;
    } else {
      repeats.add(song);
    }
  }
  for (final song in repeats) {
    if (picks.length == limit) break;
    picks.putIfAbsent(song.filePath, () => song);
  }
  return picks.values.toList();
}

/// The songs of Quick play: the Library's most played of the last four
/// weeks, then the day's picks from the Library. Read once per Library
/// state, so a song that earns a play does not move the tiles under a
/// finger.
final homeQuickSongsProvider =
    FutureProvider.autoDispose<List<UnifiedLibraryItem>>((ref) async {
      final includeLocal = ref.watch(
        settingsProvider.select((s) => s.localLibraryEnabled),
      );
      final memo = ref.read(_homeShelfMemoProvider);
      // Songs played from outside the Library come back without an entry.
      final played = [
        for (final (track: _, :item) in await _homeReplayableTracks(
          ref,
          limit: 2 * _homeQuickSongCount,
          followPlays: false,
        ))
          ?item,
      ];
      var pool = const <UnifiedLibraryItem>[];
      if (played.length < _homeQuickSongCount) {
        final counts = await ref.watch(
          libraryCountsProvider(
            LibraryCountsRequest.all(localLibraryEnabled: includeLocal),
          ).future,
        );
        final day = listeningDay(DateTime.now());
        final pages = await Future.wait([
          for (final (:offset, :limit) in homeQuickSongStretches(
            counts.allTrackCount,
            day,
          ))
            LibraryDatabase.instance.getQueueTrackPage(
              QueueLibraryDbQuery(
                includeLocal: includeLocal,
                limit: limit,
                offset: offset,
              ),
            ),
        ]);
        pool = [for (final rows in pages) ..._homeLibraryItemsOf(rows)];
      }
      final songs = homeQuickSongPicks(
        played: played,
        pool: pool,
        day: listeningDay(DateTime.now()),
      );
      final last = memo.quickSongs;
      if (last != null && _sameLibraryItems(last, songs)) return last;
      return memo.quickSongs = songs;
    });

bool _sameLibraryItems(
  List<UnifiedLibraryItem> first,
  List<UnifiedLibraryItem> second,
) {
  if (first.length != second.length) return false;
  for (var index = 0; index < first.length; index++) {
    if (!_sameLibraryItem(first[index], second[index])) return false;
  }
  return true;
}

/// Library songs one tap from playing: three boxes across on a phone, a
/// shelf where the page is wide. A tap plays the song with the others after
/// it.
class _HomeQuickPlay extends ConsumerWidget {
  const _HomeQuickPlay({required this.songs, required this.inset});

  final List<UnifiedLibraryItem> songs;
  final double inset;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final colorScheme = Theme.of(context).colorScheme;
    return LayoutBuilder(
      builder: (context, constraints) {
        final music = context.music;
        if (music != null &&
            songs.isNotEmpty &&
            constraints.maxWidth < _homeQuickGridMaxWidth) {
          final width = constraints.maxWidth - 2 * inset;
          final half = (width - 8) / 2;
          Widget pick(int i, {bool feature = false}) {
            final song = songs[i];
            final wide = feature || music.tidal || width < 300;
            final size = feature
                ? 136.0
                : music.tidal
                ? 58.0
                : 52.0;
            final radius = BorderRadius.circular(
              music.spotify ? 6 : music.cardRadius,
            );
            final cover = _homeLibraryCover(
              song,
              colorScheme,
              size,
              (size * MediaQuery.devicePixelRatioOf(context)).round(),
            );
            return SizedBox(
              key: ValueKey('home-quick-play-${song.id}'),
              width: wide ? width : half,
              child: Semantics(
                button: true,
                label: context.l10n.a11yOpenTrackByArtist(
                  song.trackName,
                  song.artistName,
                ),
                excludeSemantics: true,
                child: ClipRRect(
                  borderRadius: radius,
                  child: Material(
                    color: music.tidal
                        ? Colors.black
                        : colorScheme.surfaceContainer,
                    child: InkWell(
                      onTap: () =>
                          _homePlayLibraryItems(context, ref, songs, i),
                      child: DecoratedBox(
                        decoration: BoxDecoration(
                          gradient: music.deezer
                              ? LinearGradient(
                                  colors: [
                                    i.isEven
                                        ? const Color(0xff6b2589)
                                        : const Color(0xff402880),
                                    const Color(0xff261334),
                                  ],
                                )
                              : null,
                        ),
                        child: Row(
                          children: [
                            if (!feature)
                              SizedBox.square(dimension: size, child: cover),
                            Expanded(
                              child: Padding(
                                padding: EdgeInsets.all(feature ? 16 : 8),
                                child: Column(
                                  mainAxisSize: MainAxisSize.min,
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      song.trackName,
                                      maxLines: 2,
                                      overflow: TextOverflow.ellipsis,
                                      style: TextStyle(
                                        color: Colors.white,
                                        fontSize: feature
                                            ? 21
                                            : wide
                                            ? 15
                                            : 13,
                                        fontWeight: feature
                                            ? FontWeight.w800
                                            : FontWeight.w600,
                                      ),
                                    ),
                                    if (wide)
                                      Text(
                                        song.artistName,
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                        style: const TextStyle(
                                          color: Colors.white70,
                                          fontSize: 13,
                                        ),
                                      ),
                                    if (feature) ...[
                                      const SizedBox(height: 12),
                                      const AppIcon(
                                        Icons.play_circle_fill,
                                        size: 36,
                                        color: Colors.white,
                                      ),
                                    ],
                                  ],
                                ),
                              ),
                            ),
                            if (feature)
                              SizedBox.square(
                                dimension: math.min(width * .43, size),
                                child: cover,
                              )
                            else if (music.tidal)
                              const Padding(
                                padding: EdgeInsets.only(right: 12),
                                child: AppIcon(
                                  Icons.play_arrow,
                                  color: Colors.white,
                                ),
                              ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            );
          }

          return Padding(
            key: const ValueKey('music-quick-play'),
            padding: EdgeInsets.symmetric(horizontal: inset),
            child: Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                for (var i = 0; i < songs.length; i++)
                  pick(i, feature: i == 0 && !music.spotify),
              ],
            ),
          );
        }
        if (constraints.maxWidth >= _homeQuickGridMaxWidth) {
          return _HomeShelfSize(
            inset: inset,
            builder: (context, coverSize) => _HomeShelf(
              inset: inset,
              coverSize: coverSize,
              itemCount: songs.length,
              itemBuilder: (context, index) {
                final song = songs[index];
                return _HomeShelfTile(
                  size: coverSize,
                  title: song.trackName,
                  subtitle: song.artistName,
                  semanticLabel: context.l10n.a11yOpenTrackByArtist(
                    song.trackName,
                    song.artistName,
                  ),
                  cover: _homeLibraryCover(
                    song,
                    colorScheme,
                    coverSize,
                    (coverSize * MediaQuery.devicePixelRatioOf(context))
                        .round(),
                  ),
                  onTap: () =>
                      _homePlayLibraryItems(context, ref, songs, index),
                );
              },
            ),
          );
        }
        final size =
            ((constraints.maxWidth - 2 * inset - 2 * _homeQuickGap) / 3)
                .floorToDouble();
        return Padding(
          key: const ValueKey('home-quick-play-grid'),
          padding: EdgeInsets.symmetric(horizontal: inset),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              for (var row = 0; row < songs.length; row += 3) ...[
                if (row > 0) const SizedBox(height: _homeQuickGap),
                Row(
                  children: [
                    for (
                      var index = row;
                      index < row + 3 && index < songs.length;
                      index++
                    ) ...[
                      if (index > row) const SizedBox(width: _homeQuickGap),
                      _HomeQuickTile(
                        key: ValueKey('home-quick-play-${songs[index].id}'),
                        song: songs[index],
                        size: size,
                        onTap: () =>
                            _homePlayLibraryItems(context, ref, songs, index),
                      ),
                    ],
                  ],
                ),
              ],
            ],
          ),
        );
      },
    );
  }
}

/// One square of the Quick play grid: the cover with the song's title
/// inside it, over a darkened lower edge.
class _HomeQuickTile extends StatelessWidget {
  const _HomeQuickTile({
    super.key,
    required this.song,
    required this.size,
    required this.onTap,
  });

  final UnifiedLibraryItem song;
  final double size;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    final mornye = context.isMornye;
    final radius = BorderRadius.circular(mornye ? 10 : 12);
    return Semantics(
      button: true,
      label: context.l10n.a11yOpenTrackByArtist(
        song.trackName,
        song.artistName,
      ),
      excludeSemantics: true,
      child: ClipRRect(
        borderRadius: radius,
        child: SizedBox.square(
          dimension: size,
          child: Stack(
            fit: StackFit.expand,
            children: [
              _homeLibraryCover(
                song,
                colorScheme,
                size,
                (size * MediaQuery.devicePixelRatioOf(context)).round(),
              ),
              // The title sits on artwork; dim its lower edge.
              const DecoratedBox(
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.topCenter,
                    end: Alignment.bottomCenter,
                    colors: [Color(0x00000000), Color(0x99000000)],
                    stops: [0.45, 1],
                  ),
                ),
              ),
              PositionedDirectional(
                start: 8,
                end: 8,
                bottom: 7,
                child: Text(
                  song.trackName,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: Theme.of(context).textTheme.labelLarge?.copyWith(
                    color: Colors.white,
                    fontSize: 13,
                    height: 1.2,
                    fontWeight: mornye ? FontWeight.w600 : null,
                  ),
                ),
              ),
              Material(
                type: MaterialType.transparency,
                child: InkWell(onTap: onTap, borderRadius: radius),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
