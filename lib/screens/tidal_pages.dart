import 'package:cupertino_ui/cupertino_ui.dart' show CupertinoIcons;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:mornye/screens/audiobooks/audiobooks_screen.dart';
import 'package:mornye/screens/podcasts/podcasts_screen.dart';
import 'package:mornye/l10n/l10n.dart';
import 'package:mornye/constants/app_info.dart';
import 'package:mornye/controllers/clickable_metadata.dart';
import 'package:mornye/providers/library_collections_provider.dart';
import 'package:mornye/providers/user_profile_provider.dart';
import 'package:mornye/providers/weekly_releases_provider.dart';
import 'package:mornye/screens/listening_statistics_screen.dart';
import 'package:mornye/screens/mornye_library_screen.dart';
import 'package:mornye/screens/queue_tab.dart';
import 'package:mornye/screens/settings/about_page.dart';
import 'package:mornye/screens/settings/appearance_settings_page.dart';
import 'package:mornye/screens/settings/download_settings_page.dart';
import 'package:mornye/screens/settings/library_settings_page.dart';
import 'package:mornye/screens/settings/playback_settings_page.dart';
import 'package:mornye/screens/settings/profile_edit_page.dart';
import 'package:mornye/screens/settings/profile_settings_page.dart';
import 'package:mornye/screens/settings/settings_tab.dart';
import 'package:mornye/services/weekly_releases.dart';
import 'package:mornye/theme/music_theme.dart';
import 'package:mornye/utils/nav_bar_inset.dart';
import 'package:mornye/widgets/app_refresh_indicator.dart';
import 'package:mornye/widgets/audio_quality_badges.dart' show DolbyLogoPainter;
import 'package:mornye/widgets/cached_cover_image.dart';
import 'package:mornye/widgets/profile_avatar.dart';

const kTidalDockSurface = Color(0xff1c1c1e);
const kTidalMutedIcon = Color(0xff8e8e98);
const kTidalMutedText = Color(0xff9e9ea4);

/// Requests switching the TIDAL dock to [index] from a child page (e.g. Home).
class TidalDestinationNotification extends Notification {
  const TidalDestinationNotification(this.index);
  final int index;
}

/// Crisp vertical rounded-pill thumb used on TIDAL seek and volume sliders.
class TidalSliderThumbShape extends SliderComponentShape {
  const TidalSliderThumbShape({this.thumbSize = const Size(7, 18)});

  final Size thumbSize;

  @override
  Size getPreferredSize(bool isEnabled, bool isDiscrete) => thumbSize;

  @override
  void paint(
    PaintingContext context,
    Offset center, {
    required Animation<double> activationAnimation,
    required Animation<double> enableAnimation,
    required bool isDiscrete,
    required TextPainter labelPainter,
    required RenderBox parentBox,
    required SliderThemeData sliderTheme,
    required TextDirection textDirection,
    required double value,
    required double textScaleFactor,
    required Size sizeWithOverflow,
  }) {
    final paint = Paint()..color = sliderTheme.thumbColor ?? Colors.white;
    final rect = Rect.fromCenter(
      center: center,
      width: thumbSize.width,
      height: thumbSize.height,
    );
    context.canvas.drawRRect(
      RRect.fromRectAndRadius(rect, Radius.circular(thumbSize.width / 2)),
      paint,
    );
  }
}

/// Three crisp strokes (`/||`) matching the Collection dock and library icon.
class TidalLibraryGlyph extends StatelessWidget {
  const TidalLibraryGlyph({super.key, this.size = 24, required this.color});

  final double size;
  final Color color;

  @override
  Widget build(BuildContext context) => SizedBox.square(
    dimension: size,
    child: CustomPaint(painter: _TidalLibraryGlyphPainter(color)),
  );
}

class _TidalLibraryGlyphPainter extends CustomPainter {
  const _TidalLibraryGlyphPainter(this.color);
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final stroke = size.shortestSide * (1.9 / 24);
    final paint = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = stroke
      ..strokeCap = StrokeCap.round;
    final top = size.height * 0.16;
    final bottom = size.height * 0.84;
    canvas.drawLine(
      Offset(size.width * 0.33, top),
      Offset(size.width * 0.17, bottom),
      paint,
    );
    canvas.drawLine(
      Offset(size.width * 0.54, top),
      Offset(size.width * 0.54, bottom),
      paint,
    );
    canvas.drawLine(
      Offset(size.width * 0.79, top),
      Offset(size.width * 0.79, bottom),
      paint,
    );
  }

  @override
  bool shouldRepaint(_TidalLibraryGlyphPainter oldDelegate) =>
      oldDelegate.color != color;
}

