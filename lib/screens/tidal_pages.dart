import 'package:material_ui/material_ui.dart';
import 'package:cupertino_ui/cupertino_ui.dart' show CupertinoIcons;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:mornye/constants/app_info.dart';
import 'package:mornye/controllers/clickable_metadata.dart';

import 'package:mornye/providers/library_collections_provider.dart';
import 'package:mornye/providers/user_profile_provider.dart';
import 'package:mornye/providers/weekly_releases_provider.dart';
import 'package:mornye/screens/listening_statistics_screen.dart';
import 'package:mornye/screens/mornye_library_screen.dart';
import 'package:mornye/screens/queue_tab.dart';
import 'package:mornye/screens/settings/appearance_settings_page.dart';
import 'package:mornye/screens/settings/download_settings_page.dart';
import 'package:mornye/screens/settings/library_settings_page.dart';
import 'package:mornye/screens/settings/playback_settings_page.dart';
import 'package:mornye/screens/settings/profile_edit_page.dart';
import 'package:mornye/screens/settings/profile_settings_page.dart';
import 'package:mornye/screens/settings/settings_tab.dart';
import 'package:mornye/services/weekly_releases.dart';
import 'package:mornye/widgets/cached_cover_image.dart';
import 'package:mornye/widgets/profile_avatar.dart';

class TidalDock extends StatelessWidget {
  const TidalDock({
    super.key,
    required this.index,
    required this.onSelect,
    required this.player,
  });
  final int index;
  final ValueChanged<int> onSelect;
  final Widget player;
  static const labels = [
    'Início',
    'Atualizações',
    'Busca',
    'Coleção',
    'Studio',
  ];
  static const icons = [
    CupertinoIcons.music_note_2,
    CupertinoIcons.bell,
    CupertinoIcons.search,
    Icons.library_music_outlined,
    CupertinoIcons.person_circle,
  ];
  @override
  Widget build(BuildContext context) => SafeArea(
    top: false,
    minimum: const EdgeInsets.fromLTRB(8, 0, 8, 6),
    child: Container(
      clipBehavior: Clip.antiAlias,
      decoration: BoxDecoration(
        color: const Color(0xff1d1d1d),
        borderRadius: BorderRadius.circular(38),
      ),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(11, 6, 11, 10),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            player,
            Row(
              children: [
                for (var i = 0; i < 5; i++)
                  Expanded(
                    child: Semantics(
                      selected: i == index,
                      button: true,
                      label: labels[i],
                      child: GestureDetector(
                        behavior: HitTestBehavior.opaque,
                        onTap: () => onSelect(i),
                        child: AnimatedContainer(
                          duration: const Duration(milliseconds: 160),
                          height: 50,
                          margin: const EdgeInsets.symmetric(horizontal: 2),
                          decoration: BoxDecoration(
                            color: i == index
                                ? const Color(0xff323232)
                                : Colors.transparent,
                            borderRadius: BorderRadius.circular(28),
                          ),
                          child: Icon(
                            icons[i],
                            color: i == index
                                ? Colors.white
                                : const Color(0xff929296),
                            size: 25,
                          ),
                        ),
                      ),
                    ),
                  ),
              ],
            ),
          ],
        ),
      ),
    ),
  );
}

void _open(BuildContext context, Widget page) =>
    Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => page));

class _Page extends StatelessWidget {
  const _Page(this.title, this.children, {this.action});
  final String title;
  final List<Widget> children;
  final Widget? action;
  @override
  Widget build(BuildContext context) => Scaffold(
    backgroundColor: Colors.black,
    body: SafeArea(
      bottom: false,
      child: ListView(
        padding: const EdgeInsets.fromLTRB(17, 14, 17, 180),
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  title,
                  style: const TextStyle(
                    fontSize: 30,
                    fontWeight: FontWeight.w800,
                    letterSpacing: -.8,
                  ),
                ),
              ),
              ?action,
            ],
          ),
          const SizedBox(height: 22),
          ...children,
        ],
      ),
    ),
  );
}

Widget _row(String title, VoidCallback onTap, {IconData? icon}) => InkWell(
  onTap: onTap,
  child: ConstrainedBox(
    constraints: const BoxConstraints(minHeight: 56),
    child: Row(
      children: [
        if (icon != null) ...[
          Icon(icon, size: 25, color: const Color(0xff9696a2)),
          const SizedBox(width: 16),
        ],
        Expanded(
          child: Text(
            title,
            style: const TextStyle(
              fontSize: 15,
              fontWeight: FontWeight.w600,
              color: Colors.white,
            ),
          ),
        ),
      ],
    ),
  ),
);
Widget _round(IconData icon, String hint, VoidCallback action) => IconButton(
  tooltip: hint,
  style: IconButton.styleFrom(
    backgroundColor: Colors.white10,
    foregroundColor: Colors.white,
    minimumSize: const Size.square(44),
  ),
  onPressed: action,
  icon: Icon(icon),
);
Widget _heading(String title) => Padding(
  padding: const EdgeInsets.only(top: 20, bottom: 14),
  child: Text(
    title,
    style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w800),
  ),
);

