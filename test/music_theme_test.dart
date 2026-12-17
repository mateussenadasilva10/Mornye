import 'dart:io';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:mornye/models/theme_settings.dart';
import 'package:mornye/providers/settings_provider.dart';
import 'package:mornye/providers/theme_provider.dart';
import 'package:mornye/screens/settings/backup_restore_page.dart';
import 'package:mornye/services/backup_service.dart';
import 'package:mornye/theme/app_tokens.dart';
import 'package:mornye/theme/mornye_theme.dart';
import 'package:mornye/theme/music_theme.dart';
import 'package:mornye/widgets/music_navigation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'support/fixed_settings.dart';

class _Settings extends FixedSettingsNotifier {
  Map<String, dynamic>? _restored;

  @override
  Future<void> restoreFromBackup(Map<String, dynamic> json) async {
    _restored = json;
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  testWidgets('music navigation dispatches the original shell indices', (
    tester,
  ) async {
    final taps = <int>[];
    for (final style in [
      AppThemeStyle.spotify,
      AppThemeStyle.tidal,
      AppThemeStyle.deezer,
    ]) {
      await tester.pumpWidget(
        MaterialApp(
          theme: style.musicTheme!.build(useSystemFont: false),
          home: Scaffold(
            bottomNavigationBar: MusicNavigation(
              destinations: const [
                NavigationDestination(icon: Icon(Icons.home), label: 'Início'),
                NavigationDestination(
                  icon: Icon(Icons.search),
                  label: 'Buscar',
                ),
                NavigationDestination(
                  icon: Icon(Icons.library_music),
                  label: 'Biblioteca',
                ),
              ],
              index: 0,
              onSelect: taps.add,
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.byType(NavigationBar), findsNothing);
      await tester.tap(find.text('Biblioteca'));
      await tester.tap(find.text('Buscar'));
      expect(tester.takeException(), isNull);
    }
    expect(taps, [2, 1, 2, 1, 2, 1]);
  });

  test('stable IDs round trip without changing the other preferences', () {
    expect(AppThemeStyle.values.map((s) => s.name), [
      'material',
      'mornye',
      'spotify',
      'tidal',
      'deezer',
    ]);
    for (final style in AppThemeStyle.values) {
      final settings = ThemeSettings(
        style: style,
        themeMode: ThemeMode.light,
        useAmoled: true,
        mornyeAccent: MornyeAccent.pink,
        seedColorValue: 0xff123456,
        lyricsTextScale: 1.3,
      );
      expect(ThemeSettings.fromJson(settings.toJson()), settings);
    }
    expect(AppThemeStyle.material.musicTheme, isNull);
    expect(AppThemeStyle.mornye.musicTheme, isNull);
    for (final invalid in [null, 'unknown', 7]) {
      expect(
        ThemeSettings.fromJson({kThemeStyleKey: invalid}).style,
        defaultAppThemeStyle(),
      );
    }
  });

  for (final (style, primary, surface) in [
    (AppThemeStyle.spotify, 0xff1ed760, 0xff121212),
    (AppThemeStyle.tidal, 0xffffffff, 0xff000000),
    (AppThemeStyle.deezer, 0xffd4a1ff, 0xff000000),
  ]) {
    test('$style uses its own palette, readable controls and font', () {
      final music = style.musicTheme!;
      final theme = music.build(useSystemFont: false);
      expect(music.build(useSystemFont: false), same(theme));
      expect(theme.brightness, Brightness.dark);
      expect(theme.extension<MusicTheme>()?.style, style);
      expect(theme.extension<MornyeTheme>(), isNull);
      expect(theme.scaffoldBackgroundColor, Color(surface));
      final scheme = theme.colorScheme;
      expect(scheme.primary, Color(primary));
      expect(scheme.surface, Color(surface));
      for (final (lighter, darker) in [
        (scheme.primary, scheme.surface),
        (scheme.primary, scheme.onPrimary),
        (scheme.primary, scheme.surfaceContainerHigh),
        (scheme.onSurface, scheme.surface),
      ]) {
        expect(
          (lighter.computeLuminance() + .05) /
              (darker.computeLuminance() + .05),
          greaterThanOrEqualTo(4.5),
        );
      }
      final tokens = theme.extension<AppTokens>()!;
      expect(tokens.radiusCover, music.coverRadius);
      expect(tokens.minTouchTarget, AppTokens.standard.minTouchTarget);
      expect(
        theme.cardTheme.shape,
        RoundedRectangleBorder(borderRadius: tokens.borderRadiusCard),
      );
      final custom = music.build(useSystemFont: true, fontFamily: 'Custom');
      expect(custom.textTheme.bodyLarge!.fontFamily, 'Custom');
      expect(
        custom.filledButtonTheme.style?.textStyle?.resolve({})?.fontFamily,
        'Custom',
      );
      expect(custom.tabBarTheme.labelStyle?.fontFamily, 'Custom');
      expect(custom.bottomSheetTheme.shape, tokens.sheetShape);
      expect(theme.textTheme.bodyLarge!.fontFamily, 'Inter');
    });
  }

  test(
    'backup archive restores only the saved style alongside app settings',
    () async {
      SharedPreferences.setMockInitialValues({
        kThemeModeKey: 'light',
        kThemeStyleKey: 'spotify',
        kUseAmoledKey: true,
        kMornyeGlassClarityKey: 0.4,
      });
      final prefs = await SharedPreferences.getInstance();
      final original = loadBootstrapThemeSettings(prefs);
      final settings = _Settings();
      final container = ProviderContainer(
        overrides: [
          initialThemeSettingsProvider.overrideWithValue(original),
          settingsProvider.overrideWith(() => settings),
        ],
      );
      addTearDown(container.dispose);
      final root = await Directory.systemTemp.createTemp('theme-backup-');
      addTearDown(() => root.delete(recursive: true));
      final file = await BackupService.writeBackupArchive(
        settings: exportSettingsBackup(container.read),
        includeHistory: false,
        loadHistoryPage: (_, _) async => const [],
        collections: const {},
        playlistCoverFiles: const {},
        extensions: const {},
        outputDirectory: root,
        temporaryDirectory: root,
      );
      final bundle = (await BackupService.parseFile(
        file.path,
        temporaryDirectory: root,
      ))!;
      addTearDown(bundle.cleanup);
      expect(bundle.settings![kThemeStyleKey], 'spotify');
      await container
          .read(themeProvider.notifier)
          .setStyle(AppThemeStyle.tidal);
      await restoreSettingsBackup(container.read, bundle.settings!);
      expect(loadBootstrapThemeSettings(prefs), original);
      expect(settings._restored, isNot(contains(kThemeStyleKey)));
      expect(settings._restored, isNotEmpty);
      for (final backup in <Map<String, dynamic>>[
        {'locale': 'pt_BR'},
        {kThemeStyleKey: 'future'},
        {kThemeStyleKey: 2},
      ]) {
        await restoreSettingsBackup(container.read, backup);
        expect(loadBootstrapThemeSettings(prefs), original);
      }
    },
  );
}
