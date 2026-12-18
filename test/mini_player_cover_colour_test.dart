import 'dart:async';
import 'dart:io';
import 'dart:ui' as ui;

import 'package:audio_service/audio_service.dart';
import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mornye/l10n/l10n.dart';
import 'package:mornye/models/settings.dart';
import 'package:mornye/providers/library_collections_provider.dart';
import 'package:mornye/models/track.dart';
import 'package:mornye/providers/music_player_provider.dart';
import 'package:mornye/providers/runtime_profile_provider.dart';
import 'package:mornye/providers/settings_provider.dart';
import 'package:mornye/theme/app_theme.dart';
import 'package:mornye/models/theme_settings.dart';
import 'package:mornye/theme/music_theme.dart';
import 'package:mornye/widgets/deezer_player.dart';
import 'package:mornye/widgets/spotify_player.dart';
import 'package:mornye/theme/cover_palette.dart';
import 'package:mornye/theme/mornye_theme.dart';
import 'package:mornye/theme/player_artwork_theme.dart';
import 'package:mornye/widgets/cached_cover_image.dart';
import 'package:mornye/widgets/mini_player.dart';
import 'package:mornye/widgets/material_player_backdrop.dart';
import 'package:mornye/widgets/mornye_player_background.dart';
import 'package:mornye/widgets/player_artwork.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'support/fixed_settings.dart';
import 'support/player_surface.dart';

class _Collections extends LibraryCollectionsNotifier {
  @override
  LibraryCollectionsState build() => LibraryCollectionsState(isLoaded: true);
}

class _StaticPalette extends PlayerArtworkPalette {
  @override
  ColorScheme peek(String source, Brightness brightness) =>
      ColorScheme.fromSeed(seedColor: Colors.teal, brightness: brightness);

  @override
  Future<ColorScheme?> resolve(String source, Brightness brightness) async =>
      peek(source, brightness);
}

Widget _player(
  Stream<MediaItem?> items, {
  ValueListenable<bool>? shown,
  bool mornye = true,
  bool deezer = false,
  bool spotify = false,
  String coverStyle = 'default',
}) => ProviderScope(
  overrides: [
    currentMediaItemProvider.overrideWithBuild((ref, notifier) => items),
    if (deezer) ...[
      libraryCollectionsProvider.overrideWith(_Collections.new),
      playerCollectionTrackProvider.overrideWith(
        (ref, item) async => Track(
          id: item.id,
          name: item.title,
          artistName: '',
          albumName: '',
          duration: 60,
          source: 'local',
        ),
      ),
    ],
    playbackStateProvider.overrideWith((ref) => const Stream.empty()),
    mornyeLiquidGlassProvider.overrideWithValue(false),
    backdropBlurEnabledProvider.overrideWithValue(false),
    settingsProvider.overrideWith(
      () => FixedSettingsNotifier(AppSettings(playerCoverStyle: coverStyle)),
    ),
  ],
  child: MaterialApp(
    theme: spotify
        ? AppThemeStyle.spotify.musicTheme!.build(useSystemFont: false)
        : deezer
        ? AppThemeStyle.deezer.musicTheme!.build(useSystemFont: false)
        : mornye
        ? MornyeTheme.build(Brightness.dark)
        : AppTheme.light(),
    localizationsDelegates: AppLocalizations.localizationsDelegates,
    supportedLocales: AppLocalizations.supportedLocales,
    home: Scaffold(
      bottomNavigationBar: ValueListenableBuilder(
        valueListenable: shown ?? const AlwaysStoppedAnimation(true),
        builder: (context, shown, _) => shown
            ? const SizedBox(width: 360, child: MiniPlayer())
            : Consumer(
                builder: (context, ref, _) {
                  ref.watch(currentMediaItemProvider);
                  return const SizedBox.shrink();
                },
              ),
      ),
    ),
  ),
);