class _TidalStatsGlyph extends StatelessWidget {
  const _TidalStatsGlyph({this.size = 22, required this.color});

  final double size;
  final Color color;

  @override
  Widget build(BuildContext context) => SizedBox.square(
    dimension: size,
    child: CustomPaint(painter: _TidalStatsGlyphPainter(color)),
  );
}

class _TidalStatsGlyphPainter extends CustomPainter {
  const _TidalStatsGlyphPainter(this.color);
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final stroke = size.shortestSide * (1.9 / 22);
    final paint = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = stroke
      ..strokeCap = StrokeCap.round;
    final bottom = size.height * 0.85;
    final span = size.height * 0.70;
    for (final (x, heightFraction) in const [
      (0.22, 0.45),
      (0.50, 0.95),
      (0.78, 0.65),
    ]) {
      final dx = size.width * x;
      canvas.drawLine(
        Offset(dx, bottom - span * heightFraction),
        Offset(dx, bottom),
        paint,
      );
    }
  }

  @override
  bool shouldRepaint(_TidalStatsGlyphPainter oldDelegate) =>
      oldDelegate.color != color;
}

class _TidalCover extends StatelessWidget {
  const _TidalCover({required this.url, required this.size, this.radius = 2});

  final String? url;
  final double size;
  final double radius;

  @override
  Widget build(BuildContext context) {
    final placeholder = Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        color: const Color(0xff1d1d1f),
        borderRadius: BorderRadius.circular(radius),
      ),
      child: Icon(
        Icons.album_outlined,
        color: Colors.white38,
        size: size * 0.4,
      ),
    );
    final trimmed = url?.trim();
    if (trimmed == null || trimmed.isEmpty) return placeholder;
    final dpr = MediaQuery.devicePixelRatioOf(context).clamp(1.0, 3.0);
    final cacheWidth = (size * dpr).round();
    return ClipRRect(
      borderRadius: BorderRadius.circular(radius),
      child: SizedBox.square(
        dimension: size,
        child: LocalOrNetworkCoverImage(
          url: trimmed,
          width: size,
          height: size,
          localCacheWidth: cacheWidth,
          networkCacheWidth: cacheWidth,
          placeholder: (_) => placeholder,
        ),
      ),
    );
  }
}

class TidalCircleButton extends StatelessWidget {
  const TidalCircleButton({
    super.key,
    required this.icon,
    required this.tooltip,
    required this.onPressed,
    this.size = 44,
    this.backgroundColor,
    this.foregroundColor = Colors.white,
  });

  final Widget icon;
  final String tooltip;
  final VoidCallback? onPressed;
  final double size;
  final Color? backgroundColor;
  final Color foregroundColor;