class TidalStudio extends ConsumerWidget {
  const TidalStudio({super.key, required this.openStore});
  final VoidCallback? openStore;
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final profile = ref.watch(userProfileProvider).value;
    final count = ref.watch(
      libraryCollectionsProvider.select((s) => s.favoriteArtists.length),
    );
    return _Page(
      'Studio',
      [
        Container(
          padding: const EdgeInsets.all(17),
          decoration: BoxDecoration(
            color: const Color(0xff1d1d1d),
            borderRadius: BorderRadius.circular(26),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  ProfileAvatar(
                    name: profile?.name ?? '',
                    photoPath: profile?.photoPath,
                    size: 66,
                  ),
                  const Spacer(),
                  if (profile != null) ...[
                    _round(
                      CupertinoIcons.pencil,
                      'Editar perfil',
                      () => _open(context, ProfileEditPage(profile: profile)),
                    ),
                    const SizedBox(width: 8),
                    _round(
                      CupertinoIcons.arrow_right,
                      'Meu perfil',
                      () =>
                          _open(context, ProfileSettingsPage(profile: profile)),
                    ),
                  ],
                ],
              ),
              const SizedBox(height: 24),
              if (profile?.name.isNotEmpty == true)
                Text(
                  profile!.name,
                  style: const TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              Text(
                '$count artistas favoritos',
                style: const TextStyle(color: Colors.white60, fontSize: 15),
              ),
            ],
          ),
        ),
        if (openStore != null)
          _row('Extensões', openStore!, icon: CupertinoIcons.square_grid_2x2),
      ],
      action: _round(
        CupertinoIcons.gear,
        'Configurações',
        () => _open(context, const TidalSettings()),
      ),
    );
  }
}

class TidalSettings extends StatelessWidget {
  const TidalSettings({super.key});
  @override
  Widget build(BuildContext context) => Scaffold(
    backgroundColor: Colors.black,
    appBar: AppBar(
      centerTitle: false,
      titleSpacing: 0,
      title: const Text(
        'Configurações',
        style: TextStyle(fontSize: 15, fontWeight: FontWeight.w700),
      ),
    ),
    body: ListView(
      padding: const EdgeInsets.fromLTRB(17, 5, 17, 185),
      children: [
        _row(
          'Áudio e reprodução',
          () => _open(context, const PlaybackSettingsPage()),
        ),
        _row(
          'Conteúdo baixado',
          () => _open(context, const DownloadSettingsPage()),
        ),
        _row('Meu conteúdo', () => _open(context, const LibrarySettingsPage())),
        _row('Tema', () => _open(context, const AppearanceSettingsPage())),
        _row(
          'Todas as configurações',
          () => _open(context, const Scaffold(body: SettingsTab(asPage: true))),
        ),
        _row(
          'Licenças',
          () => showLicensePage(
            context: context,
            applicationName: AppInfo.appName,
            applicationVersion: AppInfo.version,
          ),
        ),
        const SizedBox(height: 18),
        const Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Text('Versão'),
            Text(AppInfo.version, style: TextStyle(color: Colors.white60)),
          ],
        ),
      ],
    ),
  );
}

class TidalCollection extends StatelessWidget {
  const TidalCollection({
    super.key,
    required this.openLibrary,
    required this.openRadio,
    this.recent = const SizedBox.shrink(),
  });
  final Widget recent;
  final VoidCallback openLibrary;
  final VoidCallback? openRadio;
  @override
  Widget build(BuildContext context) {
    void section(String id) =>
        _open(context, Scaffold(body: QueueTab(librarySection: id)));
    void browse(MornyeLibraryPage page) => _open(
      context,
      Scaffold(
        body: MornyeLibraryScreen(page: page, onOpenSection: section),
      ),
    );
    return _Page(
      'Coleção',
      [
        if (openRadio != null)
          _row(
            'Rádio e podcasts',
            openRadio!,
            icon: CupertinoIcons.antenna_radiowaves_left_right,
          ),
        _row(
          'Playlists',
          () => section('playlists'),
          icon: CupertinoIcons.music_note_list,
        ),
        _row(
          'Álbuns',
          () => browse(MornyeLibraryPage.albums),
          icon: CupertinoIcons.circle_grid_hex,
        ),
        _row(
          'Músicas',
          () => section('all'),
          icon: CupertinoIcons.music_note_2,
        ),
        _row(
          'Artistas',
          () => browse(MornyeLibraryPage.artists),
          icon: CupertinoIcons.mic,
        ),
        _row(
          'Conteúdo baixado',
          () => section('downloads'),
          icon: CupertinoIcons.arrow_down_circle,
        ),
        _row(
          'Biblioteca completa',
          openLibrary,
          icon: Icons.library_music_outlined,
        ),
        _heading('Atividade recente'),
        recent,
        _row(
          'Adicionadas recentemente',
          () => browse(MornyeLibraryPage.recent),
          icon: CupertinoIcons.clock,
        ),
      ],
      action: IconButton(
        tooltip: 'Estatísticas',
        icon: const Icon(CupertinoIcons.chart_bar),
        onPressed: () => _open(context, const ListeningStatisticsScreen()),
      ),
    );
  }
}

