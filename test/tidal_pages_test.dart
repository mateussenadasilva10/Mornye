import 'dart:async';

import 'package:cupertino_ui/cupertino_ui.dart' show CupertinoIcons;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:mornye/l10n/l10n.dart';
import 'package:mornye/models/settings.dart';
import 'package:mornye/models/theme_settings.dart';
import 'package:mornye/providers/library_collections_provider.dart';
import 'package:mornye/providers/listening_rewind_provider.dart';
import 'package:mornye/providers/settings_provider.dart';
import 'package:mornye/providers/user_profile_provider.dart';
import 'package:mornye/providers/weekly_releases_provider.dart';
import 'package:mornye/screens/listening_statistics_screen.dart';
import 'package:mornye/screens/settings/settings_tab.dart';
import 'package:mornye/screens/tidal_pages.dart';
import 'package:mornye/services/listening_statistics.dart';
import 'package:mornye/services/user_profile_store.dart';
import 'package:mornye/services/weekly_releases.dart';
import 'package:mornye/theme/app_theme.dart';
import 'package:mornye/theme/music_theme.dart';
import 'package:mornye/widgets/profile_avatar.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'support/fixed_settings.dart';

class _FakeProfile extends UserProfileNotifier {
  _FakeProfile(this.profile);
  final UserProfile profile;

  @override
  Future<UserProfile> build() async => profile;
}

class _FakeCollections extends LibraryCollectionsNotifier {
  _FakeCollections(this.artistCount);
  final int artistCount;

  @override
  LibraryCollectionsState build() => LibraryCollectionsState(
    isLoaded: true,
    favoriteArtists: [
      for (var i = 0; i < artistCount; i++)
        CollectionArtistEntry(
          key: 'builtin:a$i',
          artistId: 'a$i',
          providerId: 'builtin',
          name: 'Artist $i',
          addedAt: DateTime(2026, 1, 1),
        ),
    ],
  );
}

