import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:mornye/widgets/reveal_collection_track.dart';
import 'package:mornye/screens/spotify_pages.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mornye/providers/equalizer_provider.dart';
import 'package:mornye/providers/identity_provider.dart';
import 'package:mornye/providers/lyrics_output_offset_provider.dart';
import 'package:mornye/services/lyrics_output.dart';
import 'package:mornye/services/playable_media.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  testWidgets('playlist return centers a distant row below the album header', (
    tester,
  ) async {
    final rows = GlobalKey();
    final scroll = ScrollController();
    addTearDown(scroll.dispose);
    revealCollectionTrack(rows, scroll, 173);
    await tester.pumpWidget(
      Directionality(
        textDirection: TextDirection.ltr,
        child: CustomScrollView(
          controller: scroll,
          slivers: [
            const SliverToBoxAdapter(child: SizedBox(height: 430)),
            SliverList.builder(
              key: rows,
              itemCount: 300,
              itemBuilder: (_, i) => SizedBox(height: 72, key: ValueKey(i)),
            ),
          ],
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(
      tester.getCenter(find.byKey(const ValueKey(173))).dy,
      closeTo(300, 1),
    );
  });
  testWidgets(
    'a failed shortcut can retry without reapplying the drawer entry',
    (tester) async {
      SharedPreferences.setMockInitialValues({});
      final messenger = tester.binding.defaultBinaryMessenger;
      final calls = <String>[];
      messenger.setMockMethodCallHandler(IdentityController.channel, (
        call,
      ) async {
        calls.add(call.method);
        return call.method != 'pin';
      });
      addTearDown(
        () => messenger.setMockMethodCallHandler(
          IdentityController.channel,
          null,
        ),
      );
      final container = ProviderContainer();
      addTearDown(container.dispose);
      final controller = container.read(identityProvider.notifier);
      expect(
        await controller.save(
          const AppIdentity(icon: IdentityChoice.spotify),
          pin: true,
        ),
        isFalse,
      );
      expect(await controller.matchesLauncher(), isTrue);
      expect(await controller.retryLauncher(shortcut: true), isTrue);
      expect(await controller.retryLauncher(shortcut: false), isTrue);
      expect(calls, ['pin', 'matches', 'shortcut', 'entry']);
      expect(container.read(identityProvider).icon, IdentityChoice.spotify);
    },
  );
  test('Spotify library ignores accents and case', () {
    expect(spotifySearchKey('  MÚSICAS de São Paulo '), 'musicas de sao paulo');
  });
  test('queue origin survives serialization without changing the album', () {
    const song = PlayableMedia(
      id: '1',
      source: '/test.mp3',
      artist: 'Artist',
      title: 'Song',
      album: 'Album',
      collectionOrigin: 'playlist:123',
      originTrackId: 'track-7',
    );
    final item = PlayableMedia.fromJson(song.toJson())!.toMediaItem();
    expect(item.extras?['collectionOrigin'], 'playlist:123');
    expect(item.album, 'Album');
    expect(item.extras?['originTrackId'], 'track-7');
    expect(
      PlayableMedia.fromJson(
        song.toJson()..remove('collectionOrigin'),
      )!.collectionOrigin,
      isNull,
    );
  });

  test(
    'identity backup requires explicit photo selection and rejects invalid entries',
    () {
      final value = AppIdentity(
        name: IdentityChoice.custom,
        text: 'Teste',
        icon: IdentityChoice.custom,
        photo: Uint8List.fromList([1, 2, 3]),
      );
      final exported = value.forBackup();
      expect(exported, isNot(contains('photo')));
      final saved = AppIdentity.decode(exported, backup: true)!;
      expect(saved.text, 'Teste');
      expect(saved.icon, IdentityChoice.original);
      expect(
        AppIdentity.decode(value.forBackup(photoIncluded: true), backup: true),
        isNull,
      );
      expect(
        AppIdentity.decode('{"name":"unknown","icon":"tidal"}', backup: true),
        isNull,
      );
      expect(AppIdentity.decode(null, backup: true), isNull);
    },
  );

  test(
    'Bluetooth EQ persists independently and restores the original when disabled',
    () async {
      SharedPreferences.setMockInitialValues({});
      const headphones = LyricsOutput('bluetoothA2dp', 'Teste');
      final route = ValueNotifier<LyricsOutput?>(headphones);
      addTearDown(route.dispose);
      ProviderContainer create() => ProviderContainer(
        overrides: [lyricsOutputSourceProvider.overrideWithValue(route)],
      );
      var c = create();
      var eq = c.read(equalizerProvider.notifier);
      await eq.ensureLoaded();
      await eq.setOutputProfile(headphones.key, true);
      eq.update(c.read(equalizerProvider).settings.copyWith(enabled: true));
      route.value = null;
      expect(c.read(equalizerProvider).settings.enabled, isFalse);
      expect(c.read(equalizerProvider).normalization, isNull);
      await Future<void>.delayed(const Duration(milliseconds: 500));
      c.dispose();
      route.value = headphones;
      c = create();
      addTearDown(c.dispose);
      eq = c.read(equalizerProvider.notifier);
      await eq.ensureLoaded();
      expect(c.read(equalizerProvider).settings.enabled, isTrue);
      expect(c.read(equalizerProvider).normalization, isTrue);
      await eq.setOutputProfile(headphones.key, null);
      expect(c.read(equalizerProvider).settings.enabled, isFalse);
    },
  );
}
