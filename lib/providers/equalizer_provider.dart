import 'dart:async';
import 'dart:convert';

import 'package:mornye/providers/lyrics_output_offset_provider.dart';
import 'package:mornye/services/music_player_runtime.dart';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:mornye/models/equalizer_filter_text.dart';
import 'package:mornye/models/equalizer_settings.dart';
import 'package:mornye/services/playback_equalizer.dart';

class EqualizerState {
  const EqualizerState({
    this.settings = const EqualizerSettings(),
    this.presets = const [],
    this.error,
    this.normalization,
  });
  final EqualizerSettings settings;
  final List<EqualizerPreset> presets;
  final String? error;
  final bool? normalization;
}

/// Saving or importing a preset while [EqualizerController.maxPresets] other
/// presets exist.
class EqualizerPresetLimit extends FormatException {
  const EqualizerPresetLimit() : super('Maximum 100 custom presets.');
}

final equalizerProvider = NotifierProvider<EqualizerController, EqualizerState>(
  EqualizerController.new,
);

class EqualizerController extends Notifier<EqualizerState> {
  static const storageKey = 'playback_equalizer_v1';

  /// The most custom presets kept, as [savePreset] enforces.
  static const maxPresets = 100;
  final _profiles = <String, ({EqualizerSettings eq, bool normalize})>{};
  EqualizerSettings _shared = const EqualizerSettings();
  String? _output;
  int _revision = 0;
  bool _disposed = false;
  EqualizerState? _pending;
  bool _saving = false;
  Timer? _saveTimer;
  late Future<void> _loading;
  final _deletedPresets = <String>{};

  @override
  EqualizerState build() {
    ref.onDispose(() {
      _disposed = true;
      _saveTimer?.cancel();
      if (!_saving && _pending != null) unawaited(_save());
    });
    _output = ref.read(lyricsOutputProvider)?.key;
    ref.listen(lyricsOutputProvider, (_, next) {
      if (_output == next?.key) return;
      _output = next?.key;
      _activate(state.presets);
    });
    _loading = _load();
    return const EqualizerState();
  }

  Future<void> _load() async {
    final revision = _revision;
    try {
      final prefs = await SharedPreferences.getInstance();
      final raw = prefs.getString(storageKey);
      if (_disposed || raw == null) return;
      final data = jsonDecode(raw) as Map<String, dynamic>;
      final settings = EqualizerSettings.fromJson(
        Map<String, dynamic>.from(data['settings'] as Map),
      );
      final presets = (data['presets'] as List? ?? const [])
          .take(100)
          .map(
            (v) =>
                EqualizerPreset.fromJson(Map<String, dynamic>.from(v as Map)),
          )
          .toList(growable: false);
      if (revision == _revision) {
        _shared = settings;
        final profiles = data['outputs'];
        if (profiles is Map) {
          for (final entry in profiles.entries.take(50)) {
            final value = entry.value;
            if (value is! Map ||
                value['eq'] is! Map ||
                value['normalize'] is! bool) {
              continue;
            }
            try {
              _profiles[entry.key as String] = (
                eq: EqualizerSettings.fromJson(
                  Map<String, dynamic>.from(value['eq'] as Map),
                ),
                normalize: value['normalize'] as bool,
              );
            } on Object {
              continue;
            }
          }
        }
        _activate(presets);
      } else {
        final merged = {
          for (final preset in presets) preset.name: preset,
          for (final preset in state.presets) preset.name: preset,
        };
        for (final name in _deletedPresets) {
          merged.remove(name);
        }
        state = EqualizerState(
          settings: state.settings,
          presets: merged.values.take(100).toList(),
        );
        _pending = state;
      }
      playbackEqualizer.value = state.settings;
    } catch (_) {
      if (!_disposed && revision == _revision) {
        state = const EqualizerState(
          error: 'Could not read saved equalizer settings.',
        );
      }
    }
  }

  /// Completes once the saved settings were read (or failed to read).
  Future<void> ensureLoaded() => _loading;

  void update(EqualizerSettings settings) => _commit(settings, state.presets);

  /// Replaces the custom presets with [presets] (Mornye Link sound sync).
  /// The curve playing now stays as it is.
  void replacePresets(List<EqualizerPreset> presets) {
    final names = {for (final preset in presets) preset.name};
    for (final preset in state.presets) {
      if (!names.contains(preset.name)) _deletedPresets.add(preset.name);
    }
    _deletedPresets.removeAll(names);
    _commit(state.settings, presets.take(maxPresets).toList());
  }

  void applyPreset(EqualizerPreset preset) =>
      update(state.settings.withToneOf(preset.settings));

  void savePreset(String name) {
    final trimmed = name.trim();
    if (trimmed.isEmpty || trimmed.length > 80) {
      throw const FormatException('Preset name must contain 1–80 characters.');
    }
    final next = state.presets.where((v) => v.name != trimmed).toList();
    if (next.length >= maxPresets) throw const EqualizerPresetLimit();
    _deletedPresets.remove(trimmed);
    _commit(state.settings, [
      ...next,
      EqualizerPreset(trimmed, state.settings),
    ]);
  }