Future<File> _writeCover(WidgetTester tester, Color color) async {
  final directory = Directory.systemTemp.createTempSync('mini-cover-');
  addTearDown(() => directory.deleteSync(recursive: true));
  final cover = File.fromUri(directory.uri.resolve('cover.png'));
  await tester.runAsync(() async {
    final recorder = ui.PictureRecorder();
    Canvas(recorder).drawColor(color, BlendMode.src);
    final picture = recorder.endRecording();
    final image = await picture.toImage(32, 32);
    final bytes = await image.toByteData(format: ui.ImageByteFormat.png);
    image.dispose();
    picture.dispose();
    await cover.writeAsBytes(bytes!.buffer.asUint8List());
  });
  return cover;
}

Future<Object> _fullCoverKey(WidgetTester tester, MediaItem item) {
  final context = tester.element(find.byType(MiniPlayer));
  return coverImageProvider(
    item.artUri.toString(),
    cacheWidth: PlayerArtwork.transitionCacheWidth(context),
  )!.obtainKey(ImageConfiguration.empty);
}

/// Lets background work finish without starting any palette job.
Future<Color?> _settledColor(WidgetTester tester, File cover) async {
  for (var i = 0; i < 100; i++) {
    final color = CoverPalette.peekSourceColor(cover.path);
    if (color != null) return color;
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 20)),
    );
    await tester.pump();
  }
  return null;
}

