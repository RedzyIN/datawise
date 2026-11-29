// Regresi warna badge status: Custom Theme hanya boleh mengubah warna brand.
// Badge "Hari Ini" pada Dashboard harus tetap hijau/amber/merah pada palet apa
// pun, baik Light maupun Dark.
import 'package:datawise/core/theme.dart';
import 'package:datawise/models/theme_palette.dart';
import 'package:datawise/services/dashboard_data_limit_calculator.dart';
import 'package:datawise/shared/widgets/status_badge.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

Future<void> _pumpBadge(
  WidgetTester tester, {
  required ThemeData theme,
  required DataLimitTone tone,
  required String label,
}) {
  return tester.pumpWidget(
    MaterialApp(
      theme: theme,
      home: Scaffold(
        body: Center(
          child: StatusBadge(label: label, dot: true, tone: tone),
        ),
      ),
    ),
  );
}

Color _backgroundColor(WidgetTester tester) {
  final container = tester.widget<Container>(
    find
        .descendant(
          of: find.byType(StatusBadge),
          matching: find.byType(Container),
        )
        .first,
  );

  return (container.decoration as BoxDecoration).color!;
}

Color _foregroundColor(WidgetTester tester, String label) {
  return tester.widget<Text>(find.text(label)).style!.color!;
}

void main() {
  group('StatusBadge tidak mengikuti Custom Theme', () {
    for (final palette in ThemePalette.available) {
      for (final isDark in [false, true]) {
        final status = isDark ? AppStatusColors.dark : AppStatusColors.light;
        final theme = buildPaletteAppTheme(palette, isDark: isDark);
        final mode = isDark ? 'dark' : 'light';

        testWidgets(
          '${palette.key} $mode: aman tetap hijau, peringatan amber, bahaya merah',
          (tester) async {
            await _pumpBadge(
              tester,
              theme: theme,
              tone: DataLimitTone.safe,
              label: 'Aman',
            );

            expect(_backgroundColor(tester), status.safeBackground);
            expect(_foregroundColor(tester, 'Aman'), status.safe);

            await _pumpBadge(
              tester,
              theme: theme,
              tone: DataLimitTone.warning,
              label: 'Hampir',
            );

            expect(_backgroundColor(tester), status.warningBackground);
            expect(_foregroundColor(tester, 'Hampir'), status.warning);

            await _pumpBadge(
              tester,
              theme: theme,
              tone: DataLimitTone.danger,
              label: 'Mencapai',
            );

            expect(_backgroundColor(tester), status.dangerBackground);
            expect(_foregroundColor(tester, 'Mencapai'), status.danger);
          },
        );
      }
    }

    testWidgets('status tidak diketahui memakai warna netral', (tester) async {
      await _pumpBadge(
        tester,
        theme: buildPaletteAppTheme(
          ThemePalette.fromKey('CYBER_NEON'),
          isDark: false,
        ),
        tone: DataLimitTone.unknown,
        label: '—',
      );

      expect(_backgroundColor(tester), AppStatusColors.light.neutralBackground);
      expect(_foregroundColor(tester, '—'), AppStatusColors.light.neutral);
    });

    testWidgets('warna brand tetap mengikuti palet pengguna', (tester) async {
      final palette = ThemePalette.fromKey('SYNTHWAVE');

      await _pumpBadge(
        tester,
        theme: buildPaletteAppTheme(palette, isDark: false),
        tone: DataLimitTone.safe,
        label: 'Aman',
      );

      final context = tester.element(find.byType(StatusBadge));

      expect(Theme.of(context).colorScheme.primary, palette.light.primary);
      expect(AppStatusColors.of(context).safe, AppStatusColors.light.safe);
      expect(
        AppStatusColors.of(context).safe,
        isNot(palette.light.primary),
        reason: 'warna status tidak boleh berasal dari palet',
      );
    });
  });
}