  void deletePreset(String name) {
    _deletedPresets.add(name);
    _commit(
      state.settings,
      state.presets.where((v) => v.name != name).toList(),
    );
  }

  String exportPreset(String name) =>
      const JsonEncoder.withIndent('  ').convert({
        'format': 'mornye-equalizer',
        'version': 1,
        ...EqualizerPreset(name, state.settings).toJson(),
      });

  /// The filters playing now as a plain text filter list.
  String exportFilters() => EqualizerFilterText.format(state.settings);

  /// Whether [importFile] takes [source] as a preset file of the app rather
  /// than a plain text filter list.
  static bool isPresetFile(String source) => source.trimLeft().startsWith('{');

  /// Takes a preset file of the app or a plain text filter list. Returns how
  /// many filters of the list were of a kind the equalizer has none of.
  int importFile(String source) {
    if (isPresetFile(source)) {
      importPreset(source);
      return 0;
    }
    return importFilters(source);
  }

  /// Plays the filters of a plain text filter list. A list that names its
  /// own preamp carries its headroom, so none is added on top.
  int importFilters(String source) {
    if (source.length > 65536) {
      throw const FormatException('Preset file is too large.');
    }
    final text = EqualizerFilterText.parse(source);
    final preamp = text.preamp;
    update(
      state.settings.copyWith(
        parametric: true,
        filters: text.filters,
        preamp: preamp?.clamp(-24.0, 12.0),
        autoHeadroom: preamp == null ? null : false,
      ),
    );
    return text.skipped;
  }

  void importPreset(String source) {
    if (source.length > 65536) {
      throw const FormatException('Preset file is too large.');
    }
    final decoded = jsonDecode(source);
    if (decoded is! Map ||
        (decoded['format'] != 'mornye-equalizer' &&
            decoded['format'] != 'spotiflac-equalizer') ||
        decoded['version'] != 1) {
      throw const FormatException('Unsupported equalizer preset.');
    }
    final preset = EqualizerPreset.fromJson(Map<String, dynamic>.from(decoded));
    final others = state.presets.where((v) => v.name != preset.name).toList();
    if (others.length >= maxPresets) throw const EqualizerPresetLimit();
    _deletedPresets.remove(preset.name);
    _commit(preset.settings.copyWith(enabled: state.settings.enabled), [
      ...others,
      preset,
    ]);
  }

  void _activate(List<EqualizerPreset> presets) {
    final profile = _profiles[_output];
    state = EqualizerState(
      settings: profile?.eq ?? _shared,
      presets: presets,
      normalization: profile?.normalize,
    );
    playbackEqualizer.value = state.settings;
    musicPlayerRuntime.setOutputNormalization(profile?.normalize);
  }

  Future<void> setOutputProfile(String key, bool? normalize) async {
    await _loading;
    if (_disposed || _output != key) return;
    if (normalize == null) {
      _profiles.remove(key);
    } else {
      if (!_profiles.containsKey(key) && _profiles.length >= 50) {
        _profiles.remove(_profiles.keys.first);
      }
      _profiles[key] = (eq: state.settings, normalize: normalize);
    }
    _activate(state.presets);
    _commit(state.settings, state.presets);
  }

  void _commit(EqualizerSettings settings, List<EqualizerPreset> presets) {
    final profile = _profiles[_output];
    if (profile == null) {
      _shared = settings;
    } else {
      _profiles[_output!] = (eq: settings, normalize: profile.normalize);
    }
    _revision++;
    state = EqualizerState(
      normalization: profile?.normalize,
      settings: settings,
      presets: identical(presets, state.presets)
          ? presets
          : List.unmodifiable(presets),
    );
    playbackEqualizer.value = settings;
    _pending = state;
    _saveTimer?.cancel();
    _saveTimer = Timer(const Duration(milliseconds: 350), () {
      if (!_saving) unawaited(_save());
    });
  }

  Future<void> _save() async {
    _saving = true;
    try {
      await _loading;
      final prefs = await SharedPreferences.getInstance();
      while (_pending != null) {
        final value = _serialize(_pending!);
        _pending = null;
        if (!await prefs.setString(storageKey, value)) {
          throw StateError('Write failed');
        }
      }
    } catch (_) {
      if (!_disposed) {
        state = EqualizerState(
          settings: state.settings,
          presets: state.presets,
          error: 'Could not save equalizer settings.',
        );
      }
    } finally {
      _saving = false;
    }
  }

  String _serialize(EqualizerState snapshot) => jsonEncode({
    'settings': _shared.toJson(),
    'outputs': {
      for (final e in _profiles.entries)
        e.key: {'eq': e.value.eq.toJson(), 'normalize': e.value.normalize},
    },
    'presets': snapshot.presets.map((v) => v.toJson()).toList(),
  });
}
