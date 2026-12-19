import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:mornye/screens/audiobooks/audiobooks_screen.dart';
import 'package:mornye/screens/podcasts/podcasts_screen.dart';
import 'package:mornye/controllers/clickable_metadata.dart';
import 'package:mornye/l10n/l10n.dart';
import 'package:mornye/providers/library_collections_provider.dart';
import 'package:mornye/providers/music_player_provider.dart';
import 'package:mornye/providers/playback_provider.dart';
import 'package:mornye/providers/settings_provider.dart';
import 'package:mornye/providers/user_profile_provider.dart';
import 'package:mornye/providers/weekly_releases_provider.dart';
import 'package:mornye/screens/favorite_artists_screen.dart';
import 'package:mornye/screens/library_tracks_folder_screen.dart';
import 'package:mornye/screens/listening_statistics_screen.dart';
import 'package:mornye/screens/mornye_library_screen.dart';
import 'package:mornye/providers/library_mixes_provider.dart';
import 'package:mornye/screens/library_mix_screen.dart';
import 'package:mornye/widgets/library_mix_cover.dart';
import 'package:mornye/widgets/playlist_picker_sheet.dart';
import 'package:mornye/utils/nav_bar_inset.dart';
import 'package:mornye/theme/music_theme.dart';
import 'package:mornye/screens/settings/about_page.dart';
import 'package:mornye/screens/queue_tab.dart';
import 'package:mornye/screens/settings/appearance_settings_page.dart';
import 'package:mornye/screens/settings/download_settings_page.dart';
import 'package:mornye/screens/settings/playback_settings_page.dart';
import 'package:mornye/screens/settings/profile_edit_page.dart';
import 'package:mornye/screens/settings/settings_tab.dart';
import 'package:mornye/services/shell_navigation_service.dart';
import 'package:mornye/widgets/app_snack_bar.dart';
import 'package:mornye/widgets/create_playlist_sheet.dart';
import 'package:mornye/widgets/player_artwork.dart';
import 'package:mornye/widgets/profile_avatar.dart';

const _violet = Color(0xffc584ff);
const _card = Color(0xff161419);
const _soft = Color(0xffb6b3bb);
const _margin = EdgeInsets.symmetric(horizontal: 16);

void _open(BuildContext context, Widget page) {
  Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => page));
}

void _section(BuildContext context, String id) =>
    _open(context, Scaffold(body: QueueTab(librarySection: id)));
void _albums(BuildContext context) => _open(
  context,
  Scaffold(
    body: MornyeLibraryScreen(
      page: MornyeLibraryPage.albums,
      onOpenSection: (s) => _section(context, s),
    ),
  ),
);
void _loved(BuildContext context) => _open(
  context,
  const LibraryTracksFolderScreen(mode: LibraryTracksFolderMode.loved),
);
void _playlist(BuildContext context, UserPlaylistCollection p) => _open(
  context,
  LibraryTracksFolderScreen(
    mode: LibraryTracksFolderMode.playlist,
    playlistId: p.id,
  ),
);

