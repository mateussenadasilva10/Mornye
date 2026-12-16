import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:mornye/constants/app_info.dart';
import 'package:mornye/models/theme_settings.dart';
import 'package:mornye/providers/theme_provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

enum IdentityChoice {
  original,
  automatic,
  spotify,
  tidal,
  deezer,
  custom;

  IdentityChoice resolve(AppThemeStyle style) {
    if (this != automatic) return this;
    return switch (style) {
      AppThemeStyle.spotify => spotify,
      AppThemeStyle.tidal => tidal,
      AppThemeStyle.deezer => deezer,
      AppThemeStyle.mornye || AppThemeStyle.material => original,
    };
  }

  String get presetLabel => switch (this) {
    spotify => 'Spotify',
    tidal => 'TIDAL',
    deezer => 'Deezer',
    _ => AppInfo.appName,
  };
}

class AppIdentity {
  const AppIdentity({
    this.name = IdentityChoice.original,
    this.icon = IdentityChoice.original,
    this.text = '',
    this.photo,
  });
  static const key = 'launcher_identity_v1';
  final IdentityChoice name;
  final IdentityChoice icon;
  final String text;
  final Uint8List? photo;

  String label(AppThemeStyle style) =>
      name == IdentityChoice.custom && text.trim().isNotEmpty
      ? text.trim()
      : name.resolve(style).presetLabel;

  Map<String, Object?> arguments(AppThemeStyle style) => {
    'name': name == IdentityChoice.custom
        ? 'original'
        : name.resolve(style).name,
    'icon': icon == IdentityChoice.custom
        ? 'original'
        : icon.resolve(style).name,
    'label': label(style),
    'image': icon == IdentityChoice.custom ? photo : null,
  };

  String encode() => jsonEncode({
    'name': name.name,
    'icon': icon.name,
    'text': text,
    if (photo != null) 'photo': base64Encode(photo!),
  });

  static AppIdentity load(SharedPreferences prefs) {
    final value = prefs.get(key);
    if (value is! String) return const AppIdentity();
    try {
      final data = jsonDecode(value) as Map<String, dynamic>;
      IdentityChoice read(String field) => IdentityChoice.values.firstWhere(
        (choice) => choice.name == data[field],
        orElse: () => IdentityChoice.original,
      );
      final photo = data['photo'] as String?;
      return AppIdentity(
        name: read('name'),
        icon: read('icon'),
        text: data['text'] as String? ?? '',
        photo: photo == null || photo.length > 700000
            ? null
            : base64Decode(photo),
      );
    } on Object {
      return const AppIdentity();
    }
  }
}

final initialIdentityProvider = Provider<AppIdentity>(
  (ref) => const AppIdentity(),
);
final identityProvider = NotifierProvider<IdentityController, AppIdentity>(
  IdentityController.new,
);
final appLabelProvider = Provider<String>(
  (ref) => ref
      .watch(identityProvider)
      .label(ref.watch(themeProvider.select((theme) => theme.style))),
);

class IdentityController extends Notifier<AppIdentity> {
  static const channel = MethodChannel('mornye/identity');

  @override
  AppIdentity build() {
    final saved = ref.read(initialIdentityProvider);
    ref.listen(themeProvider.select((theme) => theme.style), (previous, next) {
      if (state.name == IdentityChoice.automatic ||
          state.icon == IdentityChoice.automatic) {
        unawaited(sync());
      }
    });
    return saved;
  }

  Future<bool> sync({bool pin = false}) async {
    if (defaultTargetPlatform != TargetPlatform.android) return !pin;
    try {
      return await channel.invokeMethod<bool>(
            pin ? 'pin' : 'apply',
            state.arguments(ref.read(themeProvider).style),
          ) ??
          false;
    } on PlatformException {
      return false;
    } on MissingPluginException {
      return false;
    }
  }

  Future<bool> save(AppIdentity identity, {bool pin = false}) async {
    final prefs = await SharedPreferences.getInstance();
    if (!await prefs.setString(AppIdentity.key, identity.encode())) {
      throw StateError('identity storage');
    }
    if (!ref.mounted) return false;
    state = identity;
    return sync(pin: pin);
  }
}