  @override
  Widget build(BuildContext context) => IconButton(
    tooltip: tooltip,
    style: IconButton.styleFrom(
      backgroundColor: backgroundColor ?? Colors.white.withValues(alpha: 0.12),
      foregroundColor: foregroundColor,
      fixedSize: Size.square(size),
      minimumSize: Size.square(size),
      padding: EdgeInsets.zero,
      shape: const CircleBorder(),
    ),
    onPressed: onPressed,
    icon: icon,
  );
}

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

  static Widget iconFor(int index, Color color) => switch (index) {
    0 => Icon(CupertinoIcons.music_note_2, color: color, size: 24),
    1 => Icon(CupertinoIcons.bell, color: color, size: 24),
    2 => Icon(CupertinoIcons.search, color: color, size: 24),
    3 => TidalLibraryGlyph(size: 23, color: color),
    _ => Icon(CupertinoIcons.person_circle, color: color, size: 25),
  };

  @override
  Widget build(BuildContext context) => DecoratedBox(
    decoration: BoxDecoration(
      gradient: LinearGradient(
        begin: Alignment.topCenter,
        end: Alignment.bottomCenter,
        colors: [
          Colors.black.withValues(alpha: 0.0),
          Colors.black.withValues(alpha: 0.88),
          Colors.black,
        ],
        stops: const [0.0, 0.52, 0.92],
      ),
    ),
    child: SafeArea(
      top: false,
      minimum: const EdgeInsets.fromLTRB(10, 0, 10, 8),
      child: Container(
        clipBehavior: Clip.antiAlias,
        decoration: BoxDecoration(
          color: kTidalDockSurface,
          borderRadius: BorderRadius.circular(36),
        ),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(10, 8, 10, 8),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              player,
              Row(
                children: [
                  for (var i = 0; i < 5; i++)
                    Expanded(
                      child: Tooltip(
                        message: labels[i],
                        excludeFromSemantics: true,
                        child: Semantics(
                          selected: i == index,
                          button: true,
                          label: labels[i],
                          child: GestureDetector(
                            key: ValueKey('tidal-dock-$i'),
                            behavior: HitTestBehavior.opaque,
                            onTap: () => onSelect(i),
                            child: AnimatedContainer(
                              duration: const Duration(milliseconds: 160),
                              height: 48,
                              margin: const EdgeInsets.symmetric(horizontal: 2),
                              decoration: BoxDecoration(
                                color: i == index
                                    ? const Color(0xff303032)
                                    : Colors.transparent,
                                borderRadius: BorderRadius.circular(28),
                              ),
                              child: Center(
                                child: iconFor(
                                  i,
                                  i == index ? Colors.white : kTidalMutedIcon,
                                ),
                              ),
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
    ),
  );
}

void _open(BuildContext context, Widget page) =>
    Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => page));

Widget _pad(Widget child) =>
    Padding(padding: const EdgeInsets.symmetric(horizontal: 16), child: child);

class _Page extends StatelessWidget {
  const _Page(
    this.title,
    this.children, {
    this.action,
    this.padChildren = true,
    this.onRefresh,
  });

  final String title;
  final List<Widget> children;
  final Widget? action;
  final bool padChildren;
  final Future<void> Function()? onRefresh;

  @override
  Widget build(BuildContext context) {
    final route = ModalRoute.of(context);
    final showBack =
        route?.settings.name?.startsWith('/tidal/') != true &&
        (route?.canPop ?? false);
    final list = ListView(
      physics: onRefresh != null ? const AlwaysScrollableScrollPhysics() : null,
      padding: EdgeInsets.fromLTRB(0, 14, 0, context.navBarBottomInset + 24),
      children: [
        _pad(
          Row(
            children: [
              if (showBack) ...[
                IconButton(
                  tooltip: MaterialLocalizations.of(context).backButtonTooltip,
                  padding: EdgeInsets.zero,
                  constraints: const BoxConstraints.tightFor(
                    width: 40,
                    height: 40,
                  ),
                  icon: const Icon(
                    Icons.arrow_back,
                    size: 22,
                    color: Colors.white,
                  ),
                  onPressed: () => Navigator.of(context).maybePop(),
                ),
                const SizedBox(width: 6),
              ],
              Expanded(
                child: Text(
                  title,
                  style: const TextStyle(
                    fontSize: 30,
                    fontWeight: FontWeight.w800,
                    letterSpacing: -0.8,
                    color: Colors.white,
                  ),
                ),
              ),
              ?action,
            ],
          ),
        ),
        const SizedBox(height: 22),
        for (final child in children) padChildren ? _pad(child) : child,
      ],
    );
    return Scaffold(
      backgroundColor: Colors.black,
      body: SafeArea(
        bottom: false,
        child: onRefresh == null
            ? list
            : AppRefreshIndicator(onRefresh: onRefresh!, child: list),
      ),
    );
  }
}

Widget _row(
  String title,
  VoidCallback? onTap, {
  IconData? icon,
  Widget? leading,
  Color iconColor = kTidalMutedIcon,
  double minHeight = 54,
  double fontSize = 15.5,
  bool enabled = true,
}) => InkWell(
  borderRadius: BorderRadius.circular(8),
  onTap: enabled ? onTap : null,
  child: ConstrainedBox(
    constraints: BoxConstraints(minHeight: minHeight),
    child: Row(
      children: [
        if (leading != null) ...[
          leading,
          const SizedBox(width: 18),
        ] else if (icon != null) ...[
          Icon(icon, size: 24, color: iconColor),
          const SizedBox(width: 18),
        ],
        Expanded(
          child: Text(
            title,
            style: TextStyle(
              fontSize: fontSize,
              fontWeight: FontWeight.w600,
              color: enabled ? Colors.white : Colors.white38,
            ),
          ),
        ),
      ],
    ),
  ),
);

Widget _heading(String title, {double top = 22, double bottom = 14}) => Padding(
  padding: EdgeInsets.only(top: top, bottom: bottom),
  child: Text(
    title,
    style: const TextStyle(
      fontSize: 20,
      fontWeight: FontWeight.w800,
      color: Colors.white,
    ),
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
    final favoriteLabel = count == 1
        ? '1 artista favorito'
        : '$count artistas favoritos';
    return _Page(
      'Studio',
      [
        Container(
          padding: const EdgeInsets.all(20),
          decoration: BoxDecoration(
            color: const Color(0xff161618),
            borderRadius: BorderRadius.circular(24),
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
                    size: 72,
                    backgroundColor: const Color(0xff2e2e30),
                    foregroundColor: Colors.white,
                    emptyIcon: CupertinoIcons.person,
                  ),
                  const Spacer(),
                  if (profile != null) ...[
                    TidalCircleButton(
                      icon: const Icon(CupertinoIcons.pencil, size: 20),
                      tooltip: 'Editar perfil',
                      backgroundColor: const Color(0xff2a2a2d),
                      onPressed: () =>
                          _open(context, ProfileEditPage(profile: profile)),
                    ),
                    const SizedBox(width: 10),
                    TidalCircleButton(
                      icon: const Icon(CupertinoIcons.arrow_right, size: 20),
                      tooltip: 'Meu perfil',
                      backgroundColor: const Color(0xff2a2a2d),
                      onPressed: () =>
                          _open(context, ProfileSettingsPage(profile: profile)),
                    ),
                  ],
                ],
              ),
              const SizedBox(height: 28),
              if (profile?.name.isNotEmpty == true) ...[
                Text(
                  profile!.name,
                  style: const TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.w700,
                    color: Colors.white,
                  ),
                ),
                const SizedBox(height: 2),
              ],
              Text(
                favoriteLabel,
                style: const TextStyle(color: kTidalMutedText, fontSize: 14),
              ),
            ],
          ),
        ),
        if (openStore != null) ...[
          const SizedBox(height: 16),
          _row('Extensões', openStore!, icon: CupertinoIcons.square_grid_2x2),
        ],
      ],
      action: TidalCircleButton(
        icon: const Icon(CupertinoIcons.gear, size: 22),
        tooltip: 'Configurações',
        backgroundColor: kTidalDockSurface,
        onPressed: () => _open(context, const TidalSettings()),
      ),
    );
  }
}

