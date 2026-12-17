import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:mornye/l10n/l10n.dart';
import 'package:mornye/models/theme_settings.dart';
import 'package:mornye/providers/identity_provider.dart';
import 'package:mornye/providers/theme_provider.dart';
import 'package:mornye/screens/settings/identity_page.dart';
import 'package:mornye/theme/music_theme.dart';
import 'package:mornye/widgets/album_detail_header.dart';
import 'package:mornye/widgets/app_search_field.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUp(() => SharedPreferences.setMockInitialValues({}));
  test('manifest declares each preset pair once with one default launcher', () {
    final manifest = File(
      'android/app/src/main/AndroidManifest.xml',
    ).readAsStringSync();
    final aliases = RegExp(
      '<activity-alias[^>]+>',
      multiLine: true,
    ).allMatches(manifest).map((m) => m[0]!).toList();
    expect(aliases, hasLength(28));
    expect(
      aliases.singleWhere((a) => a.contains('android:enabled="true"')),
      contains('original_original'),
    );
    for (final name in IdentityChoice.values) {
      for (final icon in IdentityChoice.values) {
        for (final theme in AppThemeStyle.values) {
          final m = AppIdentity(name: name, icon: icon).arguments(theme);
          final resource = m['icon'] == 'original'
              ? '@mipmap/ic_launcher'
              : '@drawable/identity_${m['icon']}';
          final base = ".launcher.${m['name']}_${m['icon']}";
          for (final component in [
            base,
            if (m['icon'] != 'original') "${base}_v2",
          ]) {
            final alias = aliases.singleWhere((a) => a.contains('$component"'));
            expect(alias, contains('.MainActivity'));
            expect(alias, contains('android:icon="$resource"'));
          }
        }
      }
    }
    expect('android.intent.category.LAUNCHER"'.allMatches(manifest).length, 28);
  });

  test(
    'automatic name tracks theme, independent icon survives reload and reset',
    () async {
      final calls = <MethodCall>[];
      final messenger =
          TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
      messenger.setMockMethodCallHandler(IdentityController.channel, (
        call,
      ) async {
        calls.add(call);
        return true;
      });
      addTearDown(
        () => messenger.setMockMethodCallHandler(
          IdentityController.channel,
          null,
        ),
      );
      final c = ProviderContainer();
      addTearDown(c.dispose);
      final controller = c.read(identityProvider.notifier);
      await controller.save(
        const AppIdentity(
          name: IdentityChoice.automatic,
          icon: IdentityChoice.deezer,
        ),
      );
      await c.read(themeProvider.notifier).setStyle(AppThemeStyle.tidal);
      expect(c.read(appLabelProvider), 'TIDAL');
      expect(calls.last.method, 'apply');
      expect((calls.last.arguments as Map<Object?, Object?>)['name'], 'tidal');
      expect((calls.last.arguments as Map<Object?, Object?>)['icon'], 'deezer');
      final prefs = await SharedPreferences.getInstance();
      expect(AppIdentity.load(prefs).icon, IdentityChoice.deezer);
      await controller.save(
        const AppIdentity(name: IdentityChoice.custom, text: '  Minha música '),
        pin: true,
      );
      expect(calls.last.method, 'pin');
      expect(
        (calls.last.arguments as Map<Object?, Object?>)['name'],
        'original',
      );
      expect(
        (calls.last.arguments as Map<Object?, Object?>)['label'],
        'Minha música',
      );
      await controller.save(const AppIdentity());
      expect(c.read(appLabelProvider), 'Mornye PT-BR');
      expect(c.read(themeProvider).style, AppThemeStyle.tidal);
      expect(AppIdentity.load(prefs).icon, IdentityChoice.original);
      await prefs.setString(AppIdentity.key, '{');
      expect(AppIdentity.load(prefs).name, IdentityChoice.original);
    },
  );

  test(
    'photo is cropped locally to a 256px square and survives restart',
    () async {
      final rec = ui.PictureRecorder();
      Canvas(rec).drawColor(Colors.green, BlendMode.src);
      final picture = rec.endRecording();
      final source = await picture.toImage(400, 210);
      final input = await source.toByteData(format: ui.ImageByteFormat.png);
      source.dispose();
      picture.dispose();
      final bytes = await identityThumbnail(input!.buffer.asUint8List());
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(
        AppIdentity.key,
        AppIdentity(icon: IdentityChoice.custom, photo: bytes).encode(),
      );
      final restored = AppIdentity.load(prefs);
      expect(restored.photo, bytes);
      final codec = await ui.instantiateImageCodec(restored.photo!);
      final image = (await codec.getNextFrame()).image;
      expect([image.width, image.height], [256, 256]);
      image.dispose();
      codec.dispose();
    },
  );

  for (final style in AppThemeStyle.values.where((s) => s.musicTheme != null)) {
    testWidgets('mobile $style collection and search preserve actions', (
      tester,
    ) async {
      await tester.binding.setSurfaceSize(const Size(320, 700));
      addTearDown(() => tester.binding.setSurfaceSize(null));
      final controller = TextEditingController();
      addTearDown(controller.dispose);
      int taps = 0;
      await tester.pumpWidget(
        ProviderScope(
          child: MaterialApp(
            locale: const Locale('pt', 'BR'),
            localizationsDelegates: appLocalizationsDelegates,
            supportedLocales: AppLocalizations.supportedLocales,
            theme: style.musicTheme!.build(useSystemFont: false),
            home: Scaffold(
              body: CustomScrollView(
                slivers: [
                  AlbumDetailHeader(
                    title: 'Minhas faixas favoritas',
                    expandedHeight: 400,
                    showTitleInAppBar: false,
                    background: const ColoredBox(color: Colors.blue),
                    coverBuilder: (_, _) =>
                        const ColoredBox(color: Colors.blue),
                    actions: AlbumPlayActions(
                      playLabel: 'Ouvir',
                      shuffleTooltip: 'Misturar',
                      onPlay: () => taps++,
                      onShuffle: () => taps++,
                      onAddToPlaylist: () => taps++,
                      onDownload: () => taps++,
                    ),
                  ),
                  SliverToBoxAdapter(
                    child: AppSearchField(
                      controller: controller,
                      hintText: 'Buscar',
                      clearTooltip: 'Limpar',
                      onClear: () {},
                      onSubmitted: (_) => taps++,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.byKey(ValueKey('collection-${style.name}')), findsOneWidget);
      await tester.tap(
        style == AppThemeStyle.spotify
            ? find.byTooltip('Ouvir')
            : find.text('Ouvir'),
      );
      await tester.tap(find.byTooltip('Misturar'));
      await tester.enterText(find.byType(TextField), 'teste');
      await tester.testTextInput.receiveAction(TextInputAction.search);
      await tester.pumpAndSettle();
      expect(taps, 3);
      expect(tester.takeException(), isNull);
    });
  }
  testWidgets('identity page accepts PT-BR text and restores the original', (
    tester,
  ) async {
    final messenger = tester.binding.defaultBinaryMessenger;
    messenger.setMockMethodCallHandler(
      IdentityController.channel,
      (call) async => true,
    );
    addTearDown(
      () =>
          messenger.setMockMethodCallHandler(IdentityController.channel, null),
    );
    final c = ProviderContainer();
    addTearDown(c.dispose);
    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: c,
        child: MaterialApp(
          locale: const Locale('pt', 'BR'),
          localizationsDelegates: appLocalizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: const IdentityPage(),
        ),
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('Nome personalizado'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField), 'Minhas faixas');
    for (final action in [
      'Aplicar alterações',
      'Restaurar identidade original',
    ]) {
      await tester.scrollUntilVisible(
        find.text(action),
        220,
        scrollable: find.byType(Scrollable).first,
      );
      await tester.pumpAndSettle();
      await tester.ensureVisible(find.text(action));
      await tester.tap(find.text(action));
      await tester.pumpAndSettle();
      await tester.pump(const Duration(seconds: 5));
      await tester.pumpAndSettle();
      expect(
        c.read(appLabelProvider),
        action.startsWith('Aplicar') ? 'Minhas faixas' : 'Mornye PT-BR',
      );
    }
  });
}
