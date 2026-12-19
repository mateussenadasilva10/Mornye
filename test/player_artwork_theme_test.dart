import 'dart:async';
import 'dart:io';

import 'package:audio_service/audio_service.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mornye/l10n/app_localizations.dart';
import 'package:mornye/models/track.dart';
import 'package:mornye/models/theme_settings.dart';
import 'package:mornye/providers/library_collections_provider.dart';
import 'package:mornye/providers/music_player_provider.dart';
import 'package:mornye/providers/runtime_profile_provider.dart';
import 'package:mornye/providers/settings_provider.dart';
import 'package:mornye/providers/system_volume_provider.dart';
import 'package:mornye/screens/now_playing_screen.dart';
import 'package:mornye/theme/app_theme.dart';
import 'package:mornye/theme/mornye_theme.dart';
import 'package:mornye/theme/music_theme.dart';
import 'package:mornye/theme/player_artwork_theme.dart';
import 'package:mornye/widgets/cached_cover_image.dart';
import 'package:mornye/widgets/desktop/desktop_downloads_button.dart';
import 'package:mornye/widgets/desktop/desktop_player_bar.dart';
import 'package:mornye/widgets/expressive_playback_transport.dart';
import 'package:mornye/widgets/mini_player.dart';
import 'package:mornye/widgets/player_kinds/player_kind_state.dart';
import 'package:mornye/widgets/player_kinds/player_kind_widgets.dart';
import 'package:mornye/widgets/player_kinds/player_transcript.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Hands out cover schemes without decoding images: [cached] answers a peek
/// at once, and any other cover waits until the test calls [complete].
class _FakePalette extends PlayerArtworkPalette {
  final cached = <String, ColorScheme>{};
  final requests = <String>[];
  final _pending = <String, Completer<ColorScheme?>>{};

  @override
  ColorScheme? peek(String source, Brightness brightness) => cached[source];

  @override
  Future<ColorScheme?> resolve(String source, Brightness brightness) {
    requests.add(source);
    final scheme = cached[source];
    if (scheme != null) return Future.value(scheme);
    return _pending.putIfAbsent(source, Completer.new).future;
  }

  void complete(String source, ColorScheme? scheme) {
    if (scheme != null) cached[source] = scheme;
    _pending.remove(source)!.complete(scheme);
  }
}