class TidalSettings extends StatefulWidget {
  const TidalSettings({super.key});

  @override
  State<TidalSettings> createState() => _TidalSettingsState();
}

class _TidalSettingsState extends State<TidalSettings> {
  bool _initialized = false;
  bool _startedInTidal = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (!_initialized) {
      _initialized = true;
      _startedInTidal = context.music?.tidal == true;
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_startedInTidal && context.music?.tidal != true) {
      return const Scaffold(body: SettingsTab(asPage: true));
    }
    final canPop = ModalRoute.of(context)?.canPop ?? false;
    return Scaffold(
      backgroundColor: Colors.black,
      appBar: AppBar(
        backgroundColor: Colors.black,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        automaticallyImplyLeading: false,
        centerTitle: false,
        leadingWidth: canPop ? 52 : null,
        titleSpacing: canPop ? 0 : 16,
        leading: canPop
            ? IconButton(
                tooltip: MaterialLocalizations.of(context).backButtonTooltip,
                icon: const Icon(Icons.arrow_back, size: 22),
                onPressed: () => Navigator.of(context).maybePop(),
              )
            : null,
        title: const Text(
          'Configurações',
          style: TextStyle(
            fontSize: 18,
            fontWeight: FontWeight.w700,
            color: Colors.white,
          ),
        ),
      ),
      body: ListView(
        padding: EdgeInsets.fromLTRB(16, 4, 16, context.navBarBottomInset + 24),
        children: [
          _row(
            'Áudio e reprodução',
            () => _open(context, const PlaybackSettingsPage()),
          ),
          _row(
            'Conteúdo baixado',
            () => _open(context, const DownloadSettingsPage()),
          ),
          _row(
            'Meu conteúdo',
            () => _open(context, const LibrarySettingsPage()),
          ),
          _row('Tema', () => _open(context, const AppearanceSettingsPage())),
          _row(
            'Todas as configurações',
            () =>
                _open(context, const Scaffold(body: SettingsTab(asPage: true))),
          ),
          _row('Sobre', () => _open(context, const AboutPage())),
          _row(
            'Licenças',
            () => showLicensePage(
              context: context,
              applicationName: AppInfo.appName,
              applicationVersion: AppInfo.version,
            ),
          ),
          ConstrainedBox(
            constraints: const BoxConstraints(minHeight: 54),
            child: const Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(
                  'Versão',
                  style: TextStyle(
                    fontSize: 15.5,
                    fontWeight: FontWeight.w600,
                    color: Colors.white,
                  ),
                ),
                Text(
                  AppInfo.version,
                  style: TextStyle(fontSize: 14.5, color: kTidalMutedText),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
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
          _pad(
            _row(
              'Rádio e podcasts',
              openRadio!,
              icon: CupertinoIcons.dot_radiowaves_left_right,
              minHeight: 52,
            ),
          ),
        _pad(
          _row(
            context.l10n.libraryPodcasts,
            () => _open(context, const PodcastsScreen()),
            icon: Icons.podcasts_outlined,
            minHeight: 52,
          ),
        ),
        _pad(
          _row(
            context.l10n.libraryAudiobooks,
            () => _open(context, const AudiobooksScreen()),
            icon: Icons.menu_book_outlined,
            minHeight: 52,
          ),
        ),
        _pad(
          _row(
            'Playlists',
            () => section('playlists'),
            icon: CupertinoIcons.music_note_list,
            minHeight: 52,
          ),
        ),
        _pad(
          _row(
            'Álbuns',
            () => browse(MornyeLibraryPage.albums),
            icon: Icons.album_outlined,
            minHeight: 52,
          ),
        ),
        _pad(
          _row(
            'Músicas',
            () => section('all'),
            icon: CupertinoIcons.music_note_2,
            minHeight: 52,
          ),
        ),
        _pad(
          _row(
            'Artistas',
            () => browse(MornyeLibraryPage.artists),
            icon: CupertinoIcons.mic,
            minHeight: 52,
          ),
        ),
        _pad(
          _row(
            'Conteúdo baixado',
            () => section('downloads'),
            icon: CupertinoIcons.arrow_down_circle,
            minHeight: 52,
          ),
        ),
        _pad(
          _row(
            'Biblioteca completa',
            openLibrary,
            leading: const TidalLibraryGlyph(size: 22, color: kTidalMutedIcon),
            minHeight: 52,
          ),
        ),
        _pad(_heading('Atividade recente', top: 22, bottom: 14)),
        recent,
        _pad(
          _row(
            'Adicionadas recentemente',
            () => browse(MornyeLibraryPage.recent),
            icon: CupertinoIcons.clock,
            minHeight: 52,
          ),
        ),
      ],
      padChildren: false,
      action: IconButton(
        tooltip: 'Estatísticas',
        constraints: const BoxConstraints.tightFor(width: 44, height: 44),
        padding: EdgeInsets.zero,
        icon: const _TidalStatsGlyph(size: 22, color: Colors.white),
        onPressed: () => _open(context, const ListeningStatisticsScreen()),
      ),
    );
  }
}

String releasePeriod(DateTime date, DateTime now) {
  final day = DateTime(date.year, date.month, date.day);
  final today = DateTime(now.year, now.month, now.day);
  final monday = DateTime(
    today.year,
    today.month,
    today.day - today.weekday + 1,
  );
  if (!day.isBefore(monday)) return 'Esta semana';
  if (!day.isBefore(DateTime(monday.year, monday.month, monday.day - 7))) {
    return 'Semana passada';
  }
  if (!day.isBefore(DateTime(today.year, today.month))) return 'Este mês';
  if (!day.isBefore(DateTime(today.year, today.month - 1))) {
    return 'Mês passado';
  }
  return 'Anteriores';
}

class TidalUpdates extends ConsumerStatefulWidget {
  const TidalUpdates({super.key});

  @override
  ConsumerState<TidalUpdates> createState() => _TidalUpdatesState();
}

class _TidalUpdatesState extends ConsumerState<TidalUpdates> {
  bool _refreshing = false;

  Future<void> _refresh() async {
    if (_refreshing) return;
    setState(() => _refreshing = true);
    try {
      await ref.refresh(weeklyReleasesProvider(true).future).then((_) {});
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Não foi possível atualizar os lançamentos.'),
          ),
        );
      }
    } finally {
      if (mounted) {
        ref.invalidate(weeklyReleasesProvider(false));
        setState(() => _refreshing = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final feed = ref.watch(weeklyReleasesProvider(false));
    return _Page(
      'Atualizações',
      feed.when(
        loading: () => const [
          Padding(
            padding: EdgeInsets.only(top: 64),
            child: Center(
              child: CircularProgressIndicator(
                color: Colors.white,
                strokeWidth: 2.5,
              ),
            ),
          ),
        ],
        error: (_, _) => [
          const Padding(
            padding: EdgeInsets.only(bottom: 12),
            child: Text(
              'Não foi possível carregar os lançamentos.',
              style: TextStyle(color: kTidalMutedText, fontSize: 14),
            ),
          ),
          _row(
            'Tentar novamente',
            () => ref.invalidate(weeklyReleasesProvider(false)),
            icon: CupertinoIcons.refresh,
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
              const Padding(
                padding: EdgeInsets.only(bottom: 12),
                child: Text(
                  'Nenhum lançamento disponível dos seus artistas favoritos.',
                  style: TextStyle(color: Colors.white70, fontSize: 14),
                ),
              ),
            for (final (i, entry) in groups.entries.indexed) ...[
              _heading(entry.key, top: i == 0 ? 0 : 16, bottom: 14),
              for (final release in entry.value)
                InkWell(
                  borderRadius: BorderRadius.circular(8),
                  onTap: () => navigateToAlbum(
                    context,
                    albumName: release.name,
                    albumId: release.id,
                    artistName: release.artist,
                    coverUrl: release.coverUrl,
                    extensionId: release.providerId,
                  ),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(vertical: 10),
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        _TidalCover(url: release.coverUrl, size: 68, radius: 2),
                        const SizedBox(width: 16),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                release.name,
                                maxLines: 2,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(
                                  fontSize: 15.5,
                                  fontWeight: FontWeight.w600,
                                  color: Colors.white,
                                ),
                              ),
                              const SizedBox(height: 2),
                              Text(
                                release.artist,
                                maxLines: 2,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(
                                  color: kTidalMutedText,
                                  fontSize: 13.5,
                                  height: 1.3,
                                ),
                              ),
                              const SizedBox(height: 6),
                              Text(
                                '${release.date.year}',
                                style: const TextStyle(
                                  letterSpacing: 0.8,
                                  color: Color(0xff8e8e94),
                                  fontSize: 11,
                                  fontWeight: FontWeight.w500,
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
            _row(
              _refreshing
                  ? 'Atualizando lançamentos...'
                  : 'Atualizar lançamentos',
              _refresh,
              icon: CupertinoIcons.refresh,
              enabled: !_refreshing,
            ),
          ];
        },
      ),
      onRefresh: _refresh,
    );
  }
}

class TidalHomeHeader extends StatelessWidget {
  const TidalHomeHeader({super.key, this.onOpenUpdates});

  final VoidCallback? onOpenUpdates;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(top: 16, bottom: 18),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Padding(
          padding: EdgeInsets.fromLTRB(16, 0, 16, 24),
          child: Text(
            'Início',
            style: TextStyle(
              fontWeight: FontWeight.w800,
              fontSize: 30,
              letterSpacing: -0.8,
              color: Colors.white,
            ),
          ),
        ),
        SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          padding: const EdgeInsets.symmetric(horizontal: 16),
          child: Row(
            children: [
              for (final (i, title) in const [
                'Para você',
                'Lançamentos',
                'Músicas',
              ].indexed)
                Padding(
                  padding: EdgeInsets.only(right: i == 2 ? 0 : 10),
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
                        } else if (i == 1) {
                          if (onOpenUpdates != null) {
                            onOpenUpdates!();
                          } else {
                            const TidalDestinationNotification(
                              1,
                            ).dispatch(context);
                          }
                        } else {
                          _open(
                            context,
                            const Scaffold(
                              body: QueueTab(librarySection: 'all'),
                            ),
                          );
                        }
                      },
                      child: ConstrainedBox(
                        constraints: const BoxConstraints(minHeight: 42),
                        child: Container(
                          alignment: Alignment.center,
                          padding: const EdgeInsets.symmetric(
                            horizontal: 18,
                            vertical: 11,
                          ),
                          decoration: BoxDecoration(
                            color: i == 0
                                ? Colors.white
                                : const Color(0xff222224),
                            borderRadius: BorderRadius.circular(24),
                          ),
                          child: Text(
                            title,
                            style: TextStyle(
                              fontSize: 13.5,
                              fontWeight: FontWeight.w600,
                              color: i == 0 ? Colors.black : Colors.white,
                            ),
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
    final year = DateTime.now().year;
    final groups = {
      'Gêneros': const [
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
        'Os melhores de $year',
        'Para relaxar',
        'Treino',
        'Festa',
        'Concentração',
      ],
      'Décadas': [for (int i = 1950; i <= year; i += 10) '${i}s'],
    };
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const SizedBox(height: 14),
        for (final entry in groups.entries) ...[
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 2, 16, 14),
            child: Row(
              children: [
                Expanded(
                  child: Text(
                    entry.key,
                    style: const TextStyle(
                      fontSize: 20,
                      fontWeight: FontWeight.w800,
                      color: Colors.white,
                    ),
                  ),
                ),
                TextButton(
                  onPressed: () => setState(() {
                    if (!expanded.add(entry.key)) expanded.remove(entry.key);
                  }),
                  style: TextButton.styleFrom(
                    foregroundColor: Colors.white70,
                    backgroundColor: const Color(0xff1e1e20),
                    minimumSize: const Size(0, 34),
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 6,
                    ),
                    tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(6),
                    ),
                  ),
                  child: Text(
                    expanded.contains(entry.key)
                        ? 'RECOLHER'
                        : 'VISUALIZAÇÃO EM LISTA',
                    style: const TextStyle(
                      fontSize: 10,
                      fontWeight: FontWeight.w700,
                      letterSpacing: 0.8,
                    ),
                  ),
                ),
              ],
            ),
          ),
          if (expanded.contains(entry.key))
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16),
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
              padding: const EdgeInsets.symmetric(horizontal: 16),
              child: Row(
                children: [
                  for (final (i, label) in entry.value.indexed)
                    Padding(
                      padding: EdgeInsets.only(
                        right: i == entry.value.length - 1 ? 0 : 14,
                      ),
                      child: Material(
                        color: const Color(0xff34343a),
                        borderRadius: BorderRadius.circular(16),
                        child: InkWell(
                          borderRadius: BorderRadius.circular(16),
                          onTap: () => widget.onQuery(label),
                          child: Padding(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 24,
                              vertical: 17,
                            ),
                            child: Text(
                              label,
                              style: const TextStyle(
                                color: Colors.white,
                                fontSize: 14.5,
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
          const SizedBox(height: 30),
        ],
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16),
          child: Column(
            children: [
              _row(
                'Novo',
                () => widget.onQuery('Lançamentos'),
                icon: CupertinoIcons.calendar,
                iconColor: Colors.white,
              ),
              _row(
                'Principais',
                () => widget.onQuery('Top Brasil'),
                icon: Icons.emoji_events_outlined,
                iconColor: Colors.white,
              ),
              _row(
                'Dolby Atmos',
                () => widget.onQuery('Dolby Atmos'),
                leading: SizedBox.square(
                  dimension: 24,
                  child: Center(
                    child: CustomPaint(
                      size: const Size(22, 16),
                      painter: DolbyLogoPainter(color: Colors.white),
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 16),
      ],
    );
  }
}