class DeezerBar extends StatelessWidget {
  const DeezerBar({super.key, required this.index, required this.onSelect});
  final int index;
  final ValueChanged<int> onSelect;
  static const tabs = [
    ('Início', Icons.home_outlined, Icons.home_rounded),
    ('Explorar', Icons.explore_outlined, Icons.explore),
    ('Biblioteca', Icons.library_music_outlined, Icons.library_music),
    ('Busca', Icons.search_rounded, Icons.search_rounded),
  ];
  @override
  Widget build(BuildContext context) => DecoratedBox(
    decoration: const BoxDecoration(
      color: _card,
      border: Border(top: BorderSide(color: Colors.white12)),
    ),
    child: SafeArea(
      top: false,
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 7),
        child: Row(
          children: [
            for (final (i, tab) in tabs.indexed)
              Expanded(
                child: Semantics(
                  selected: index == i,
                  button: true,
                  child: GestureDetector(
                    key: ValueKey('deezer-tab-$i'),
                    behavior: HitTestBehavior.opaque,
                    onTap: () => onSelect(i),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        AnimatedContainer(
                          duration: const Duration(milliseconds: 160),
                          width: 54,
                          height: 34,
                          decoration: BoxDecoration(
                            color: index == i
                                ? const Color(0xff362144)
                                : Colors.transparent,
                            borderRadius: BorderRadius.circular(11),
                          ),
                          child: Icon(
                            index == i ? tab.$3 : tab.$2,
                            size: 26,
                            color: index == i ? _violet : _soft,
                          ),
                        ),
                        const SizedBox(height: 3),
                        Text(
                          tab.$1,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontSize: 12,
                            color: index == i ? Colors.white : _soft,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
          ],
        ),
      ),
    ),
  );
}

Widget _art(
  BuildContext context,
  String? uri,
  double size, {
  double radius = 10,
  IconData fallback = Icons.album_outlined,
}) => SizedBox.square(
  dimension: size,
  child: ClipRRect(
    borderRadius: BorderRadius.circular(radius),
    child: uri == null || uri.isEmpty
        ? ColoredBox(
            color: const Color(0xff302538),
            child: Icon(fallback, color: _violet, size: size * .43),
          )
        : PlayerArtwork(
            artUri: uri,
            colorScheme: Theme.of(context).colorScheme,
            cacheWidth: (size * 3).round(),
          ),
  ),
);

class DeezerHeader extends ConsumerWidget {
  const DeezerHeader(this.title, {super.key, this.actions = const []});
  final String title;
  final List<Widget> actions;
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final p = ref.watch(userProfileProvider).value;
    return SafeArea(
      bottom: false,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(9, 6, 10, 2),
        child: Row(
          children: [
            IconButton(
              tooltip: 'Meu perfil',
              onPressed: () => _open(context, const DeezerProfile()),
              icon: ProfileAvatar(
                name: p?.name ?? '',
                photoPath: p?.photoPath,
                size: 34,
                backgroundColor: const Color(0xff40215a),
                foregroundColor: _violet,
              ),
            ),
            const SizedBox(width: 4),
            Expanded(
              child: Text(
                title,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                  fontSize: 23,
                  fontWeight: FontWeight.w900,
                  letterSpacing: -.9,
                ),
              ),
            ),
            ...actions,
          ],
        ),
      ),
    );
  }
}

Widget _heading(
  String title, {
  String? subtitle,
  VoidCallback? onTap,
  int? count,
}) => Padding(
  padding: const EdgeInsets.fromLTRB(16, 28, 16, 13),
  child: InkWell(
    onTap: onTap,
    child: Row(
      children: [
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                title,
                style: const TextStyle(
                  fontSize: 19,
                  fontWeight: FontWeight.w600,
                  letterSpacing: -.4,
                ),
              ),
              if (subtitle != null)
                Text(
                  subtitle,
                  style: const TextStyle(fontSize: 14, color: _soft),
                ),
            ],
          ),
        ),
        if (count != null) Text('$count', style: const TextStyle(color: _soft)),
        if (onTap != null) const Icon(Icons.chevron_right),
      ],
    ),
  ),
);

Widget _rail(
  BuildContext context,
  double size,
  int length,
  Widget Function(int) item, {
  double lines = 48,
}) => SizedBox(
  height: size + MediaQuery.textScalerOf(context).scale(lines),
  child: ListView.separated(
    scrollDirection: Axis.horizontal,
    padding: _margin,
    itemCount: length,
    separatorBuilder: (_, _) => const SizedBox(width: 14),
    itemBuilder: (_, i) => SizedBox(width: size, child: item(i)),
  ),
);

