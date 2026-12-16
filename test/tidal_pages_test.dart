import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:mornye/screens/tidal_pages.dart';
import 'package:mornye/theme/music_theme.dart';
import 'package:mornye/models/theme_settings.dart';

void main() {
  test('release groups cross year and month boundaries', () {
    final now = DateTime(2026, 1, 8);
    expect(releasePeriod(DateTime(2026, 1, 5), now), 'Esta semana');
    expect(releasePeriod(DateTime(2025, 12, 31), now), 'Semana passada');
    expect(releasePeriod(DateTime(2025, 12, 15), now), 'Mês passado');
    expect(releasePeriod(DateTime(2025, 11, 30), now), 'Anteriores');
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
    for (final icon in TidalDock.icons) {
      await tester.tap(find.byIcon(icon));
    }
    expect(taps, [0, 1, 2, 3, 4]);
    expect(tester.takeException(), isNull);
  });
}