String releasePeriod(DateTime date, DateTime now) {
  final today = DateTime(now.year, now.month, now.day);
  final monday = DateTime(now.year, now.month, now.day - today.weekday + 1);
  if (!date.isBefore(monday)) return 'Esta semana';
  if (!date.isBefore(DateTime(monday.year, monday.month, monday.day - 7))) {
    return 'Semana passada';
  }
  if (!date.isBefore(DateTime(now.year, now.month))) return 'Este mês';
  if (!date.isBefore(DateTime(now.year, now.month - 1))) return 'Mês passado';
  return 'Anteriores';
}

class TidalUpdates extends ConsumerWidget {
  const TidalUpdates({super.key});
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final feed = ref.watch(weeklyReleasesProvider(false));
    return _Page(
      'Atualizações',
      feed.when(
        loading: () => [const Center(child: CircularProgressIndicator())],
        error: (_, _) => [
          _row(
            'Tentar novamente',
            () => ref.invalidate(weeklyReleasesProvider(false)),
          ),
        ],
        data: (data) {
          final groups = <String, List<WeeklyRelease>>{};
          final now = DateTime.now();
          for (final release in [
            ...data.releases,
          ]..sort((a, b) => b.date.compareTo(a.date))) {
            (groups[releasePeriod(release.date, now)] ??= []).add(release);
          }
          return [
            if (groups.isEmpty)
              const Text(
                'Nenhum lançamento disponível dos seus artistas favoritos.',
                style: TextStyle(color: Colors.white70),
              ),
            for (final entry in groups.entries) ...[
              _heading(entry.key),
              for (final release in entry.value)
                InkWell(
                  onTap: () => navigateToAlbum(
                    context,
                    albumName: release.name,
                    albumId: release.id,
                    artistName: release.artist,
                    coverUrl: release.coverUrl,
                    extensionId: release.providerId,
                  ),
                  child: Padding(
                    padding: const EdgeInsets.only(bottom: 22),
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        if (release.coverUrl != null)
                          CachedCoverImage(
                            imageUrl: release.coverUrl!,
                            width: 66,
                            height: 66,
                            borderRadius: BorderRadius.zero,
                          )
                        else
                          const SizedBox.square(
                            dimension: 66,
                            child: Icon(Icons.album_outlined),
                          ),
                        const SizedBox(width: 16),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                release.name,
                                style: const TextStyle(
                                  fontSize: 16,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                              Text(
                                release.artist,
                                style: const TextStyle(
                                  color: Colors.white70,
                                  fontSize: 14,
                                ),
                              ),
                              const SizedBox(height: 5),
                              Text(
                                '${release.date.year}',
                                style: const TextStyle(
                                  letterSpacing: 1,
                                  color: Colors.white60,
                                  fontSize: 10,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
            ],
            _row('Atualizar lançamentos', () async {
              try {
                await ref
                    .refresh(weeklyReleasesProvider(true).future)
                    .then((_) {});
              } catch (_) {
                if (context.mounted) {
                  ScaffoldMessenger.of(context).showSnackBar(
                    const SnackBar(
                      content: Text(
                        'Não foi possível atualizar os lançamentos.',
                      ),
                    ),
                  );
                }
              } finally {
                if (context.mounted) {
                  ref.invalidate(weeklyReleasesProvider(false));
                }
              }
            }, icon: Icons.refresh),
          ];
        },
      ),
    );
  }
}

class TidalHomeHeader extends StatelessWidget {
  const TidalHomeHeader({super.key});
  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(top: 16, bottom: 18),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Padding(
          padding: EdgeInsets.fromLTRB(17, 0, 17, 28),
          child: Text(
            'Início',
            style: TextStyle(
              fontWeight: FontWeight.w800,
              fontSize: 29,
              letterSpacing: -1,
            ),
          ),
        ),
        SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          padding: const EdgeInsets.symmetric(horizontal: 17),
          child: Row(
            children: [
              for (final (i, title) in [
                'Para você',
                'Lançamentos',
                'Músicas',
              ].indexed)
                Padding(
                  padding: const EdgeInsets.only(right: 12),
                  child: Semantics(
                    selected: i == 0,
                    button: true,
                    child: GestureDetector(
                      onTap: () {
                        if (i == 0) {
                          Scrollable.maybeOf(context)?.position.animateTo(
                            0,
                            duration: const Duration(milliseconds: 220),
                            curve: Curves.easeOut,
                          );
                        } else {
                          _open(
                            context,
                            i == 1
                                ? const TidalUpdates()
                                : const Scaffold(
                                    body: QueueTab(librarySection: 'all'),
                                  ),
                          );
                        }
                      },
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 17,
                          vertical: 13,
                        ),
                        decoration: BoxDecoration(
                          color: i == 0
                              ? Colors.white
                              : const Color(0xff2a2a2a),
                          borderRadius: BorderRadius.circular(25),
                        ),
                        child: Text(
                          title,
                          style: TextStyle(
                            fontSize: 13,
                            fontWeight: FontWeight.w600,
                            color: i == 0 ? Colors.black : Colors.white,
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
            ],
          ),
        ),
      ],
    ),
  );
}

class TidalBrowse extends StatefulWidget {
  const TidalBrowse({super.key, required this.onQuery});
  final ValueChanged<String> onQuery;
  @override
  State<TidalBrowse> createState() => _TidalBrowseState();
}

class _TidalBrowseState extends State<TidalBrowse> {
  final expanded = <String>{};
  @override
  Widget build(BuildContext context) {
    final groups = {
      'Gêneros': [
        'Hip-hop',
        'Pop',
        'R&B/Soul',
        'Rock',
        'Sertanejo',
        'Funk',
        'MPB',
        'Eletrônica',
        'Jazz',
      ],
      'Temas': [
        'Natal',
        'Os melhores de ${DateTime.now().year}',
        'Para relaxar',
        'Treino',
        'Festa',
        'Concentração',
      ],
      'Décadas': [
        for (int i = 1950; i <= DateTime.now().year; i += 10) '${i}s',
      ],
    };
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        for (final entry in groups.entries) ...[
          Padding(
            padding: const EdgeInsets.fromLTRB(17, 2, 17, 14),
            child: Row(
              children: [
                Expanded(
                  child: Text(
                    entry.key,
                    style: const TextStyle(
                      fontSize: 20,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ),
                TextButton(
                  onPressed: () => setState(() {
                    if (!expanded.add(entry.key)) expanded.remove(entry.key);
                  }),
                  style: TextButton.styleFrom(
                    foregroundColor: Colors.white70,
                    backgroundColor: Colors.white.withValues(alpha: .1),
                    minimumSize: const Size(0, 26),
                    padding: const EdgeInsets.symmetric(horizontal: 8),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(7),
                    ),
                  ),
                  child: Text(
                    expanded.contains(entry.key)
                        ? 'RECOLHER'
                        : 'VISUALIZAÇÃO EM LISTA',
                    style: const TextStyle(
                      fontSize: 10,
                      fontWeight: FontWeight.w700,
                      letterSpacing: 1,
                    ),
                  ),
                ),
              ],
            ),
          ),
          if (expanded.contains(entry.key))
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 17),
              child: Column(
                children: [
                  for (final label in entry.value)
                    _row(label, () => widget.onQuery(label)),
                ],
              ),
            )
          else
            SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.symmetric(horizontal: 17),
              child: Row(
                children: [
                  for (final label in entry.value)
                    Padding(
                      padding: const EdgeInsets.only(right: 16),
                      child: Material(
                        color: const Color(0xff39383e),
                        borderRadius: BorderRadius.circular(17),
                        child: InkWell(
                          borderRadius: BorderRadius.circular(17),
                          onTap: () => widget.onQuery(label),
                          child: Padding(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 24,
                              vertical: 18,
                            ),
                            child: Text(
                              label,
                              style: const TextStyle(
                                color: Colors.white,
                                fontSize: 14,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ),
                        ),
                      ),
                    ),
                ],
              ),
            ),
          const SizedBox(height: 32),
        ],
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 17),
          child: Column(
            children: [
              _row(
                'Novo',
                () => widget.onQuery('Lançamentos'),
                icon: CupertinoIcons.calendar,
              ),
              _row(
                'Principais',
                () => widget.onQuery('Top Brasil'),
                icon: Icons.emoji_events_outlined,
              ),
              _row(
                'Dolby Atmos',
                () => widget.onQuery('Dolby Atmos'),
                icon: Icons.surround_sound_outlined,
              ),
            ],
          ),
        ),
      ],
    );
  }
}