class _Controller implements MusicPlayerController {
  final calls = <String>[];
  @override
  Future<void> skipBack() async => calls.add('back');
  @override
  Future<void> skipForward() async => calls.add('forward');
  @override
  Future<void> togglePlayPause(bool playing) async => calls.add('toggle');
  @override
  Future<void> next() async => calls.add('next');
  @override
  Future<void> previous() async => calls.add('previous');
  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _Collections extends LibraryCollectionsNotifier {
  @override
  LibraryCollectionsState build() => LibraryCollectionsState(isLoaded: true);
}

// Match the native absolute paths returned when a MediaItem URI is decoded.
final _coverA = Platform.isWindows ? r'C:\covers\a.jpg' : '/covers/a.jpg';
final _coverB = Platform.isWindows ? r'C:\covers\b.jpg' : '/covers/b.jpg';

ColorScheme _seeded(Color seed, [Brightness brightness = Brightness.light]) =>
    ColorScheme.fromSeed(seedColor: seed, brightness: brightness);

void main() {
  late _FakePalette palette;

  setUp(() {
    SharedPreferences.setMockInitialValues({});
    palette = _FakePalette();
    PlayerArtworkTheme.debugPalette = palette;
  });

  tearDown(() => PlayerArtworkTheme.debugPalette = null);

  test('palette sources follow the artwork forms the player shows', () {
    expect(
      coverImageSource('https://example.test/a.jpg'),
      'https://example.test/a.jpg',
    );
    expect(coverImageSource(Uri.file(_coverA).toString()), _coverA);
    expect(coverImageSource(_coverA), _coverA);
    expect(coverImageSource('content://media/cover'), isNull);
    expect(coverImageSource('network://connection/cover.jpg'), isNull);
    expect(
      coverImageSource('file://host/covers/a.jpg'),
      Platform.isWindows ? r'\\host\covers\a.jpg' : null,
    );
    expect(coverImageSource('covers/a.jpg'), isNull);
    expect(coverImageSource(null), isNull);
  });

  group('PlayerArtworkTheme', () {
    const probe = Key('probe');
    final red = _seeded(Colors.red);
    final green = _seeded(Colors.green);

    ColorScheme shown(WidgetTester tester) =>
        Theme.of(tester.element(find.byKey(probe))).colorScheme;

    Widget host(
      String? artUri,
      ThemeData theme, {
      bool reduceMotion = false,
      bool fadesSurfaceOnly = false,
      bool hidden = false,
      Widget child = const SizedBox(key: probe),
    }) => MaterialApp(
      theme: theme,
      builder: (context, child) => MediaQuery(
        data: MediaQuery.of(context).copyWith(disableAnimations: reduceMotion),
        child: child!,
      ),
      home: TickerMode(
        enabled: !hidden,
        child: PlayerArtworkTheme(
          artUri: artUri,
          fadesSurfaceOnly: fadesSurfaceOnly,
          child: child,
        ),
      ),
    );

    testWidgets('shows a cached cover scheme from the first frame', (
      tester,
    ) async {
      palette.cached[_coverA] = red;
      await tester.pumpWidget(host(_coverA, AppTheme.light()));
      expect(shown(tester), red);
      expect(palette.requests, [_coverA]);
    });

    testWidgets('a static row theme ignores tab visibility changes', (
      tester,
    ) async {
      final visible = ValueNotifier(true);
      addTearDown(visible.dispose);
      palette.cached[_coverA] = red;
      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.light(),
          home: ValueListenableBuilder<bool>(
            valueListenable: visible,
            builder: (context, value, child) =>
                TickerMode(enabled: value, child: child!),
            child: PlayerArtworkTheme(
              artUri: _coverA,
              animates: false,
              child: const SizedBox(key: probe),
            ),
          ),
        ),
      );
      await tester.pump();
      final theme = find
          .ancestor(of: find.byKey(probe), matching: find.byType(Theme))
          .first;
      final initial = tester.widget(theme);
      for (final value in [false, true]) {
        visible.value = value;
        await tester.pump();
        expect(tester.widget(theme), same(initial));
        expect(shown(tester), red);
      }
    });

    testWidgets('keeps the previous scheme until the next cover resolves, '
        'then moves every role at once', (tester) async {
      final theme = AppTheme.light();
      palette.cached[_coverA] = red;
      await tester.pumpWidget(host(_coverA, theme));
      await tester.pumpWidget(host(_coverB, theme));
      await tester.pump(const Duration(seconds: 1));
      expect(shown(tester), red);

      palette.complete(_coverB, green);
      await tester.pump();
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 40));
      final midway = shown(tester);
      for (final (from, to, now) in [
        (red.primary, green.primary, midway.primary),
        (red.surface, green.surface, midway.surface),
        (
          red.secondaryContainer,
          green.secondaryContainer,
          midway.secondaryContainer,
        ),
      ]) {
        expect(now, isNot(from));
        expect(now, isNot(to));
      }

      await tester.pumpAndSettle();
      expect(shown(tester), green);
      expect(palette.requests, [_coverA, _coverB]);
    });

    testWidgets('makes no animation while it only follows the app scheme, '
        'then moves to a cover', (tester) async {
      Listenable animation() => tester
          .widget<AnimatedBuilder>(
            find
                .descendant(
                  of: find.byType(PlayerArtworkTheme),
                  matching: find.byType(AnimatedBuilder),
                )
                .first,
          )
          .listenable;

      final theme = AppTheme.light();
      await tester.pumpWidget(host(null, theme));
      final element = tester.element(find.byKey(probe));
      expect(shown(tester), theme.colorScheme);
      expect(animation(), kAlwaysCompleteAnimation);

      palette.cached[_coverA] = red;
      await tester.pumpWidget(host(_coverA, theme));
      expect(animation(), isA<AnimationController>());
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 40));
      expect(shown(tester).primary, isNot(theme.colorScheme.primary));
      expect(shown(tester).primary, isNot(red.primary));
      await tester.pumpAndSettle();
      expect(shown(tester), red);
      expect(tester.element(find.byKey(probe)), same(element));
    });

    testWidgets('returns to the app scheme without readable artwork', (
      tester,
    ) async {
      final theme = AppTheme.light();
      palette.cached[_coverA] = red;
      await tester.pumpWidget(host(_coverA, theme));
      await tester.pumpWidget(host(null, theme));
      await tester.pumpAndSettle();
      expect(shown(tester), theme.colorScheme);

      await tester.pumpWidget(host(_coverA, theme));
      await tester.pumpAndSettle();
      expect(shown(tester), red);
      // A cover that cannot be decoded resolves to null.
      await tester.pumpWidget(host(_coverB, theme));
      palette.complete(_coverB, null);
      await tester.pumpAndSettle();
      expect(shown(tester), theme.colorScheme);
    });

    testWidgets('a cover that changed while hidden swaps as the scope shows', (
      tester,
    ) async {
      final theme = AppTheme.light();
      palette.cached[_coverA] = red;
      palette.cached[_coverB] = green;
      await tester.pumpWidget(host(_coverA, theme));
      await tester.pumpWidget(host(_coverA, theme, hidden: true));
      // A paused consumer hands over the next cover in the frame it shows.
      await tester.pumpWidget(host(_coverB, theme));
      expect(shown(tester), green);
      expect(tester.hasRunningAnimations, isFalse);

      await tester.pumpWidget(host(_coverA, theme));
      await tester.pump(const Duration(milliseconds: 40));
      expect(shown(tester).primary, isNot(green.primary));
      expect(shown(tester).primary, isNot(red.primary));
      await tester.pumpAndSettle();
      expect(shown(tester), red);
    });

    testWidgets('a scheme that resolves while hidden swaps in one step', (
      tester,
    ) async {
      final theme = AppTheme.light();
      palette.cached[_coverA] = red;
      await tester.pumpWidget(host(_coverA, theme));
      await tester.pumpWidget(host(_coverB, theme, hidden: true));
      palette.complete(_coverB, green);
      await tester.pump();
      await tester.pump();
      expect(shown(tester), green);
      expect(tester.hasRunningAnimations, isFalse);
    });

    testWidgets('reduced motion swaps the scheme in one step', (tester) async {
      final theme = AppTheme.light();
      palette.cached[_coverA] = red;
      await tester.pumpWidget(host(_coverA, theme, reduceMotion: true));
      await tester.pumpWidget(host(_coverB, theme, reduceMotion: true));
      palette.complete(_coverB, green);
      await tester.pump();
      await tester.pump();
      expect(shown(tester), green);
    });

    group('moving only the page background', () {
      var builds = 0;
      // Builds whenever the scheme it reads changes.
      final page = PlayerArtworkSurface(
        surface: Colors.pink,
        child: Builder(
          builder: (context) {
            builds++;
            Theme.of(context);
            return const SizedBox(key: probe);
          },
        ),
      );
      Color background(WidgetTester tester) => tester
          .widget<ColoredBox>(
            find.descendant(
              of: find.byType(PlayerArtworkSurface),
              matching: find.byType(ColoredBox),
            ),
          )
          .color;

      setUp(() => builds = 0);

      testWidgets(
        'the blur can blend directly only over an opaque surface throughout a skip',
        (tester) async {
          final theme = AppTheme.light();
          palette.cached[_coverA] = red;
          palette.cached[_coverB] = green.copyWith(
            surface: green.surface.withValues(alpha: 0.5),
          );
          bool opaque() => PlayerArtworkSurface.staysOpaque(
            tester.element(find.byKey(probe)),
            Colors.black,
          );
          Future<void> show(String cover) => tester.pumpWidget(
            host(cover, theme, fadesSurfaceOnly: true, child: page),
          );
          await show(_coverA);
          expect(opaque(), isTrue);
          await show(_coverB);
          expect(background(tester).a, 1);
          expect(opaque(), isFalse);
          await tester.pump(const Duration(milliseconds: 40));
          expect(background(tester).a, lessThan(1));
          await show(_coverA);
          expect(opaque(), isFalse);
          await tester.pumpAndSettle();
          expect(opaque(), isTrue);
        },
      );

      testWidgets('swaps the scheme in one step while the background moves', (
        tester,
      ) async {
        final theme = AppTheme.light();
        palette.cached[_coverA] = red;
        await tester.pumpWidget(
          host(_coverA, theme, fadesSurfaceOnly: true, child: page),
        );
        expect(shown(tester), red);
        expect(background(tester), red.surface);

        await tester.pumpWidget(
          host(_coverB, theme, fadesSurfaceOnly: true, child: page),
        );
        palette.complete(_coverB, green);
        await tester.pump();
        final before = builds;
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 40));
        expect(shown(tester), green);
        final midway = background(tester);
        expect(midway, isNot(red.surface));
        expect(midway, isNot(green.surface));
        for (var i = 0; i < 10; i++) {
          await tester.pump(const Duration(milliseconds: 16));
        }
        await tester.pumpAndSettle();
        // The page under the theme built only for the swap itself.
        expect(builds - before, lessThanOrEqualTo(1));
        expect(background(tester), green.surface);
      });

      testWidgets('a skip partway through starts from the colour on screen', (
        tester,
      ) async {
        final theme = AppTheme.light();
        palette.cached[_coverA] = red;
        palette.cached[_coverB] = green;
        await tester.pumpWidget(
          host(_coverA, theme, fadesSurfaceOnly: true, child: page),
        );
        await tester.pumpWidget(
          host(_coverB, theme, fadesSurfaceOnly: true, child: page),
        );
        await tester.pump(const Duration(milliseconds: 40));
        final midway = background(tester);
        expect(midway, isNot(green.surface));

        await tester.pumpWidget(
          host(_coverA, theme, fadesSurfaceOnly: true, child: page),
        );
        expect(shown(tester), red);
        expect(background(tester), midway);
        await tester.pumpAndSettle();
        expect(background(tester), red.surface);
      });

      testWidgets('reduced motion swaps the background with the scheme', (
        tester,
      ) async {
        final theme = AppTheme.light();
        palette.cached[_coverA] = red;
        palette.cached[_coverB] = green;
        await tester.pumpWidget(
          host(
            _coverA,
            theme,
            reduceMotion: true,
            fadesSurfaceOnly: true,
            child: page,
          ),
        );
        await tester.pumpWidget(
          host(
            _coverB,
            theme,
            reduceMotion: true,
            fadesSurfaceOnly: true,
            child: page,
          ),
        );
        expect(shown(tester), green);
        expect(background(tester), green.surface);
      });

      testWidgets('outside it the background is the given surface', (
        tester,
      ) async {
        palette.cached[_coverA] = red;
        await tester.pumpWidget(host(_coverA, AppTheme.light(), child: page));
        expect(background(tester), Colors.pink);
      });

      testWidgets('a whole-scheme scope inside it paints its own background', (
        tester,
      ) async {
        palette.cached[_coverA] = red;
        palette.cached[_coverB] = green;
        await tester.pumpWidget(
          host(
            _coverA,
            AppTheme.light(),
            fadesSurfaceOnly: true,
            child: PlayerArtworkTheme(artUri: _coverB, child: page),
          ),
        );
        await tester.pumpAndSettle();
        expect(background(tester), Colors.pink);
      });
    });

    testWidgets(
      'a local artwork scheme preserves music style and TIDAL black',
      (tester) async {
        palette.cached[_coverA] = _seeded(Colors.orange, Brightness.dark);
        for (final style in [
          AppThemeStyle.spotify,
          AppThemeStyle.tidal,
          AppThemeStyle.deezer,
        ]) {
          final theme = style.musicTheme!.build(useSystemFont: false);
          await tester.pumpWidget(host(_coverA, theme));
          await tester.pumpAndSettle();
          final local = Theme.of(tester.element(find.byKey(probe)));
          expect(local.extension<MusicTheme>()?.style, style);
          if (style == AppThemeStyle.tidal) {
            expect(local.colorScheme.surface, Colors.black);
          }
        }
      },
    );

    testWidgets('AMOLED keeps the page background pure black', (tester) async {
      final amoled = _seeded(
        Colors.purple,
        Brightness.dark,
      ).copyWith(surface: Colors.black, surfaceContainerLowest: Colors.black);
      final cover = _seeded(Colors.orange, Brightness.dark);
      palette.cached[_coverA] = cover;
      await tester.pumpWidget(
        host(_coverA, AppTheme.dark(dynamicScheme: amoled, isAmoled: true)),
      );
      final theme = Theme.of(tester.element(find.byKey(probe)));
      expect(theme.colorScheme.surface, Colors.black);
      expect(theme.colorScheme.surfaceContainerLowest, Colors.black);
      expect(theme.scaffoldBackgroundColor, Colors.black);
      expect(theme.colorScheme.primary, cover.primary);
      expect(theme.colorScheme.surfaceContainer, cover.surfaceContainer);
    });
  });

  group('player surfaces', () {
    final track = MediaItem(
      id: 'song',
      title: 'Song',
      artist: 'Artist',
      duration: const Duration(minutes: 3),
      artUri: Uri.file(_coverA),
    );
    final cover = _seeded(Colors.teal);

    /// The fill the Material desktop player bar paints behind its controls.
    Color barFill(WidgetTester tester) => tester
        .widget<ColoredBox>(
          find
              .descendant(
                of: find
                    .descendant(
                      of: find.byType(DesktopPlayerBar),
                      matching: find.byType(PlayerArtworkSurface),
                    )
                    .first,
                matching: find.byType(ColoredBox),
              )
              .first,
        )
        .color;

    Widget app(
      Widget home, {
      required bool mornye,
      MusicTheme? music,
      Stream<MediaItem?>? items,
      _Controller? player,
      bool chapters = false,
    }) => ProviderScope(
      overrides: [
        currentMediaItemProvider.overrideWithBuild(
          (ref, notifier) => items ?? Stream.value(track),
        ),
        playbackStateProvider.overrideWith(
          (ref) => Stream.value(PlaybackState()),
        ),
        musicPlayerControllerProvider.overrideWithValue(
          player ?? _Controller(),
        ),
        if (chapters)
          playerChaptersProvider.overrideWithValue(const [
            MediaChapter(title: 'Primeiro capítulo', start: Duration.zero),
            MediaChapter(
              title: 'Segundo capítulo',
              start: Duration(minutes: 4),
            ),
          ]),
        mornyeLiquidGlassProvider.overrideWithValue(false),
        backdropBlurEnabledProvider.overrideWithValue(false),
        systemVolumeProvider.overrideWith((ref) => Stream.value(0.5)),
        systemVolumeWriterProvider.overrideWithValue((value) async {}),
        playerCollectionTrackProvider.overrideWith(
          (ref, item) async => Track(
            id: item.id,
            name: item.title,
            artistName: item.artist ?? '',
            albumName: item.album ?? '',
            duration: item.duration?.inSeconds ?? 0,
            source: 'local',
          ),
        ),
        libraryCollectionsProvider.overrideWith(_Collections.new),
        playQueueProvider.overrideWith((ref) => Stream.value(const [])),
      ],
      child: MaterialApp(
        theme:
            music?.build(useSystemFont: false) ??
            (mornye ? MornyeTheme.build(Brightness.light) : AppTheme.light()),
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: home,
      ),
    );

    testWidgets('the Material player bar takes the cover scheme', (
      tester,
    ) async {
      palette.cached[_coverA] = cover;
      await tester.pumpWidget(
        app(
          const Scaffold(bottomNavigationBar: DesktopPlayerBar()),
          mornye: false,
        ),
      );
      await tester.pumpAndSettle();

      final bar = find.byType(DesktopPlayerBar);
      // Resting chrome keeps its container tier, now from the cover.
      expect(barFill(tester), cover.surfaceContainer);
      expect(Theme.of(tester.element(find.text('Song'))).colorScheme, cover);
      final transport = tester.widget<ExpressivePlaybackTransport>(
        find.descendant(
          of: bar,
          matching: find.byType(ExpressivePlaybackTransport),
        ),
      );
      expect(transport.colorScheme, cover);
      expect(transport.dense, isTrue);
      // Downloads are app chrome hosted in the bar.
      expect(
        Theme.of(
          tester.element(find.byType(DesktopDownloadsButton)),
        ).colorScheme,
        AppTheme.light().colorScheme,
      );
    });

    testWidgets('a song change swaps the Material player bar scheme at once '
        'and fades only its fill', (tester) async {
      final items = StreamController<MediaItem?>.broadcast();
      addTearDown(items.close);
      final red = _seeded(Colors.red);
      palette.cached[_coverA] = cover;
      palette.cached[_coverB] = red;
      await tester.pumpWidget(
        app(
          const Scaffold(bottomNavigationBar: DesktopPlayerBar()),
          mornye: false,
          items: items.stream,
        ),
      );
      items.add(track);
      await tester.pumpAndSettle();
      // The transport stays put while the title crossfades.
      ColorScheme scheme() => Theme.of(
        tester.element(find.byType(ExpressivePlaybackTransport)),
      ).colorScheme;
      expect(scheme(), cover);
      expect(barFill(tester), cover.surfaceContainer);

      items.add(track.copyWith(id: 'b', artUri: Uri.file(_coverB)));
      await tester.pump();
      await tester.pump();
      expect(scheme(), red);
      await tester.pump(const Duration(milliseconds: 48));
      expect(scheme(), red);
      final moving = barFill(tester);
      expect(moving, isNot(cover.surfaceContainer));
      expect(moving, isNot(red.surfaceContainer));
      await tester.pumpAndSettle();
      expect(barFill(tester), red.surfaceContainer);
    });

    testWidgets('the Material mini player takes the cover scheme', (
      tester,
    ) async {
      palette.cached[_coverA] = cover;
      await tester.pumpWidget(
        app(const Scaffold(bottomNavigationBar: MiniPlayer()), mornye: false),
      );
      await tester.pumpAndSettle();
      expect(Theme.of(tester.element(find.text('Song'))).colorScheme, cover);
    });

    for (final fadesSurfaceOnly in [false, true]) {
      testWidgets('the Material mini player uses the shell scope for its cover '
          '(${fadesSurfaceOnly ? 'surface only' : 'whole scheme'})', (
        tester,
      ) async {
        palette.cached[_coverA] = cover;
        await tester.pumpWidget(
          app(
            Scaffold(
              bottomNavigationBar: PlayerArtworkTheme(
                artUri: track.artUri.toString(),
                fadesSurfaceOnly: fadesSurfaceOnly,
                child: const MiniPlayer(),
              ),
            ),
            mornye: false,
          ),
        );
        await tester.pumpAndSettle();
        expect(find.byType(PlayerArtworkTheme), findsOneWidget);
        expect(palette.requests, [_coverA]);
        expect(Theme.of(tester.element(find.text('Song'))).colorScheme, cover);
      });
    }

    testWidgets('the Material mini player keeps its own scope under another '
        'cover', (tester) async {
      palette.cached[_coverA] = cover;
      palette.cached[_coverB] = _seeded(Colors.purple);
      await tester.pumpWidget(
        app(
          Scaffold(
            bottomNavigationBar: PlayerArtworkTheme(
              artUri: _coverB,
              child: const MiniPlayer(),
            ),
          ),
          mornye: false,
        ),
      );
      await tester.pumpAndSettle();
      expect(find.byType(PlayerArtworkTheme), findsNWidgets(2));
      expect(Theme.of(tester.element(find.text('Song'))).colorScheme, cover);
    });

    testWidgets('under the shell scope the mini player moves with the bar '
        'on every frame of a skip', (tester) async {
      final items = StreamController<MediaItem?>.broadcast();
      addTearDown(items.close);
      final red = _seeded(Colors.red);
      palette.cached[_coverA] = cover;
      palette.cached[_coverB] = red;
      const probe = Key('bar');
      await tester.pumpWidget(
        app(
          Scaffold(
            bottomNavigationBar: Consumer(
              builder: (context, ref, child) => PlayerArtworkTheme(
                artUri: ref.watch(
                  currentMediaItemProvider.select(
                    (item) => item.value?.artUri?.toString(),
                  ),
                ),
                child: child!,
              ),
              child: const Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  MiniPlayer(),
                  SizedBox(key: probe, height: 1),
                ],
              ),
            ),
          ),
          mornye: false,
          items: items.stream,
        ),
      );
      items.add(track);
      await tester.pumpAndSettle();
      expect(find.byType(PlayerArtworkTheme), findsOneWidget);

      ColorScheme bar() =>
          Theme.of(tester.element(find.byKey(probe))).colorScheme;
      ColorScheme mini() => Theme.of(
        tester.element(
          find
              .descendant(
                of: find.byType(MiniPlayer),
                matching: find.byType(InkWell),
              )
              .first,
        ),
      ).colorScheme;
      expect(mini(), cover);

      for (final (next, target) in [
        (track.copyWith(id: 'b', artUri: Uri.file(_coverB)), red),
        (MediaItem(id: 'none', title: 'Plain'), AppTheme.light().colorScheme),
      ]) {
        items.add(next);
        await tester.pump();
        var moving = 0;
        for (var i = 0; i < 40; i++) {
          await tester.pump(const Duration(milliseconds: 8));
          if (bar() != target) moving++;
          expect(mini(), bar());
        }
        expect(moving, greaterThan(2));
        expect(mini(), target);
      }
    });

    for (final style in [
      AppThemeStyle.spotify,
      AppThemeStyle.tidal,
      AppThemeStyle.deezer,
    ]) {
      for (final kind in [MediaKind.song, MediaKind.episode, MediaKind.book]) {
        testWidgets('$style adaptive player, gestures and rotation for $kind', (
          tester,
        ) async {
          tester.view.devicePixelRatio = 1;
          addTearDown(tester.view.reset);
          tester.view.physicalSize = const Size(844, 390);
          final player = _Controller();
          final item = MediaItem(
            id: 'test-${kind.name}',
            title: 'Uma história longa ' * 8,
            artist: 'Um artista ' * 6,
            duration: const Duration(hours: 2, minutes: 5, seconds: 17),
            extras: {'kind': kind.name, 'collectionId': 'series'},
          );
          await tester.pumpWidget(
            app(
              const NowPlayingScreen(),
              mornye: false,
              music: style.musicTheme,
              items: Stream.value(item),
              player: player,
              chapters: kind.isSpoken,
            ),
          );
          await tester.pump();
          await tester.pump(const Duration(seconds: 1));
          final play = find.byKey(const ValueKey('music-play-pause'));
          final text = find.byKey(const ValueKey('music-lyrics-toggle'));
          expect(
            find.byKey(ValueKey('music-wide-${style.name}')),
            findsOneWidget,
          );
          expect(tester.getCenter(play).dx, greaterThan(422));
          expect(find.byType(ExpressivePlaybackTransport), findsNothing);
          await tester.ensureVisible(play);
          await tester.pump();
          await tester.tap(play);
          expect(player.calls, ['toggle']);
          if (kind.isSpoken) {
            expect(
              find.byKey(const ValueKey('player-chapter-line')),
              findsOneWidget,
            );
            expect(
              find.byKey(const ValueKey('player-speed-chip')),
              findsOneWidget,
            );
            expect(
              find.byKey(const ValueKey('player-sleep-button')),
              findsOneWidget,
            );
            expect(find.text('2:05:17'), findsOneWidget);
            expect(
              find.byIcon(Icons.bookmark_add_outlined),
              kind == MediaKind.book ? findsOneWidget : findsNothing,
            );
            for (final skip in [
              find.byType(SkipSecondsIcon).first,
              find.byType(SkipSecondsIcon).last,
            ]) {
              await tester.tap(skip);
            }
            expect(player.calls, ['toggle', 'back', 'forward']);
          }
          await tester.ensureVisible(text);
          await tester.pump();
          await tester.tap(text);
          await tester.pump();
          if (kind.isSpoken) {
            expect(find.byType(PlayerTranscript), findsOneWidget);
          }
          tester.view.physicalSize = const Size(320, 640);
          await tester.pump();
          if (kind.isSpoken) {
            expect(
              find.byKey(ValueKey('music-portrait-${style.name}')),
              findsOneWidget,
            );
            expect(find.byType(PlayerTranscript), findsOneWidget);
          }
          tester.view.physicalSize = const Size(568, 320);
          await tester.pump();
          await tester.ensureVisible(text);
          await tester.pump();
          await tester.tap(text);
          await tester.pump();
          expect(find.byType(PlayerTranscript), findsNothing);
          expect(play, findsOneWidget);
          expect(tester.takeException(), isNull);
        });
      }
      testWidgets(
        '$style spoken mini player skips back without adding music favorites',
        (tester) async {
          tester.view.devicePixelRatio = 1;
          tester.view.physicalSize = const Size(320, 640);
          addTearDown(tester.view.reset);
          final player = _Controller();
          await tester.pumpWidget(
            app(
              const Scaffold(bottomNavigationBar: MiniPlayer()),
              mornye: false,
              music: style.musicTheme,
              player: player,
              items: Stream.value(
                const MediaItem(
                  id: 'episode',
                  title: 'Podcast',
                  artist: 'Radio',
                  extras: {'kind': 'episode'},
                ),
              ),
            ),
          );
          await tester.pumpAndSettle();
          await tester.tap(find.byType(SkipSecondsIcon));
          await tester.tap(find.byKey(const ValueKey('music-mini-toggle')));
          expect(player.calls, ['back', 'toggle']);
          expect(find.byIcon(Icons.favorite_border), findsNothing);
          expect(tester.takeException(), isNull);
        },
      );
      testWidgets('$style book controls fit large text on a short phone', (
        tester,
      ) async {
        tester.view.devicePixelRatio = 1;
        tester.view.physicalSize = const Size(568, 320);
        addTearDown(tester.view.reset);
        await tester.pumpWidget(
          app(
            Builder(
              builder: (context) => MediaQuery(
                data: MediaQuery.of(
                  context,
                ).copyWith(textScaler: TextScaler.linear(1.8)),
                child: const NowPlayingScreen(),
              ),
            ),
            mornye: false,
            music: style.musicTheme,
            items: Stream.value(
              const MediaItem(
                id: 'part',
                title: 'Narrativa',
                artist: 'Autor',
                duration: Duration(hours: 12),
                extras: {'kind': 'book'},
              ),
            ),
            chapters: true,
          ),
        );
        await tester.pump();
        await tester.pump(const Duration(seconds: 1));
        expect(find.byKey(const ValueKey('player-speed-chip')), findsOneWidget);
      });
      testWidgets('$style mini player and portrait controls', (tester) async {
        tester.view.physicalSize = const Size(390, 844);
        tester.view.devicePixelRatio = 1;
        addTearDown(tester.view.reset);
        final music = style.musicTheme!;
        palette.cached[_coverA] = _seeded(Colors.orange, Brightness.dark);
        await tester.pumpWidget(
          app(
            const Scaffold(bottomNavigationBar: MiniPlayer()),
            mornye: false,
            music: music,
          ),
        );
        await tester.pumpAndSettle();
        expect(find.byKey(const ValueKey('music-mini-toggle')), findsOneWidget);
        expect(find.byType(ExpressivePlaybackTransport), findsNothing);
        expect(find.text('Song'), findsOneWidget);
        await tester.pumpWidget(
          app(const NowPlayingScreen(), mornye: false, music: music),
        );
        ProviderScope.containerOf(
          tester.element(find.byType(NowPlayingScreen)),
        ).read(settingsProvider.notifier).setPlayerCoverStyle('default');
        await tester.pump();
        await tester.pump(const Duration(seconds: 1));
        expect(
          find.byKey(const ValueKey('music-player-backdrop')),
          findsOneWidget,
        );
        expect(find.byKey(const ValueKey('music-play-pause')), findsOneWidget);
        if (style == AppThemeStyle.spotify) {
          expect(find.text('Prévia da letra'), findsOneWidget);
          expect(find.byIcon(Icons.timer_outlined), findsOneWidget);
          tester.view.physicalSize = const Size(320, 640);
          await tester.pump();
          expect(tester.takeException(), isNull);
          await tester.ensureVisible(
            find.byKey(const ValueKey('music-lyrics-toggle')),
          );
          await tester.pump();
        }
        expect(
          find.byKey(const ValueKey('music-lyrics-toggle')),
          findsOneWidget,
        );
        expect(find.byType(ExpressivePlaybackTransport), findsNothing);
        expect(tester.takeException(), isNull);
      });
    }

    testWidgets('the Material full player takes the cover scheme', (
      tester,
    ) async {
      tester.view.physicalSize = const Size(1080, 1920);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(
            const MethodChannel('com.zarz.mornye/backend'),
            (_) async => null,
          );
      addTearDown(
        () => TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
            .setMockMethodCallHandler(
              const MethodChannel('com.zarz.mornye/backend'),
              null,
            ),
      );
      palette.cached[_coverA] = cover;
      await tester.pumpWidget(app(const NowPlayingScreen(), mornye: false));
      // The card, whose page shows the scheme's surface.
      ProviderScope.containerOf(
        tester.element(find.byType(NowPlayingScreen)),
      ).read(settingsProvider.notifier).setPlayerCoverStyle('default');
      await tester.pump();
      await tester.pump(const Duration(seconds: 1));

      final background = tester.widget<ColoredBox>(
        find
            .descendant(
              of: find.byType(PlayerArtworkSurface),
              matching: find.byType(ColoredBox),
            )
            .first,
      );
      expect(background.color, cover.surface);
      expect(Theme.of(tester.element(find.text('Song'))).colorScheme, cover);
    });

    for (final (name, home) in [
      ('player bar', const Scaffold(bottomNavigationBar: DesktopPlayerBar())),
      ('mini player', const Scaffold(bottomNavigationBar: MiniPlayer())),
    ]) {
      testWidgets('the Mornye $name keeps its own theme', (tester) async {
        palette.cached[_coverA] = cover;
        await tester.pumpWidget(app(home, mornye: true));
        await tester.pumpAndSettle();
        expect(find.byType(PlayerArtworkTheme), findsNothing);
        expect(palette.requests, isEmpty);
        expect(
          Theme.of(tester.element(find.text('Song'))).colorScheme,
          isNot(cover),
        );
      });
    }
  });
}
