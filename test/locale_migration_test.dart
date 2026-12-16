import 'dart:convert';

import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:mornye/models/settings.dart';
import 'package:mornye/providers/settings_provider.dart';
import 'package:mornye/utils/app_locale.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  const secure = MethodChannel('plugins.it_nomads.com/flutter_secure_storage');
  final messenger =
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;

  setUpAll(() {
    messenger.setMockMethodCallHandler(secure, (call) async => null);
  });
  tearDownAll(() => messenger.setMockMethodCallHandler(secure, null));

  test('only former Portuguese interface codes are migrated', () {
    for (final code in ['pt_PT', 'pt-PT', 'pt-BR', 'pt', 'pt_BR']) {
      expect(normalizeAppLocaleSetting(code), 'pt_BR');
    }
    for (final code in ['system', 'en', 'es_ES', 'zh_CN', 'fr']) {
      expect(normalizeAppLocaleSetting(code), code);
    }
  });

  test('backup decoding and encoding preserve explicit lyrics preferences', () {
    final json = {
      ...const AppSettings().toJson(),
      'locale': 'pt_PT',
      'lyricsTranslationLanguage': 'pt-PT',
      'lyricsTranslationSecondLanguage': 'en',
    };
    final restored = AppSettings.fromJson(json);
    expect(restored.locale, 'pt_BR');
    expect(restored.lyricsTranslationLanguage, 'pt-PT');
    expect(restored.lyricsTranslationSecondLanguage, 'en');
    expect(restored.toJson()['locale'], 'pt_BR');
    expect(const AppSettings(locale: 'pt_PT').toJson()['locale'], 'pt_BR');
  });

  test('an existing installation persists the migration on startup', () async {
    SharedPreferences.setMockInitialValues({
      'app_settings': jsonEncode({
        ...const AppSettings().toJson(),
        'locale': 'pt_PT',
        'lyricsTranslationLanguage': 'pt-PT',
      }),
      'settings_migration_version': 17,
    });
    final prefs = await SharedPreferences.getInstance();
    final bootstrap = loadBootstrapSettings(prefs);
    expect(bootstrap.locale, 'pt_BR');
    final container = ProviderContainer(
      overrides: [initialSettingsProvider.overrideWithValue(bootstrap)],
    );
    addTearDown(container.dispose);
    await container.read(settingsProvider.notifier).ensureLoaded();
    expect(container.read(settingsProvider).locale, 'pt_BR');
    final saved = jsonDecode(prefs.getString('app_settings')!) as Map;
    expect(saved['locale'], 'pt_BR');
    expect(saved['lyricsTranslationLanguage'], 'pt-PT');
    expect(prefs.getInt('settings_migration_version'), 17);
  });
}
