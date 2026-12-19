import 'package:unorm_dart/unorm_dart.dart' as unicode;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:mornye/controllers/clickable_metadata.dart';
import 'package:mornye/l10n/l10n.dart';
import 'package:mornye/providers/library_collections_provider.dart';
import 'package:mornye/providers/music_player_provider.dart';
import 'package:mornye/providers/playback_provider.dart';
import 'package:mornye/providers/settings_provider.dart';
import 'package:mornye/providers/user_profile_provider.dart';
import 'package:mornye/screens/audiobooks/audiobooks_screen.dart';
import 'package:mornye/screens/home_tab.dart' show SpotifyRecent;
import 'package:mornye/screens/library_tracks_folder_screen.dart';
import 'package:mornye/screens/listening_statistics_screen.dart';
import 'package:mornye/screens/podcasts/podcasts_screen.dart';
import 'package:mornye/screens/queue_tab.dart';
import 'package:mornye/screens/settings/about_page.dart';
import 'package:mornye/screens/settings/appearance_settings_page.dart';
import 'package:mornye/screens/settings/download_settings_page.dart';
import 'package:mornye/screens/settings/library_settings_page.dart';
import 'package:mornye/screens/settings/link_settings_page.dart';
import 'package:mornye/screens/settings/lyrics_settings_page.dart';
import 'package:mornye/screens/settings/playback_settings_page.dart';
import 'package:mornye/screens/settings/profile_settings_page.dart';
import 'package:mornye/screens/settings/settings_tab.dart';
import 'package:mornye/screens/weekly_releases_screen.dart';
import 'package:mornye/services/shell_navigation_service.dart';
import 'package:mornye/theme/music_theme.dart';
import 'package:mornye/utils/nav_bar_inset.dart';
import 'package:mornye/widgets/app_snack_bar.dart';
import 'package:mornye/widgets/create_playlist_sheet.dart';
import 'package:mornye/widgets/player_artwork.dart';
import 'package:mornye/widgets/playlist_picker_sheet.dart';
import 'package:mornye/widgets/profile_avatar.dart';

const _green = Color(0xff1ed760);
const _grey = Color(0xffb5b5b5);
const _panel = Color(0xff292929);
const _heading = TextStyle(
  color: Colors.white,
  fontWeight: FontWeight.w800,
  fontSize: 21,
  letterSpacing: -.65,
);
const _section = TextStyle(
  color: Colors.white,
  fontWeight: FontWeight.bold,
  fontSize: 19,
  letterSpacing: -.4,
);

void _open(BuildContext context, Widget page) {
  Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => page));
}

const _all = Scaffold(body: QueueTab(librarySection: 'all'));
const _downloads = Scaffold(body: QueueTab(librarySection: 'downloads'));
const _liked = LibraryTracksFolderScreen(mode: LibraryTracksFolderMode.loved);
const _settings = Scaffold(body: SettingsTab(asPage: true));

