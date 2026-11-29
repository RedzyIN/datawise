// Halaman Palet Warna harus menampilkan seluruh pilihan yang tersedia, dalam
// urutan yang sama dengan ThemePalette.available (teal sebagai identitas).
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';

import 'package:datawise/core/theme.dart';
import 'package:datawise/core/theme_provider.dart';
import 'package:datawise/features/settings/color_palette_page.dart';
import 'package:datawise/repositories/repositories.dart';

void main() {
  testWidgets('menampilkan lima kartu palet berurutan', (tester) async {
    tester.view.physicalSize = const Size(800, 1600);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);

    final themeProvider = ThemeProvider(InMemorySettingsRepository());

    await tester.pumpWidget(
      ChangeNotifierProvider<ThemeProvider>.value(
        value: themeProvider,
        child: MaterialApp(
          theme: buildAppTheme(),
          home: const ColorPalettePage(),
        ),
      ),
    );

    expect(find.byType(Card), findsNWidgets(5));

    final names = tester
        .widgetList<ListTile>(find.byType(ListTile))
        .map((tile) => (tile.title! as Text).data)
        .toList();

    expect(names, [
      'Teal Default',
      'Cyber Neon',
      'Bio Glow',
      'Synthwave',
      'Retro Amber',
    ]);
  });
}