void main() {
  setUp(() => SharedPreferences.setMockInitialValues({}));

  test('Spotify tints keep light controls readable across all hues', () {
    for (var hue = 0; hue < 360; hue += 5) {
      for (final saturation in [0.0, .5, 1.0]) {
        final source = HSLColor.fromAHSL(
          1,
          hue.toDouble(),
          saturation,
          .6,
        ).toColor();
        expect(
          1.05 / (spotifyCoverTint(source).computeLuminance() + .05),
          greaterThanOrEqualTo(4.5),
        );
      }
    }
  });
  testWidgets(
    'Spotify mini player follows artwork and resets when it disappears',
    (tester) async {
      final covers = [
        await _writeCover(tester, Colors.red),
        await _writeCover(tester, Colors.blue),
        null,
      ];
      final items = StreamController<MediaItem?>();
      addTearDown(items.close);
      await tester.pumpWidget(_player(items.stream, spotify: true));
      final colors = <Color?>{};
      for (final (index, file) in covers.indexed) {
        items.add(
          MediaItem(id: 'song$index', title: 'Song $index', artUri: file?.uri),
        );
        await tester.pump();
        await tester.pump();
        final source = file == null ? null : await _settledColor(tester, file);
        await tester.pump(const Duration(milliseconds: 300));
        final bar = tester.widget<Material>(
          find.byKey(const ValueKey('music-mini-surface')),
        );
        expect(bar.color, spotifyCoverTint(source));
        colors.add(bar.color);
        expect(tester.takeException(), isNull);
      }
      expect(colors, hasLength(3));
      await tester.pumpWidget(const SizedBox.shrink());
    },
  );

  test('Deezer keeps both controls and text readable', () {
    for (final cover in <Color?>[
      null,
      Colors.white,
      Colors.black,
      Colors.red,
      Colors.blue,
      Colors.yellow,
      Colors.purple,
      Colors.grey,
      Colors.green,
    ]) {
      final (:fill, :ink) = deezerColors(cover);
      final a = fill.computeLuminance() + .05, b = ink.computeLuminance() + .05;
      expect(a > b ? a / b : b / a, greaterThanOrEqualTo(4.5));
    }
  });
  testWidgets(
    'Deezer mini player follows real files and clears stale colours',
    (tester) async {
      final red = await _writeCover(tester, const Color(0xffc40000));
      final white = await _writeCover(tester, Colors.white);
      final items = StreamController<MediaItem?>();
      addTearDown(items.close);
      await tester.pumpWidget(_player(items.stream, deezer: true));
      for (final (i, file) in <File?>[red, white, null].indexed) {
        items.add(MediaItem(id: 'song$i', title: 'Song $i', artUri: file?.uri));
        await tester.pump();
        await tester.pump();
        final source = file == null ? null : await _settledColor(tester, file);
        if (file != null) expect(source, isNotNull);
        await tester.pump();
        final bar = tester.widget<Material>(
          find.byKey(const ValueKey('music-mini-surface')),
        );
        expect(bar.color, deezerColors(source).fill);
        if (i == 0) expect(bar.color!.r, greaterThan(bar.color!.b));
        if (i == 1) expect(bar.color!.computeLuminance(), greaterThan(.85));
        expect(tester.takeException(), isNull);
      }
      await tester.pumpWidget(const SizedBox.shrink());
    },
  );

  for (final coverStyle in ['default', 'fullscreen']) {
    testWidgets('Material $coverStyle prepares only the needed artwork '
        'before opening', (tester) async {
      PlayerArtworkTheme.debugPalette = _StaticPalette();
      addTearDown(() => PlayerArtworkTheme.debugPalette = null);
      tester.view.physicalSize = const Size(720, 1600);
      tester.view.devicePixelRatio = 2;
      addTearDown(tester.view.reset);
      final cover = await _writeCover(tester, Colors.teal);
      final item = MediaItem(
        id: 'track',
        title: 'Track',
        artUri: Uri.file(cover.path),
      );
      final miniKey = await coverImageProvider(
        item.artUri.toString(),
        cacheWidth: PlayerArtwork.miniCacheWidth,
      )!.obtainKey(ImageConfiguration.empty);
      final cache = PaintingBinding.instance.imageCache;
      await tester.pumpWidget(
        _player(Stream.value(item), mornye: false, coverStyle: coverStyle),
      );
      final key = await _fullCoverKey(tester, item);
      for (
        var i = 0;
        i < 100 &&
            (!cache.statusForKey(miniKey).keepAlive ||
                (coverStyle == 'fullscreen' &&
                    !cache.statusForKey(key).keepAlive));
        i++
      ) {
        await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 5)),
        );
        await tester.pump();
      }
      expect(cache.statusForKey(miniKey).keepAlive, isTrue);
      expect(cache.statusForKey(key).keepAlive, coverStyle == 'fullscreen');
      if (coverStyle == 'fullscreen') {
        await tester.pumpWidget(
          MaterialApp(
            home: MaterialPlayerBackdrop(
              mediaItem: item,
              colorScheme: AppTheme.light().colorScheme,
              showArtwork: true,
            ),
          ),
        );
        // Both the sharp cover (drawn above and inside its fade) and blur
        // render on the first player frame.
        expect(find.byType(ImageFiltered), findsNothing);
        expect(find.byIcon(Icons.music_note), findsNothing);
        expect(
          find.byWidgetPredicate(
            (widget) => widget is RawImage && widget.image != null,
          ),
          findsNWidgets(3),
        );
      }
      expect(tester.takeException(), isNull);
      await tester.pumpWidget(const SizedBox.shrink());
    });
  }

  testWidgets('Mornye prepares the full player\'s cover before opening', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(720, 1600);
    tester.view.devicePixelRatio = 2;
    addTearDown(tester.view.reset);
    final cover = await _writeCover(tester, Colors.teal);
    final item = MediaItem(
      id: 'track',
      title: 'Track',
      artUri: Uri.file(cover.path),
    );
    final cache = PaintingBinding.instance.imageCache;
    await tester.pumpWidget(_player(Stream.value(item)));
    final key = await _fullCoverKey(tester, item);
    for (var i = 0; i < 100 && !cache.statusForKey(key).keepAlive; i++) {
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 5)),
      );
      await tester.pump();
    }
    expect(cache.statusForKey(key).keepAlive, isTrue);
    // The cover colour resolves as well; let it finish.
    expect(await _settledColor(tester, cover), isNotNull);
    expect(tester.takeException(), isNull);
    await tester.pumpWidget(const SizedBox.shrink());
  });

  testWidgets('Mornye mini player resolves the cover colour on track change', (
    tester,
  ) async {
    final teal = await _writeCover(tester, Colors.teal);
    final orange = await _writeCover(tester, Colors.deepOrange);
    final items = StreamController<MediaItem?>();
    addTearDown(items.close);
    await tester.pumpWidget(_player(items.stream));
    for (final (index, cover) in [teal, orange].indexed) {
      expect(CoverPalette.peekSourceColor(cover.path), isNull);
      items.add(
        MediaItem(
          id: 'track $index',
          title: 'Track $index',
          artUri: Uri.file(cover.path),
        ),
      );
      await tester.pump();
      expect(await _settledColor(tester, cover), isNotNull);
    }
    await tester.pumpWidget(const SizedBox.shrink());
  });

  testWidgets('only the latest cover warms when the surface returns', (
    tester,
  ) async {
    await startPlayerSurface(displayed: false);
    final skipped = await _writeCover(tester, Colors.orange);
    final current = await _writeCover(tester, Colors.teal);
    final items = StreamController<MediaItem?>();
    addTearDown(items.close);
    await tester.pumpWidget(_player(items.stream));
    for (final cover in [skipped, current]) {
      items.add(MediaItem(id: cover.path, title: 'Track', artUri: cover.uri));
      await tester.pump();
    }

    await displayPlayerSurface(true);
    await tester.pump();
    expect(await _settledColor(tester, current), isNotNull);
    expect(CoverPalette.peekSourceColor(skipped.path), isNull);
    await tester.pumpWidget(const SizedBox.shrink());
  });

  testWidgets('Mornye mini player resolves the cover colour of the track it '
      'mounts with', (tester) async {
    final cover = await _writeCover(tester, Colors.teal);
    final shown = ValueNotifier(false);
    addTearDown(shown.dispose);
    await tester.pumpWidget(
      _player(
        Stream.value(
          MediaItem(id: 'track', title: 'Track', artUri: Uri.file(cover.path)),
        ),
        shown: shown,
      ),
    );
    await tester.pump();
    expect(await _settledColor(tester, cover), isNull);

    shown.value = true;
    await tester.pump();
    expect(find.text('Track'), findsOneWidget);
    expect(await _settledColor(tester, cover), isNotNull);
    await tester.pumpWidget(const SizedBox.shrink());
  });

  testWidgets('the full player then opens on the cover colour', (tester) async {
    final cover = await _writeCover(tester, Colors.teal);
    final artUri = Uri.file(cover.path);
    await tester.pumpWidget(
      _player(
        Stream.value(MediaItem(id: 'track', title: 'Track', artUri: artUri)),
      ),
    );
    final source = await _settledColor(tester, cover);
    expect(source, isNotNull);

    await tester.pumpWidget(
      MaterialApp(
        theme: MornyeTheme.build(Brightness.dark),
        home: MornyePlayerBackground(artUri: artUri),
      ),
    );
    final decoration =
        tester
                .widget<DecoratedBox>(
                  find
                      .descendant(
                        of: find.byType(MornyePlayerBackground),
                        matching: find.byType(DecoratedBox),
                      )
                      .first,
                )
                .decoration
            as BoxDecoration;
    final gradient = decoration.gradient! as LinearGradient;
    // The first frame already uses the cover's colour, not the gray of a
    // cover still being read.
    expect(
      gradient.colors.first.toARGB32(),
      mornyePlayerGradient(source, fullBleed: false).colors.first.toARGB32(),
    );
    expect(
      gradient.colors.first.toARGB32(),
      isNot(
        mornyePlayerGradient(null, fullBleed: false).colors.first.toARGB32(),
      ),
    );
    await tester.pumpWidget(const SizedBox.shrink());
  });
}