void main() {
  setUp(() {
    SharedPreferences.setMockInitialValues({});
  });

  test('release groups cross year, month, and UTC boundaries', () {
    final now = DateTime(2026, 1, 8, 23, 30);
    expect(releasePeriod(DateTime(2026, 1, 5, 0, 1), now), 'Esta semana');
    expect(releasePeriod(DateTime.utc(2026, 1, 5, 23, 59), now), 'Esta semana');
    expect(releasePeriod(DateTime(2025, 12, 31, 12), now), 'Semana passada');
    expect(releasePeriod(DateTime(2025, 12, 15), now), 'Mês passado');
    expect(releasePeriod(DateTime(2025, 11, 30), now), 'Anteriores');

    final midMonth = DateTime(2026, 6, 20);
    expect(releasePeriod(DateTime(2026, 6, 15), midMonth), 'Esta semana');
    expect(releasePeriod(DateTime(2026, 6, 10), midMonth), 'Semana passada');
    expect(releasePeriod(DateTime(2026, 6, 2), midMonth), 'Este mês');
  });

  testWidgets('Tidal dock and genre lists work on narrow phones', (
    tester,
  ) async {
    await tester.binding.setSurfaceSize(const Size(340, 755));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    String? query;
    final taps = <int>[];
    await tester.pumpWidget(
      MaterialApp(
        theme: AppThemeStyle.tidal.musicTheme!.build(useSystemFont: false),
        home: Scaffold(
          body: SingleChildScrollView(
            child: TidalBrowse(onQuery: (s) => query = s),
          ),
          bottomNavigationBar: TidalDock(
            index: 2,
            onSelect: taps.add,
            player: const SizedBox(height: 58),
          ),
        ),
      ),
    );
    await tester.tap(find.text('Hip-hop'));
    expect(query, 'Hip-hop');
    await tester.tap(find.text('VISUALIZAÇÃO EM LISTA').first);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Rock'));
    expect(query, 'Rock');
    expect(find.byType(TidalLibraryGlyph), findsOneWidget);
    for (var i = 0; i < 5; i++) {
      await tester.tap(find.byKey(ValueKey('tidal-dock-$i')));
    }
    expect(taps, [0, 1, 2, 3, 4]);
    expect(tester.takeException(), isNull);
  });

  testWidgets('TidalHomeHeader dispatches destination notification', (
    tester,
  ) async {
    final destinations = <int>[];
    await tester.pumpWidget(
      MaterialApp(
        theme: AppThemeStyle.tidal.musicTheme!.build(useSystemFont: false),
        home: NotificationListener<TidalDestinationNotification>(
          onNotification: (notification) {
            destinations.add(notification.index);
            return true;
          },
          child: const Scaffold(body: TidalHomeHeader()),
        ),
      ),
    );
    await tester.tap(find.text('Lançamentos'));
    expect(destinations, [1]);
    expect(tester.takeException(), isNull);
  });

  testWidgets('TidalUpdates handles placeholder, empty, error, and refresh', (
    tester,
  ) async {
    var refreshes = 0;
    final refreshCompleter = Completer<WeeklyReleaseFeed>();
    final now = DateTime.now();

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          weeklyReleasesProvider(false).overrideWith(
            (_) async => WeeklyReleaseFeed([
              WeeklyRelease(
                id: 'r1',
                name: 'Sem Capa',
                artist: 'Artista Teste',
                providerId: 'ext',
                date: now,
              ),
            ]),
          ),
          weeklyReleasesProvider(true).overrideWith((_) {
            refreshes++;
            return refreshCompleter.future;
          }),
        ],
        child: MaterialApp(
          theme: AppThemeStyle.tidal.musicTheme!.build(useSystemFont: false),
          home: const TidalUpdates(),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('Sem Capa'), findsOneWidget);
    expect(find.byIcon(Icons.album_outlined), findsOneWidget);

    await tester.tap(find.text('Atualizar lançamentos'));
    await tester.pump();
    expect(refreshes, 1);
    expect(find.text('Atualizando lançamentos...'), findsOneWidget);
    await tester.tap(find.text('Atualizando lançamentos...'));
    await tester.pump();
    expect(refreshes, 1);
    refreshCompleter.complete(const WeeklyReleaseFeed([]));
    await tester.pumpAndSettle();
    await tester.pumpWidget(const SizedBox());

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          weeklyReleasesProvider(
            false,
          ).overrideWith((_) async => const WeeklyReleaseFeed([])),
        ],
        child: MaterialApp(
          theme: AppThemeStyle.tidal.musicTheme!.build(useSystemFont: false),
          home: const TidalUpdates(),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(
      find.text('Nenhum lançamento disponível dos seus artistas favoritos.'),
      findsOneWidget,
    );
    await tester.pumpWidget(const SizedBox());

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          weeklyReleasesProvider(
            false,
          ).overrideWith((_) => Future.error('boom')),
        ],
        child: MaterialApp(
          theme: AppThemeStyle.tidal.musicTheme!.build(useSystemFont: false),
          home: const TidalUpdates(),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('Tentar novamente'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('TidalCollection renders rows, glyph, and stats button', (
    tester,
  ) async {
    var openedLibrary = false;
    var openedRadio = false;
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          settingsProvider.overrideWith(
            () => FixedSettingsNotifier(const AppSettings()),
          ),
          listeningSummaryProvider.overrideWith(
            (_, _) async => const ListeningSummary(),
          ),
          listeningRewindSpotlightProvider.overrideWith((_) async => null),
        ],
        child: MaterialApp(
          theme: AppThemeStyle.tidal.musicTheme!.build(useSystemFont: false),
          locale: const Locale('pt', 'BR'),
          localizationsDelegates: appLocalizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: TidalCollection(
            openLibrary: () => openedLibrary = true,
            openRadio: () => openedRadio = true,
          ),
        ),
      ),
    );
    for (final label in const [
      'Rádio e podcasts',
      'Podcasts',
      'Audiolivros',
      'Playlists',
      'Álbuns',
      'Músicas',
      'Artistas',
      'Conteúdo baixado',
      'Biblioteca completa',
      'Atividade recente',
      'Adicionadas recentemente',
    ]) {
      await tester.scrollUntilVisible(
        find.text(label),
        100,
        scrollable: find.byType(Scrollable).first,
      );
      expect(find.text(label), findsOneWidget);
    }
    await tester.scrollUntilVisible(
      find.text('Biblioteca completa'),
      -100,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.tap(find.text('Biblioteca completa'));
    expect(openedLibrary, isTrue);
    await tester.scrollUntilVisible(
      find.text('Rádio e podcasts'),
      -100,
      scrollable: find.byType(Scrollable).first,
    );
    expect(find.byType(TidalLibraryGlyph), findsOneWidget);
    await tester.tap(find.text('Rádio e podcasts'));
    expect(openedRadio, isTrue);

    await tester.scrollUntilVisible(
      find.byTooltip('Estatísticas'),
      -100,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.tap(find.byTooltip('Estatísticas'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));
    expect(find.byType(ListeningStatisticsScreen), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('TidalStudio uses dark fallback avatar and pluralized count', (
    tester,
  ) async {
    for (final (count, expected) in const [
      (0, '0 artistas favoritos'),
      (1, '1 artista favorito'),
      (2, '2 artistas favoritos'),
    ]) {
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            userProfileProvider.overrideWith(
              () => _FakeProfile(const UserProfile()),
            ),
            libraryCollectionsProvider.overrideWith(
              () => _FakeCollections(count),
            ),
          ],
          child: MaterialApp(
            theme: AppThemeStyle.tidal.musicTheme!.build(useSystemFont: false),
            home: const TidalStudio(openStore: null),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text(expected), findsOneWidget);
      final avatar = tester.widget<ProfileAvatar>(find.byType(ProfileAvatar));
      expect(avatar.backgroundColor, const Color(0xff2e2e30));
      expect(avatar.foregroundColor, Colors.white);
      expect(avatar.emptyIcon, CupertinoIcons.person);
      await tester.pumpWidget(const SizedBox());
    }
    expect(tester.takeException(), isNull);
  });

  testWidgets('TidalSettings handles back button, inset, and theme switch', (
    tester,
  ) async {
    final tidalTheme = AppThemeStyle.tidal.musicTheme!.build(
      useSystemFont: false,
    );
    await tester.pumpWidget(
      MaterialApp(theme: tidalTheme, home: const TidalSettings()),
    );
    expect(find.byIcon(Icons.arrow_back), findsNothing);
    expect(tester.getTopLeft(find.text('Configurações')).dx, greaterThan(0));

    final theme = ValueNotifier<ThemeData>(tidalTheme);
    addTearDown(theme.dispose);
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          initialSettingsProvider.overrideWithValue(const AppSettings()),
          settingsProvider.overrideWith(
            () => FixedSettingsNotifier(const AppSettings()),
          ),
          userProfileProvider.overrideWith(
            () => _FakeProfile(const UserProfile()),
          ),
        ],
        child: ValueListenableBuilder<ThemeData>(
          valueListenable: theme,
          builder: (_, current, _) => MaterialApp(
            theme: current,
            localizationsDelegates: AppLocalizations.localizationsDelegates,
            supportedLocales: AppLocalizations.supportedLocales,
            home: Builder(
              builder: (context) => TextButton(
                onPressed: () => Navigator.of(context).push(
                  MaterialPageRoute<void>(
                    builder: (_) => const TidalSettings(),
                  ),
                ),
                child: const Text('Open'),
              ),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.text('Open'));
    await tester.pumpAndSettle();
    expect(find.byIcon(Icons.arrow_back), findsOneWidget);
    expect(find.byType(SettingsTab), findsNothing);

    theme.value = AppTheme.dark();
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 200));
    expect(find.byType(SettingsTab), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