Widget _tile(
  Widget cover,
  String title,
  VoidCallback onTap, {
  bool center = false,
  String? subtitle,
}) => InkWell(
  borderRadius: BorderRadius.circular(12),
  onTap: onTap,
  child: Column(
    crossAxisAlignment: center
        ? CrossAxisAlignment.center
        : CrossAxisAlignment.start,
    children: [
      cover,
      const SizedBox(height: 7),
      Text(
        title,
        maxLines: 2,
        textAlign: center ? TextAlign.center : null,
        overflow: TextOverflow.ellipsis,
        style: const TextStyle(
          fontSize: 14,
          height: 1.2,
          fontWeight: FontWeight.w500,
        ),
      ),
      if (subtitle != null)
        Text(
          subtitle,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: const TextStyle(fontSize: 13, color: _soft),
        ),
    ],
  ),
);

class DeezerHome extends ConsumerWidget {
  const DeezerHome({super.key});
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final artists = ref.watch(
      libraryCollectionsProvider.select((s) => s.favoriteArtists),
    );
    final year = DateTime.now().year;
    final cards = [
      (
        'Meu ano\nem música',
        '$year',
        const Color(0xffdac0ff),
        Icons.graphic_eq_rounded,
        () => _open(context, const ListeningStatisticsScreen()),
      ),
      (
        'Mais\nqueridas',
        'Favoritos',
        const Color(0xfff7e8ff),
        Icons.favorite,
        () => _loved(context),
      ),
      (
        'Minhas\nplaylists',
        'Coleções',
        const Color(0xffb6e2ff),
        Icons.library_music,
        () => _section(context, 'playlists'),
      ),
    ];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (artists.isNotEmpty) ...[
          _heading(
            'Seus artistas favoritos',
            onTap: () => _open(context, const FavoriteArtistsScreen()),
          ),
          _rail(context, 94, artists.length, (i) {
            final a = artists[i];
            return _tile(
              _art(context, a.imageUrl, 94, radius: 48, fallback: Icons.person),
              a.name,
              () => navigateToArtist(
                context,
                artistName: a.name,
                artistId: a.artistId,
                coverUrl: a.imageUrl,
                extensionId: a.providerId,
              ),
              center: true,
            );
          }),
        ],
        _heading('Seu ano em música', subtitle: 'Relembre o que você ouviu'),
        _rail(context, 154, cards.length, (i) {
          final (title, label, color, icon, tap) = cards[i];
          return _tile(
            Container(
              width: 154,
              height: 154,
              clipBehavior: Clip.antiAlias,
              decoration: BoxDecoration(
                color: color,
                borderRadius: BorderRadius.circular(10),
              ),
              child: Stack(
                children: [
                  Positioned(
                    right: -24,
                    bottom: -27,
                    child: Transform.rotate(
                      angle: -.22,
                      child: Icon(
                        icon,
                        size: 151,
                        color: Colors.deepPurple.withValues(alpha: .16),
                      ),
                    ),
                  ),
                  Positioned(
                    left: 11,
                    top: 12,
                    child: Icon(icon, color: const Color(0xff6723af)),
                  ),
                  Positioned(
                    left: 11,
                    right: 8,
                    bottom: 19,
                    child: FittedBox(
                      fit: BoxFit.scaleDown,
                      alignment: Alignment.centerLeft,
                      child: Text(
                        title.toUpperCase(),
                        style: const TextStyle(
                          fontWeight: FontWeight.w900,
                          height: 1,
                          fontSize: 24,
                          letterSpacing: -1.1,
                          color: Colors.black,
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
            label,
            tap,
          );
        }, lines: 38),
      ],
    );
  }
}

class DeezerExplore extends ConsumerWidget {
  const DeezerExplore({super.key});
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final releases = ref.watch(homeNewReleasesProvider);
    final mixes = ref.watch(libraryMixesProvider).value;
    final mix = mixes?.firstOrNull;
    final albums = releases.value ?? const [];
    return Scaffold(
      body: ListView(
        padding: EdgeInsets.only(bottom: context.navBarBottomInset + 24),
        children: [
          const DeezerHeader('Explorar'),
          _heading(
            'Descubra algo novo',
            subtitle: mix != null
                ? 'A partir da sua biblioteca'
                : 'Encontre outra música para ouvir',
          ),
          Padding(
            padding: _margin,
            child: Material(
              color: _card,
              borderRadius: BorderRadius.circular(12),
              clipBehavior: Clip.antiAlias,
              child: InkWell(
                onTap: () => mix == null
                    ? ShellNavigationService.requestTab(ShellTab.search)
                    : _open(context, LibraryMixScreen(view: mix)),
                child: LayoutBuilder(
                  builder: (context, box) {
                    final size = (box.maxWidth * .43).clamp(90.0, 170.0);
                    return Row(
                      children: [
                        if (mix != null)
                          LibraryMixCover(items: mix.items, size: size)
                        else
                          Container(
                            width: size,
                            height: size,
                            decoration: const BoxDecoration(
                              gradient: LinearGradient(
                                colors: [Color(0xff7613cc), Color(0xfff490cf)],
                                begin: Alignment.bottomLeft,
                                end: Alignment.topRight,
                              ),
                            ),
                            child: const Icon(
                              Icons.graphic_eq_rounded,
                              size: 70,
                            ),
                          ),
                        Expanded(
                          child: Padding(
                            padding: const EdgeInsets.all(12),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  mix == null
                                      ? 'Buscar músicas'
                                      : libraryMixTitle(context.l10n, mix.mix),
                                  maxLines: 3,
                                  overflow: TextOverflow.ellipsis,
                                  style: const TextStyle(
                                    fontSize: 17,
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                                const SizedBox(height: 6),
                                Text(
                                  mix == null
                                      ? 'Artistas, faixas e playlists'
                                      : libraryMixSubtitle(
                                          context.l10n,
                                          mix.mix,
                                        ),
                                  maxLines: 3,
                                  overflow: TextOverflow.ellipsis,
                                  style: const TextStyle(color: _soft),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ],
                    );
                  },
                ),
              ),
            ),
          ),
          _heading(
            'Últimos lançamentos',
            subtitle: 'Dos seus artistas favoritos',
          ),
          if (albums.isNotEmpty)
            _rail(context, 154, albums.length, (i) {
              final album = albums[i];
              return _tile(
                _art(context, album.coverUrl, 154),
                album.name,
                () => navigateToAlbum(
                  context,
                  albumName: album.name,
                  albumId: album.id,
                  artistName: album.artist,
                  coverUrl: album.coverUrl,
                  extensionId: album.providerId,
                ),
                subtitle: album.artist,
              );
            }, lines: 70)
          else if (releases.isLoading)
            const LinearProgressIndicator()
          else if (releases.hasError)
            _row(
              'Tentar carregar de novo',
              Icons.refresh,
              () => ref.invalidate(homeNewReleasesProvider),
            )
          else
            _row(
              'Escolher artistas favoritos',
              Icons.person_outline,
              () => _open(context, const FavoriteArtistsScreen()),
            ),
          const _Playlists(),
          if (ref.watch(settingsProvider.select((s) => s.showsRadioTab)))
            _row(
              'Rádios e podcasts',
              Icons.podcasts,
              () => ShellNavigationService.requestTab(ShellTab.radio),
            ),
          if (ref.watch(settingsProvider.select((s) => s.showExtensionStore)))
            _row(
              'Extensões',
              Icons.extension_outlined,
              () => ShellNavigationService.requestTab(ShellTab.repository),
            ),
        ],
      ),
    );
  }
}

Widget _row(String label, IconData icon, VoidCallback onTap, {int? count}) =>
    InkWell(
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 17, vertical: 15),
        child: Row(
          children: [
            Icon(icon, size: 22, color: _soft),
            const SizedBox(width: 12),
            Expanded(child: Text(label, style: const TextStyle(fontSize: 16))),
            if (count != null)
              Text('$count', style: const TextStyle(color: _soft)),
            const Icon(Icons.chevron_right, size: 20),
          ],
        ),
      ),
    );

class DeezerBrowse extends ConsumerWidget {
  const DeezerBrowse({
    super.key,
    required this.onQuery,
    required this.onRecognize,
  });
  final ValueChanged<String> onQuery;
  final VoidCallback onRecognize;
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final radio = ref.watch(settingsProvider.select((s) => s.showsRadioTab));
    final links = <(String, IconData, VoidCallback)>[
      (
        'Meu ano',
        Icons.insights,
        () => _open(context, const ListeningStatisticsScreen()),
      ),
      ('Mais queridas', Icons.favorite, () => _loved(context)),
      ('Playlists', Icons.queue_music, () => _section(context, 'playlists')),
      (
        'Artistas',
        Icons.people_alt,
        () => _open(context, const FavoriteArtistsScreen()),
      ),
      if (radio)
        (
          'Rádios',
          Icons.radio,
          () => ShellNavigationService.requestTab(ShellTab.radio),
        )
      else
        (
          'Downloads',
          Icons.download_for_offline,
          () => _section(context, 'downloads'),
        ),
      ('Álbuns', Icons.album, () => _albums(context)),
    ];
    const genres = [
      'Funk',
      'Pop',
      'Sertanejo',
      'Hip-hop',
      'Rock',
      'Eletrônica',
      'MPB',
      'Pagode',
    ];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: _margin,
          child: Material(
            color: const Color(0xff6605a4),
            borderRadius: BorderRadius.circular(17),
            clipBehavior: Clip.antiAlias,
            child: InkWell(
              onTap: onRecognize,
              child: Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: 14,
                  vertical: 13,
                ),
                child: Row(
                  children: [
                    const Expanded(
                      child: Text(
                        'Toque para identificar a música que está tocando',
                        style: TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                    const SizedBox(width: 18),
                    Container(
                      padding: const EdgeInsets.all(13),
                      decoration: const BoxDecoration(
                        shape: BoxShape.circle,
                        color: Color(0xffa841ff),
                        boxShadow: [
                          BoxShadow(color: Colors.white10, spreadRadius: 14),
                          BoxShadow(color: Colors.white10, spreadRadius: 30),
                        ],
                      ),
                      child: const Icon(Icons.mic_none_rounded, size: 26),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
        _heading('Vá além do streaming'),
        Padding(
          padding: _margin,
          child: LayoutBuilder(
            builder: (context, box) {
              final columns = box.maxWidth > 520 ? 6 : 3;
              final size = (box.maxWidth - (columns - 1) * 8) / columns;
              return Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  for (final (i, link) in links.indexed)
                    Material(
                      color: _card,
                      borderRadius: BorderRadius.circular(14),
                      child: InkWell(
                        borderRadius: BorderRadius.circular(14),
                        onTap: link.$3,
                        child: SizedBox(
                          width: size,
                          height:
                              size * .65 +
                              MediaQuery.textScalerOf(context).scale(46),
                          child: Column(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              Stack(
                                clipBehavior: Clip.none,
                                children: [
                                  Transform.rotate(
                                    angle: i.isEven ? -.14 : .14,
                                    child: Icon(
                                      link.$2,
                                      size: 42,
                                      color: [
                                        _violet,
                                        const Color(0xffffa0bd),
                                        const Color(0xffb4c7ff),
                                      ][i % 3],
                                    ),
                                  ),
                                  const Positioned(
                                    right: -5,
                                    top: -3,
                                    child: Icon(
                                      Icons.auto_awesome,
                                      size: 15,
                                      color: Colors.white,
                                    ),
                                  ),
                                ],
                              ),
                              const SizedBox(height: 9),
                              Text(
                                link.$1,
                                textAlign: TextAlign.center,
                                maxLines: 2,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(
                                  fontSize: 13,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                ],
              );
            },
          ),
        ),
        _heading('Gêneros'),
        Padding(
          padding: _margin,
          child: Column(
            children: [
              for (var i = 0; i < genres.length; i += 2)
                Padding(
                  padding: const EdgeInsets.only(bottom: 9),
                  child: Row(
                    children: [
                      for (final j in [i, i + 1]) ...[
                        if (j != i) const SizedBox(width: 10),
                        Expanded(
                          child: Material(
                            color: _card,
                            borderRadius: BorderRadius.circular(13),
                            clipBehavior: Clip.antiAlias,
                            child: InkWell(
                              onTap: () => onQuery(genres[j]),
                              child: Padding(
                                padding: const EdgeInsets.fromLTRB(
                                  12,
                                  14,
                                  4,
                                  14,
                                ),
                                child: Row(
                                  children: [
                                    Expanded(
                                      child: Text(
                                        genres[j],
                                        maxLines: 2,
                                        overflow: TextOverflow.ellipsis,
                                        style: const TextStyle(
                                          fontWeight: FontWeight.w700,
                                        ),
                                      ),
                                    ),
                                    Transform.rotate(
                                      angle: -.18,
                                      child: Icon(
                                        Icons.album_rounded,
                                        size: 40,
                                        color: Colors
                                            .primaries[(j * 3) %
                                                Colors.primaries.length]
                                            .shade200,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ),
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
            ],
          ),
        ),
      ],
    );
  }
}

class _Playlists extends ConsumerWidget {
  const _Playlists();
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final playlists = ref.watch(
      libraryCollectionsProvider.select((s) => s.playlists),
    );
    final size = (MediaQuery.sizeOf(context).width * .44).clamp(125.0, 182.0);
    return Column(
      children: [
        _heading(
          'Playlists',
          count: playlists.length,
          onTap: () => _section(context, 'playlists'),
        ),
        _rail(context, size, playlists.length + 1, (i) {
          if (i == 0) {
            return _tile(
              Container(
                width: size,
                height: size,
                decoration: BoxDecoration(
                  color: const Color(0xff27262a),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: const Icon(Icons.add, size: 36, color: _soft),
              ),
              'Criar uma playlist',
              () => showCreatePlaylistSheet(context, ref),
            );
          }
          final p = playlists[i - 1];
          final covers = p.tracks
              .take(12)
              .map((e) => e.track.coverUrl)
              .whereType<String>()
              .where((s) => s.isNotEmpty)
              .toSet()
              .take(4)
              .toList();
          final collage = p.coverImagePath == null && covers.length == 4;
          return _tile(
            collage
                ? ClipRRect(
                    borderRadius: BorderRadius.circular(12),
                    child: Column(
                      children: [
                        for (final j in [0, 2])
                          Row(
                            children: [
                              for (final url in covers.skip(j).take(2))
                                _art(context, url, size / 2, radius: 0),
                            ],
                          ),
                      ],
                    ),
                  )
                : _art(
                    context,
                    p.coverImagePath ?? p.previewCover ?? covers.firstOrNull,
                    size,
                    fallback: Icons.queue_music,
                  ),
            p.name,
            () => _playlist(context, p),
            subtitle: context.l10n.tracksCount(p.trackCount),
          );
        }, lines: 70),
      ],
    );
  }
}

class DeezerLibrary extends ConsumerWidget {
  const DeezerLibrary({super.key, required this.openFullLibrary});
  final VoidCallback openFullLibrary;
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final songs = ref.watch(libraryCollectionsProvider.select((s) => s.loved));
    final player = ref.watch(playerUiEnabledProvider);
    Future<void> play(int index) async {
      try {
        await ref
            .read(playbackProvider.notifier)
            .playTrackList(
              [for (final s in songs) s.track],
              collectionOrigin: "loved",
              startIndex: index,
            );
      } catch (e) {
        if (context.mounted) showCannotOpenFileSnackBar(context, e);
      }
    }

    return Scaffold(
      body: ListView(
        padding: EdgeInsets.only(bottom: context.navBarBottomInset + 24),
        children: [
          DeezerHeader(
            'Biblioteca',
            actions: [
              IconButton(
                tooltip: 'Criar uma playlist',
                onPressed: () => showCreatePlaylistSheet(context, ref),
                icon: const Icon(Icons.add, size: 28),
              ),
              IconButton(
                tooltip: 'Biblioteca completa',
                onPressed: openFullLibrary,
                icon: const Icon(Icons.dashboard_outlined),
              ),
              if (player)
                IconButton(
                  tooltip: 'Embaralhar biblioteca',
                  onPressed: () async {
                    try {
                      final ok = await ref
                          .read(musicPlayerControllerProvider)
                          .shuffleLibrary();
                      if (!ok && context.mounted) {
                        showAppSnackBar(
                          context,
                          content: Text(context.l10n.nowPlayingLibraryEmpty),
                        );
                      }
                    } catch (e) {
                      if (context.mounted) {
                        showCannotOpenFileSnackBar(context, e);
                      }
                    }
                  },
                  icon: const CircleAvatar(
                    radius: 17,
                    backgroundColor: Color(0xff9a36ed),
                    child: Icon(Icons.shuffle, size: 19, color: Colors.white),
                  ),
                ),
            ],
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 10, 16, 0),
            child: Material(
              color: _card,
              borderRadius: BorderRadius.circular(23),
              child: Padding(
                padding: const EdgeInsets.all(12),
                child: Column(
                  children: [
                    InkWell(
                      onTap: () => _loved(context),
                      child: Row(
                        children: [
                          Container(
                            width: 65,
                            height: 65,
                            decoration: BoxDecoration(
                              color: const Color(0xff35055a),
                              borderRadius: BorderRadius.circular(10),
                            ),
                            child: const Icon(
                              Icons.favorite,
                              color: _violet,
                              size: 40,
                            ),
                          ),
                          const SizedBox(width: 11),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                const Text(
                                  'Mais queridas',
                                  style: TextStyle(
                                    fontSize: 16,
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                                Text(
                                  context.l10n.tracksCount(songs.length),
                                  style: const TextStyle(color: _soft),
                                ),
                              ],
                            ),
                          ),
                          if (player && songs.isNotEmpty)
                            IconButton(
                              tooltip: 'Tocar favoritas',
                              onPressed: () => play(0),
                              icon: const Icon(
                                Icons.play_circle_outline,
                                size: 33,
                              ),
                            ),
                        ],
                      ),
                    ),
                    if (songs.isNotEmpty)
                      const Divider(height: 23, color: Colors.white12),
                    for (final (i, s) in songs.take(3).indexed)
                      InkWell(
                        onTap: () => player ? play(i) : _loved(context),
                        child: Padding(
                          padding: const EdgeInsets.symmetric(vertical: 4),
                          child: Row(
                            children: [
                              _art(context, s.track.coverUrl, 49),
                              const SizedBox(width: 9),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      s.track.name,
                                      style: const TextStyle(
                                        fontSize: 15,
                                        fontWeight: FontWeight.w600,
                                      ),
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                    ),
                                    Text(
                                      s.track.artistName,
                                      style: const TextStyle(color: _soft),
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                    ),
                                  ],
                                ),
                              ),
                              IconButton(
                                tooltip: 'Adicionar à playlist',
                                icon: const Icon(Icons.playlist_add),
                                onPressed: () => showAddTrackToPlaylistSheet(
                                  context,
                                  ref,
                                  s.track,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                  ],
                ),
              ),
            ),
          ),
          const _Playlists(),
          _row(
            context.l10n.libraryPodcasts,
            Icons.podcasts,
            () => _open(context, const PodcastsScreen()),
          ),
          _row(
            context.l10n.libraryAudiobooks,
            Icons.menu_book_rounded,
            () => _open(context, const AudiobooksScreen()),
          ),
          _row(
            'Músicas',
            Icons.music_note_outlined,
            () => _section(context, 'all'),
          ),
          _row('Álbuns', Icons.album_outlined, () => _albums(context)),
          _row(
            'Artistas',
            Icons.people_outline,
            () => _open(context, const FavoriteArtistsScreen()),
          ),
          _row(
            'Conteúdo baixado',
            Icons.download_outlined,
            () => _section(context, 'downloads'),
          ),
          _row(
            'Biblioteca completa',
            Icons.dashboard_outlined,
            openFullLibrary,
          ),
        ],
      ),
    );
  }
}

class DeezerProfile extends ConsumerWidget {
  const DeezerProfile({super.key, this.settings = false});
  final bool settings;
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    // Remove only these style-specific routes, leaving the active settings
    // editor and the rest of the navigation stack intact.
    if (context.music?.deezer != true) {
      final route = ModalRoute.of(context);
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (context.mounted &&
            context.music?.deezer != true &&
            route != null &&
            route.isActive &&
            !route.isFirst) {
          route.navigator?.removeRoute(route);
        }
      });
      return const SizedBox.shrink();
    }
    final profile = ref.watch(userProfileProvider).value;
    final name = profile?.name.trim();
    final display = name == null || name.isEmpty ? 'Meu perfil' : name;
    final avatar = ProfileAvatar(
      name: name ?? '',
      photoPath: profile?.photoPath,
      size: settings ? 70 : 83,
    );
    final edit = profile == null
        ? null
        : () => _open(context, ProfileEditPage(profile: profile));
    final counts = ref.watch(
      libraryCollectionsProvider.select(
        (s) => (s.favoriteArtists.length, s.loved.length),
      ),
    );
    return Scaffold(
      appBar: AppBar(
        backgroundColor: Colors.black,
        title: settings
            ? const Text('Configurações', style: TextStyle(fontSize: 17))
            : null,
        centerTitle: false,
        actions: [
          if (!settings)
            IconButton(
              tooltip: 'Configurações',
              icon: const Icon(Icons.settings_outlined),
              onPressed: () =>
                  _open(context, const DeezerProfile(settings: true)),
            ),
        ],
      ),
      body: ListView(
        padding: EdgeInsets.only(bottom: context.navBarBottomInset + 24),
        children: [
          if (settings) ...[
            Center(child: avatar),
            const SizedBox(height: 10),
            Center(
              child: Text(
                display,
                style: const TextStyle(
                  fontWeight: FontWeight.w600,
                  fontSize: 20,
                ),
              ),
            ),
            _heading('Preferências'),
            Padding(
              padding: _margin,
              child: Material(
                color: _card,
                borderRadius: BorderRadius.circular(17),
                clipBehavior: Clip.antiAlias,
                child: Column(
                  children: [
                    if (edit != null)
                      _row('Editar perfil', Icons.person_outline, edit),
                    _row(
                      'Música',
                      Icons.music_note_outlined,
                      () => _open(context, const PlaybackSettingsPage()),
                    ),
                    _row(
                      'Offline e dados',
                      Icons.download_for_offline_outlined,
                      () => _open(context, const DownloadSettingsPage()),
                    ),
                    _row(
                      'Exibição',
                      Icons.visibility_outlined,
                      () => _open(context, const AppearanceSettingsPage()),
                    ),
                    _row(
                      'Sobre e licenças',
                      Icons.info_outline,
                      () => _open(context, const AboutPage()),
                    ),
                    _row(
                      'Todas as configurações',
                      Icons.tune,
                      () => _open(
                        context,
                        const Scaffold(body: SettingsTab(asPage: true)),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ] else ...[
            Padding(
              padding: _margin,
              child: Row(
                children: [
                  avatar,
                  const SizedBox(width: 16),
                  Expanded(
                    child: Text(
                      display,
                      style: const TextStyle(
                        fontWeight: FontWeight.w800,
                        fontSize: 21,
                      ),
                    ),
                  ),
                ],
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 15, 16, 0),
              child: OutlinedButton(
                onPressed: edit,
                style: OutlinedButton.styleFrom(
                  foregroundColor: Colors.white,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(8),
                  ),
                ),
                child: const Text('Editar perfil'),
              ),
            ),
            const _Playlists(),
            _row(
              'Mais queridas',
              Icons.favorite,
              () => _loved(context),
              count: counts.$2,
            ),
            _row('Álbuns', Icons.album, () => _albums(context)),
            _row(
              'Artistas favoritos',
              Icons.person,
              () => _open(context, const FavoriteArtistsScreen()),
              count: counts.$1,
            ),
            _row(
              'Estatísticas',
              Icons.bar_chart,
              () => _open(context, const ListeningStatisticsScreen()),
            ),
          ],
        ],
      ),
    );
  }
}
