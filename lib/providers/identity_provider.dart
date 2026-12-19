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

  String forBackup({bool photoIncluded = false}) => AppIdentity(
    name: name,
    text: name == IdentityChoice.custom ? text : '',
    icon: icon == IdentityChoice.custom && !photoIncluded
        ? IdentityChoice.original
        : icon,
    photo: photoIncluded && icon == IdentityChoice.custom ? photo : null,
  ).encode();

  static AppIdentity load(SharedPreferences prefs) {
    final value = prefs.get(key);
    return decode(value) ?? const AppIdentity();
  }

  // Backup input is optional. Malformed entries must never reset the launcher.
  static AppIdentity? decode(Object? value, {bool backup = false}) {
    if (value is! String || value.length > 710000) return null;
    try {
      final data = jsonDecode(value) as Map<String, dynamic>;
      IdentityChoice read(String field) => IdentityChoice.values.firstWhere(
        (choice) => choice.name == data[field],
        orElse: () => IdentityChoice.original,
      );
      final photo = data['photo'] as String?;
      if (backup) {
        for (final field in ['name', 'icon']) {
          if (read(field).name != data[field]) return null;
        }
        final label = data['text'] as String? ?? '';
        if (read('name') == IdentityChoice.custom &&
            (label.trim().isEmpty ||
                label.runes.length > 140 ||
                RegExp(r'[\x00-\x1f]').hasMatch(label))) {
          return null;
        }
        if (read('icon') == IdentityChoice.custom) {
          if (photo == null || photo.length > 700000) return null;
          final bytes = base64Decode(photo);
          if (bytes.length < 33 ||
              bytes.length > 524288 ||
              !listEquals(bytes.sublist(0, 8), [
                137,
                80,
                78,
                71,
                13,
                10,
                26,
                10,
              ]) ||
              ByteData.sublistView(bytes).getUint32(16) != 256 ||
              ByteData.sublistView(bytes).getUint32(20) != 256) {
            return null;
          }
        }
      }
      return AppIdentity(
        name: read('name'),
        icon: read('icon'),
        text: data['text'] as String? ?? '',
        photo: photo == null || photo.length > 700000
            ? null
            : base64Decode(photo),
      );
    } on Object {
      return null;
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

  Future<bool?> matchesLauncher() async {
    try {
      return await channel.invokeMethod<bool>(
        'matches',
        state.arguments(ref.read(themeProvider).style)
          ..remove('image')
          ..remove('label'),
      );
    } on PlatformException {
      return null;
    } on MissingPluginException {
      return null;
    }
  }

  Future<bool> retryLauncher({required bool shortcut}) =>
      _apply(shortcut ? 'shortcut' : 'entry');

  Future<bool> sync({bool pin = false}) => _apply(pin ? 'pin' : 'apply');

  Future<bool> _apply(String method) async {
    if (defaultTargetPlatform != TargetPlatform.android) {
      return method == 'apply';
    }
    try {
      return await channel.invokeMethod<bool>(
            method,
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