class SpotifyBar extends ConsumerWidget {
  const SpotifyBar({
    super.key,
    required this.selected,
    required this.select,
    required this.radio,
  });
  final ShellTab selected;
  final ValueChanged<ShellTab> select;
  final bool radio;
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final actions = <(String, IconData, IconData, ShellTab?, VoidCallback)>[
      (
        'Início',
        Icons.home_outlined,
        Icons.home_rounded,
        ShellTab.home,
        () => select(ShellTab.home),
      ),
      (
        'Buscar',
        Icons.search,
        Icons.search_rounded,
        ShellTab.search,
        () => select(ShellTab.search),
      ),
      (
        'Sua Biblioteca',
        Icons.library_music_outlined,
        Icons.library_music,
        ShellTab.library,
        () => select(ShellTab.library),
      ),
      if (radio)
        (
          'Rádio',
          Icons.radio_outlined,
          Icons.radio,
          ShellTab.radio,
          () => select(ShellTab.radio),
        )
      else
        (
          'Ajustes',
          Icons.settings_outlined,
          Icons.settings,
          ShellTab.settings,
          () => select(ShellTab.settings),
        ),
      (
        'Criar',
        Icons.add,
        Icons.add,
        null,
        () => showCreatePlaylistSheet(context, ref),
      ),
    ];
    return DecoratedBox(
      decoration: const BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [Color(0xe5111111), Colors.black],
        ),
      ),
      child: SafeArea(
        top: false,
        child: Row(
          children: [
            for (final (title, icon, active, tab, tap) in actions)
              Expanded(
                flex: tab == ShellTab.library ? 14 : 10,
                child: Semantics(
                  button: true,
                  selected: tab == selected,
                  child: InkWell(
                    key: ValueKey('spotify-nav-$title'),
                    onTap: tap,
                    child: Padding(
                      padding: const EdgeInsets.fromLTRB(2, 9, 2, 8),
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(
                            selected == tab ? active : icon,
                            color: selected == tab ? Colors.white : _grey,
                            size: 27,
                          ),
                          const SizedBox(height: 4),
                          FittedBox(
                            fit: BoxFit.scaleDown,
                            child: Text(
                              title,
                              style: TextStyle(
                                color: selected == tab ? Colors.white : _grey,
                                fontSize: 11,
                                fontWeight: tab == selected
                                    ? FontWeight.w600
                                    : FontWeight.w400,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

class SpotifyHeader extends ConsumerWidget {
  const SpotifyHeader({super.key, this.title, this.actions = const []});
  final String? title;
  final List<Widget> actions;
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final p = ref.watch(userProfileProvider).value;
    return SafeArea(
      bottom: false,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(9, 6, 4, 8),
        child: Row(
          children: [
            IconButton(
              tooltip: 'Abrir menu do perfil',
              onPressed: () => _menu(context),
              icon: ProfileAvatar(
                name: p?.name ?? '',
                photoPath: p?.photoPath,
                size: 34,
                backgroundColor: _green,
                foregroundColor: Colors.black,
              ),
            ),
            const SizedBox(width: 7),
            Expanded(
              child: title != null
                  ? Text(
                      title!,
                      style: _heading,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    )
                  : SingleChildScrollView(
                      scrollDirection: Axis.horizontal,
                      child: Row(
                        children: [
                          for (final (label, page) in <(String, Widget?)>[
                            ('Tudo', null),
                            ('Música', _all),
                            ('Podcasts', const PodcastsScreen()),
                            ('Audiolivros', const AudiobooksScreen()),
                          ])
                            _Pill(
                              label,
                              page == null,
                              () => page == null
                                  ? Scrollable.maybeOf(
                                      context,
                                    )?.position.animateTo(
                                      0,
                                      duration: const Duration(
                                        milliseconds: 200,
                                      ),
                                      curve: Curves.easeOut,
                                    )
                                  : _open(context, page),
                            ),
                        ],
                      ),
                    ),
            ),
            ...actions,
          ],
        ),
      ),
    );
  }

  Future<void> _menu(BuildContext context) async {
    final next = await showGeneralDialog<VoidCallback>(
      context: context,
      barrierDismissible: true,
      barrierLabel: MaterialLocalizations.of(context).modalBarrierDismissLabel,
      transitionDuration: const Duration(milliseconds: 220),
      transitionBuilder: (_, animation, _, child) => SlideTransition(
        position: Tween(begin: const Offset(-1, 0), end: Offset.zero).animate(
          CurvedAnimation(parent: animation, curve: Curves.easeOutCubic),
        ),
        child: child,
      ),
      pageBuilder: (_, _, _) => Align(
        alignment: Alignment.centerLeft,
        child: SpotifyMenu(onPage: (page) => _open(context, page)),
      ),
    );
    if (context.mounted) next?.call();
  }
}

class _Pill extends StatelessWidget {
  const _Pill(this.text, this.active, this.tap);
  final String text;
  final bool active;
  final VoidCallback tap;
  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(right: 8),
    child: Semantics(
      selected: active,
      button: true,
      child: InkWell(
        onTap: tap,
        borderRadius: BorderRadius.circular(24),
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 7),
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
            decoration: BoxDecoration(
              color: active ? _green : _panel,
              borderRadius: BorderRadius.circular(24),
            ),
            child: Text(
              text,
              style: TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.w500,
                color: active ? Colors.black : Colors.white,
              ),
            ),
          ),
        ),
      ),
    ),
  );
}

class SpotifyMenu extends ConsumerWidget {
  const SpotifyMenu({super.key, required this.onPage});
  final ValueChanged<Widget> onPage;
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final p = ref.watch(userProfileProvider).value;
    void go(Widget page) =>
        Navigator.pop<VoidCallback>(context, () => onPage(page));
    return SizedBox(
      width: MediaQuery.sizeOf(context).width * .9,
      height: double.infinity,
      child: Material(
        color: const Color(0xff212121),
        child: SafeArea(
          child: ListView(
            children: [
              ListTile(
                contentPadding: const EdgeInsets.symmetric(
                  horizontal: 16,
                  vertical: 12,
                ),
                leading: ProfileAvatar(
                  name: p?.name ?? '',
                  photoPath: p?.photoPath,
                  size: 52,
                  backgroundColor: _green,
                  foregroundColor: Colors.black,
                ),
                title: Text(
                  p == null || p.name.trim().isEmpty ? 'Meu perfil' : p.name,
                  style: _section,
                ),
                subtitle: Text(
                  p == null ? 'Preferências' : 'Ver perfil',
                  style: const TextStyle(color: _grey),
                ),
                onTap: () => go(
                  p == null
                      ? const SpotifySettings()
                      : ProfileSettingsPage(profile: p),
                ),
              ),
              const Divider(height: 1, color: Colors.white24),
              for (final (icon, title, page) in <(IconData, String, Widget)>[
                (
                  Icons.queue_music,
                  'Minhas playlists',
                  const Scaffold(body: QueueTab(librarySection: 'playlists')),
                ),
                if (ref.watch(playerUiEnabledProvider))
                  (
                    Icons.show_chart,
                    'Estatísticas musicais',
                    const ListeningStatisticsScreen(),
                  ),
                if (ref.watch(playerUiEnabledProvider))
                  (Icons.history, 'Recentes', const SpotifyRecent()),
                (
                  Icons.campaign_outlined,
                  'Suas atualizações',
                  const WeeklyReleasesScreen(),
                ),
                (
                  Icons.settings_outlined,
                  'Configurações e privacidade',
                  const SpotifySettings(),
                ),
                (Icons.download_for_offline_outlined, 'Downloads', _downloads),
                (
                  Icons.devices_outlined,
                  'Dispositivos',
                  const LinkSettingsPage(),
                ),
              ])
                ListTile(
                  leading: Icon(icon, color: Colors.white, size: 26),
                  title: Text(title, style: const TextStyle(fontSize: 16)),
                  onTap: () => go(page),
                ),
              if (ref.watch(
                settingsProvider.select((s) => s.showExtensionStore),
              ))
                ListTile(
                  leading: const Icon(Icons.extension_outlined),
                  title: const Text('Extensões'),
                  onTap: () => Navigator.pop<VoidCallback>(context, () {
                    ShellNavigationService.requestTab(ShellTab.repository);
                  }),
                ),
              const Divider(color: Colors.white12),
              const Padding(
                padding: EdgeInsets.all(16),
                child: Text(
                  'Mornye PT-BR',
                  style: TextStyle(color: _grey, fontWeight: FontWeight.bold),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class SpotifySettings extends StatelessWidget {
  const SpotifySettings({super.key});
  @override
  Widget build(BuildContext context) {
    if (context.music?.spotify != true) return _settings;
    return Scaffold(
      appBar: AppBar(
        backgroundColor: _panel,
        centerTitle: true,
        title: const Text(
          'Configurações',
          style: TextStyle(fontSize: 17, fontWeight: FontWeight.bold),
        ),
        actions: [
          IconButton(
            tooltip: 'Buscar nas configurações',
            icon: const Icon(Icons.search),
            onPressed: () => _open(context, _settings),
          ),
        ],
      ),
      body: ListView(
        padding: EdgeInsets.fromLTRB(8, 16, 8, context.navBarBottomInset + 24),
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              for (final (icon, text, page) in <(IconData, String, Widget)>[
                (
                  Icons.signal_cellular_alt,
                  'Dados e downloads',
                  const DownloadSettingsPage(),
                ),
                (
                  Icons.visibility_outlined,
                  'Aparência',
                  const AppearanceSettingsPage(),
                ),
              ])
                Expanded(
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 4),
                    child: Material(
                      color: _panel,
                      borderRadius: BorderRadius.circular(7),
                      child: InkWell(
                        onTap: () => _open(context, page),
                        child: Padding(
                          padding: const EdgeInsets.symmetric(
                            vertical: 14,
                            horizontal: 6,
                          ),
                          child: Column(
                            children: [
                              Icon(icon),
                              const SizedBox(height: 6),
                              Text(
                                text,
                                textAlign: TextAlign.center,
                                style: const TextStyle(fontSize: 13),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
            ],
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(8, 22, 8, 14),
            child: Row(
              children: [
                const Expanded(
                  child: Text(
                    'Mornye PT-BR',
                    style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16),
                  ),
                ),
                TextButton(
                  style: TextButton.styleFrom(
                    backgroundColor: Colors.white,
                    foregroundColor: Colors.black,
                  ),
                  onPressed: () => _open(context, _settings),
                  child: const Text('Ver tudo'),
                ),
              ],
            ),
          ),
          for (final (icon, label, subtitle, page)
              in <(IconData, String, String, Widget)>[
                (
                  Icons.music_note_outlined,
                  'Conteúdo e tela',
                  'Tema e personalização',
                  const AppearanceSettingsPage(),
                ),
                (
                  Icons.volume_up_outlined,
                  'Reprodução',
                  'Player e áudio',
                  const PlaybackSettingsPage(),
                ),
                (
                  Icons.lyrics_outlined,
                  'Letras',
                  'Exibição e sincronização',
                  const LyricsSettingsPage(),
                ),
                (
                  Icons.devices_outlined,
                  'Apps e dispositivos',
                  'Mornye Link',
                  const LinkSettingsPage(),
                ),
                (
                  Icons.download_for_offline_outlined,
                  'Economia de dados e modo offline',
                  'Preferências de download',
                  const DownloadSettingsPage(),
                ),
                (
                  Icons.library_music_outlined,
                  'Sua Biblioteca',
                  'Organização da coleção',
                  const LibrarySettingsPage(),
                ),
                (
                  Icons.info_outline,
                  'Informações e suporte',
                  'Versão e licenças',
                  const AboutPage(),
                ),
              ])
            ListTile(
              contentPadding: const EdgeInsets.symmetric(horizontal: 9),
              minLeadingWidth: 26,
              leading: Icon(icon, size: 26, color: Colors.white),
              title: Text(label),
              subtitle: Text(
                subtitle,
                style: const TextStyle(color: _grey, fontSize: 13),
              ),
              onTap: () => _open(context, page),
            ),
        ],
      ),
    );
  }
}

Widget _cover(
  BuildContext context,
  String? uri,
  double size, {
  bool round = false,
  IconData icon = Icons.music_note,
}) => ClipRRect(
  borderRadius: BorderRadius.circular(round ? size / 2 : 3),
  child: SizedBox.square(
    dimension: size,
    child: uri == null || uri.isEmpty
        ? ColoredBox(
            color: _panel,
            child: Icon(icon, color: _grey),
          )
        : PlayerArtwork(
            artUri: uri,
            colorScheme: Theme.of(context).colorScheme,
            cacheWidth: (size * 3).round(),
          ),
  ),
);

class SpotifyLibrary extends ConsumerStatefulWidget {
  const SpotifyLibrary({super.key, required this.openFullLibrary});
  final VoidCallback openFullLibrary;
  @override
  ConsumerState<SpotifyLibrary> createState() => _SpotifyLibraryState();
}

enum _Filter { playlists, artists }

String spotifySearchKey(String text) => unicode
    .nfd(text.trim().toLowerCase())
    .replaceAll(RegExp(r'[\u0300-\u036f]'), '');

class _SpotifyLibraryState extends ConsumerState<SpotifyLibrary> {
  _Filter? filter;
  String? query;
  @override
  Widget build(BuildContext context) {
    final collections = ref.watch(libraryCollectionsProvider);
    final needle = spotifySearchKey(query ?? '');
    bool matches(String text) =>
        needle.isEmpty || spotifySearchKey(text).contains(needle);
    final playlists = collections.playlists
        .where((p) => matches(p.name))
        .toList();
    final artists = collections.favoriteArtists
        .where((a) => matches(a.name))
        .toList();
    final liked = filter != _Filter.artists && matches('Músicas curtidas');
    final count =
        (filter == _Filter.artists ? 0 : playlists.length) +
        (filter == _Filter.playlists ? 0 : artists.length) +
        (liked ? 1 : 0);
    Widget row(Widget image, String name, String subtitle, VoidCallback tap) =>
        InkWell(
          onTap: tap,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 8),
            child: Row(
              children: [
                image,
                const SizedBox(width: 13),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        name,
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 16,
                          fontWeight: FontWeight.w500,
                        ),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                      const SizedBox(height: 4),
                      Text(
                        subtitle,
                        style: const TextStyle(color: _grey, fontSize: 13),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        );
    Widget tile(int index) {
      if (filter != _Filter.artists) {
        if (index < playlists.length) {
          final p = playlists[index];
          final images = p.tracks
              .take(12)
              .map((e) => e.track.coverUrl)
              .whereType<String>()
              .where((url) => url.isNotEmpty)
              .toSet()
              .take(4)
              .toList();
          final collage = images.length == 4 && p.coverImagePath == null;
          return row(
            collage
                ? Column(
                    children: [
                      for (final i in [0, 2])
                        Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            for (final j in [i, i + 1])
                              _cover(context, images[j], 33),
                          ],
                        ),
                    ],
                  )
                : _cover(
                    context,
                    p.coverImagePath ?? p.previewCover ?? images.firstOrNull,
                    66,
                    icon: Icons.queue_music,
                  ),
            p.name,
            p.tracksLoaded
                ? 'Playlist · ${context.l10n.tracksCount(p.tracks.length)}'
                : 'Playlist',
            () => _open(
              context,
              LibraryTracksFolderScreen(
                mode: LibraryTracksFolderMode.playlist,
                playlistId: p.id,
              ),
            ),
          );
        }
        index -= playlists.length;
        if (liked) {
          if (index == 0) {
            return row(
              Container(
                width: 66,
                height: 66,
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(4),
                  gradient: const LinearGradient(
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                    colors: [Color(0xff4811e4), Color(0xffb4dcce)],
                  ),
                ),
                child: const Icon(Icons.favorite, color: Colors.white),
              ),
              'Músicas curtidas',
              'Playlist · ${context.l10n.tracksCount(collections.loved.length)}',
              () => _open(context, _liked),
            );
          }
          index--;
        }
      }
      final a = artists[index];
      return row(
        _cover(context, a.imageUrl, 66, round: true, icon: Icons.person),
        a.name,
        'Artista',
        () => navigateToArtist(
          context,
          artistName: a.name,
          artistId: a.artistId,
          extensionId: a.providerId,
          coverUrl: a.imageUrl,
        ),
      );
    }

    return Scaffold(
      body: CustomScrollView(
        slivers: [
          SliverToBoxAdapter(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                SpotifyHeader(
                  title: 'Sua Biblioteca',
                  actions: [
                    IconButton(
                      tooltip: query == null
                          ? 'Buscar na coleção'
                          : 'Fechar busca',
                      icon: Icon(
                        query == null ? Icons.search : Icons.close,
                        size: 27,
                      ),
                      onPressed: () =>
                          setState(() => query = query == null ? '' : null),
                    ),
                    IconButton(
                      tooltip: 'Criar uma playlist',
                      icon: const Icon(Icons.add, size: 30),
                      onPressed: () => showCreatePlaylistSheet(context, ref),
                    ),
                  ],
                ),
                if (query != null)
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 14),
                    child: TextField(
                      autofocus: true,
                      decoration: const InputDecoration(
                        hintText: 'Filtrar playlists e artistas',
                      ),
                      onChanged: (s) => setState(() => query = s),
                    ),
                  ),
                SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  padding: const EdgeInsets.only(left: 10, bottom: 5),
                  child: Row(
                    children: [
                      for (final name in _Filter.values)
                        _Pill(
                          name == _Filter.playlists
                              ? context.l10n.searchPlaylists
                              : context.l10n.searchArtists,
                          filter == name,
                          () => setState(
                            () => filter = filter == name ? null : name,
                          ),
                        ),
                      _Pill(
                        context.l10n.libraryPodcasts,
                        false,
                        () => _open(context, const PodcastsScreen()),
                      ),
                      _Pill(
                        context.l10n.libraryAudiobooks,
                        false,
                        () => _open(context, const AudiobooksScreen()),
                      ),
                    ],
                  ),
                ),
                const Divider(color: Colors.black45, height: 1),
                if (count == 0)
                  const Padding(
                    padding: EdgeInsets.all(22),
                    child: Text(
                      'Nenhum resultado na sua coleção.',
                      style: TextStyle(color: _grey),
                    ),
                  ),
              ],
            ),
          ),
          SliverList.builder(itemCount: count, itemBuilder: (_, i) => tile(i)),
          SliverToBoxAdapter(
            child: Column(
              children: [
                ListTile(
                  leading: const Icon(Icons.library_music_outlined),
                  title: const Text('Biblioteca completa'),
                  onTap: widget.openFullLibrary,
                ),
                ListTile(
                  leading: const Icon(Icons.download_for_offline_outlined),
                  title: const Text('Downloads'),
                  onTap: () => _open(context, _downloads),
                ),
                SizedBox(height: context.navBarBottomInset + 20),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class SpotifyHome extends ConsumerWidget {
  const SpotifyHome({super.key});
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final data = ref.watch(libraryCollectionsProvider);
    final songs = data.loved;
    final first = songs.firstOrNull?.track;
    final enabled = ref.watch(playerUiEnabledProvider);
    final playlist = data.playlists.firstOrNull;
    final art =
        first?.coverUrl ?? playlist?.coverImagePath ?? playlist?.previewCover;
    Future<void> play(int i) async {
      if (!enabled || songs.isEmpty) {
        _open(
          context,
          songs.isNotEmpty
              ? _liked
              : playlist != null
              ? LibraryTracksFolderScreen(
                  mode: LibraryTracksFolderMode.playlist,
                  playlistId: playlist.id,
                )
              : _all,
        );
        return;
      }
      try {
        await ref
            .read(playbackProvider.notifier)
            .playTrackList(
              [for (final song in songs) song.track],
              collectionOrigin: "loved",
              startIndex: i,
            );
      } catch (e) {
        if (context.mounted) showCannotOpenFileSnackBar(context, e);
      }
    }

    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 0, 16, 14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Material(
            color: _panel,
            borderRadius: BorderRadius.circular(16),
            child: InkWell(
              onTap: () => play(0),
              borderRadius: BorderRadius.circular(16),
              child: Padding(
                padding: const EdgeInsets.fromLTRB(12, 12, 12, 6),
                child: Column(
                  children: [
                    AspectRatio(
                      aspectRatio: 1.95,
                      child: ClipRRect(
                        borderRadius: BorderRadius.circular(5),
                        child: Stack(
                          fit: StackFit.expand,
                          children: [
                            if (art != null)
                              PlayerArtwork(
                                artUri: art,
                                colorScheme: Theme.of(context).colorScheme,
                                cacheWidth: 900,
                              )
                            else
                              const DecoratedBox(
                                decoration: BoxDecoration(
                                  gradient: LinearGradient(
                                    colors: [
                                      Color(0xff3ac977),
                                      Color(0xff00403b),
                                    ],
                                  ),
                                ),
                                child: Icon(
                                  Icons.graphic_eq_rounded,
                                  size: 100,
                                  color: Colors.black45,
                                ),
                              ),
                            const DecoratedBox(
                              decoration: BoxDecoration(
                                gradient: LinearGradient(
                                  begin: Alignment.topCenter,
                                  end: Alignment.bottomCenter,
                                  colors: [
                                    Colors.black87,
                                    Colors.black26,
                                    Colors.black87,
                                  ],
                                  stops: [0, .4, 1],
                                ),
                              ),
                            ),
                            Padding(
                              padding: const EdgeInsets.all(12),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  const Text(
                                    'EM DESTAQUE',
                                    style: TextStyle(
                                      fontSize: 11,
                                      letterSpacing: 1.2,
                                      fontWeight: FontWeight.bold,
                                      color: Colors.white,
                                    ),
                                  ),
                                  const Spacer(),
                                  Flexible(
                                    flex: 3,
                                    child: Align(
                                      alignment: Alignment.bottomLeft,
                                      child: Text(
                                        first?.name ??
                                            playlist?.name ??
                                            'Sua música',
                                        style: _heading.copyWith(
                                          fontSize: 28,
                                          shadows: const [
                                            Shadow(
                                              color: Colors.black87,
                                              blurRadius: 8,
                                            ),
                                          ],
                                        ),
                                        maxLines: 2,
                                        overflow: TextOverflow.ellipsis,
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                    const SizedBox(height: 6),
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            first?.artistName ??
                                (playlist == null
                                    ? 'Sua Biblioteca'
                                    : 'Playlist'),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                        TextButton(
                          onPressed: () => play(0),
                          style: TextButton.styleFrom(
                            foregroundColor: Colors.black,
                            backgroundColor: Colors.white,
                          ),
                          child: Text(
                            enabled && first != null ? 'Ouça agora' : 'Abrir',
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
          ),
          if (songs.isNotEmpty) ...[
            const SizedBox(height: 30),
            const Text('Músicas curtidas', style: _section),
            const SizedBox(height: 8),
            for (final (i, s) in songs.take(3).indexed)
              InkWell(
                onTap: () => play(i),
                child: Padding(
                  padding: const EdgeInsets.symmetric(vertical: 7),
                  child: Row(
                    children: [
                      _cover(context, s.track.coverUrl, 50),
                      const SizedBox(width: 12),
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
                              style: const TextStyle(
                                fontSize: 13,
                                color: _grey,
                              ),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                          ],
                        ),
                      ),
                      const Icon(Icons.check_circle, color: _green, size: 21),
                      IconButton(
                        tooltip: 'Adicionar à playlist',
                        icon: const Icon(Icons.more_vert, color: _grey),
                        onPressed: () =>
                            showAddTrackToPlaylistSheet(context, ref, s.track),
                      ),
                    ],
                  ),
                ),
              ),
          ],
        ],
      ),
    );
  }
}

class SpotifyBrowse extends ConsumerWidget {
  const SpotifyBrowse({super.key, required this.onQuery});
  final ValueChanged<String> onQuery;
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final covers = ref
        .watch(libraryCollectionsProvider.select((s) => s.loved))
        .take(10)
        .map((s) => s.track.coverUrl)
        .whereType<String>()
        .where((s) => s.isNotEmpty)
        .toList();
    final actions = <(String, int, IconData, VoidCallback)>[
      ('Música', 0xffca1376, Icons.music_note, () => _open(context, _all)),
      (
        'Podcasts',
        0xff587000,
        Icons.podcasts,
        () => _open(context, const PodcastsScreen()),
      ),
      (
        'Audiolivros',
        0xff30449a,
        Icons.menu_book,
        () => _open(context, const AudiobooksScreen()),
      ),
      (
        'Lançamentos',
        0xff795294,
        Icons.campaign,
        () => _open(context, const WeeklyReleasesScreen()),
      ),
      (
        'Feito para você',
        0xff203363,
        Icons.favorite,
        () => _open(context, _liked),
      ),
    ];
    Widget grid(List<(String, int, IconData, VoidCallback)> cards) =>
        LayoutBuilder(
          builder: (_, box) {
            final width = (box.maxWidth - 14) / 2;
            return Wrap(
              spacing: 14,
              runSpacing: 14,
              children: [
                for (final (i, card) in cards.indexed)
                  SizedBox(
                    width: width,
                    height: MediaQuery.textScalerOf(
                      context,
                    ).scale(74).clamp(74, 148),
                    child: Material(
                      color: Color(card.$2),
                      borderRadius: BorderRadius.circular(6),
                      clipBehavior: Clip.antiAlias,
                      child: InkWell(
                        onTap: card.$4,
                        child: Stack(
                          children: [
                            Positioned(
                              bottom: -5,
                              right: -4,
                              child: Transform.rotate(
                                angle: .39,
                                child: DecoratedBox(
                                  decoration: const BoxDecoration(
                                    boxShadow: [
                                      BoxShadow(
                                        color: Colors.black38,
                                        blurRadius: 9,
                                      ),
                                    ],
                                  ),
                                  child:
                                      covers.isNotEmpty &&
                                          card.$3 == Icons.music_note
                                      ? _cover(
                                          context,
                                          covers[i % covers.length],
                                          56,
                                        )
                                      : Container(
                                          width: 55,
                                          height: 55,
                                          decoration: BoxDecoration(
                                            color: Color.lerp(
                                              Color(card.$2),
                                              Colors.white,
                                              .72,
                                            ),
                                            borderRadius: BorderRadius.circular(
                                              5,
                                            ),
                                          ),
                                          child: Icon(
                                            card.$3,
                                            size: 38,
                                            color: Color(card.$2),
                                          ),
                                        ),
                                ),
                              ),
                            ),
                            Padding(
                              padding: const EdgeInsets.fromLTRB(10, 8, 40, 3),
                              child: Text(
                                card.$1,
                                style: const TextStyle(
                                  fontSize: 15,
                                  fontWeight: FontWeight.bold,
                                  color: Colors.white,
                                ),
                                maxLines: 3,
                                overflow: TextOverflow.ellipsis,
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
        );
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          grid(actions),
          const SizedBox(height: 30),
          const Text('Descubra algo para você', style: _section),
          const SizedBox(height: 14),
          grid([
            for (final (name, color) in [
              ('Funk', 0xffbd3521),
              ('Pop', 0xff874f8a),
              ('Sertanejo', 0xff975404),
              ('Rap', 0xff165043),
              ('Rock', 0xffaa1729),
              ('Pagode', 0xff285a90),
            ])
              (name, color, Icons.music_note, () => onQuery(name)),
          ]),
        ],
      ),
    );
  }
}
