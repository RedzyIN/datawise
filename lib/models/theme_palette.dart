import 'package:flutter/material.dart';

/// Model warna untuk satu mode tampilan.
class ThemePaletteColors {
  final Color primary;
  final Color secondary;
  final Color accent;
  final Color background;
  final Color surface;
  final Color text;

  const ThemePaletteColors({
    required this.primary,
    required this.secondary,
    required this.accent,
    required this.background,
    required this.surface,
    required this.text,
  });
}

/// Model satu palet yang memiliki konfigurasi Light dan Dark.
///
/// TEAL adalah identitas dan palet bawaan DATAWISE. Palet lain adalah pilihan
/// kustom pengguna dan tidak menggantikan identitas tersebut.
class ThemePalette {
  final String key;
  final String name;
  final String description;
  final ThemePaletteColors light;
  final ThemePaletteColors dark;

  const ThemePalette({
    required this.key,
    required this.name,
    required this.description,
    required this.light,
    required this.dark,
  });

  /// Semua pilihan palet yang tersedia di DATAWISE.
  static const List<ThemePalette> available = [
    // Palet bawaan: teal di atas off-white (light) dan charcoal (dark).
    ThemePalette(
      key: 'TEAL',
      name: 'Teal Default',
      description: 'Teal dengan latar off-white dan charcoal',
      light: ThemePaletteColors(
        primary: Color(0xFF00796F),
        secondary: Color(0xFF00695C),
        accent: Color(0xFF26A69A),
        background: Color(0xFFEAF9F6),
        surface: Color(0xFFFFFFFF),
        text: Color(0xFF073B3A),
      ),
      dark: ThemePaletteColors(
        primary: Color(0xFF31C9B8),
        secondary: Color(0xFF2BB7A8),
        accent: Color(0xFF2BB7A8),
        background: Color(0xFF0E1513),
        surface: Color(0xFF16201E),
        text: Color(0xFFF2F7F6),
      ),
    ),
    // Cyber Neon: cyan dan magenta neon di atas biru malam.
    ThemePalette(
      key: 'CYBER_NEON',
      name: 'Cyber Neon',
      description: 'Cyan dan magenta neon di atas biru malam',
      light: ThemePaletteColors(
        primary: Color(0xFF0E7490),
        secondary: Color(0xFF155E75),
        accent: Color(0xFFBE185D),
        background: Color(0xFFF4F8FC),
        surface: Color(0xFFFFFFFF),
        text: Color(0xFF0B1B2B),
      ),
      dark: ThemePaletteColors(
        primary: Color(0xFF22D3EE),
        secondary: Color(0xFF67E8F9),
        accent: Color(0xFFF472B6),
        background: Color(0xFF070B14),
        surface: Color(0xFF111827),
        text: Color(0xFFE6F1FF),
      ),
    ),
    // Bio Glow: hijau neon dan limau di atas hitam kehijauan.
    ThemePalette(
      key: 'BIO_GLOW',
      name: 'Bio Glow',
      description: 'Hijau neon dan limau di atas hitam kehijauan',
      light: ThemePaletteColors(
        primary: Color(0xFF047857),
        secondary: Color(0xFF065F46),
        accent: Color(0xFFA3E635),
        background: Color(0xFFF5FFF8),
        surface: Color(0xFFFFFFFF),
        text: Color(0xFF052E1C),
      ),
      dark: ThemePaletteColors(
        primary: Color(0xFF39FF88),
        secondary: Color(0xFF00E5C3),
        accent: Color(0xFFE8FF47),
        background: Color(0xFF030806),
        surface: Color(0xFF0C1511),
        text: Color(0xFFE8FFF1),
      ),
    ),
    // Synthwave: ungu dan magenta dengan aksen cyan.
    ThemePalette(
      key: 'SYNTHWAVE',
      name: 'Synthwave',
      description: 'Ungu dan magenta dengan aksen cyan ala synthwave',
      light: ThemePaletteColors(
        primary: Color(0xFFA21C74),
        secondary: Color(0xFF6D28D9),
        accent: Color(0xFF0891B2),
        background: Color(0xFFFFF5FC),
        surface: Color(0xFFFFFFFF),
        text: Color(0xFF2E1038),
      ),
      dark: ThemePaletteColors(
        primary: Color(0xFFFF71CE),
        secondary: Color(0xFFB794FF),
        accent: Color(0xFF01CDFE),
        background: Color(0xFF140B26),
        surface: Color(0xFF22143D),
        text: Color(0xFFF8EFFF),
      ),
    ),
    // Retro Amber: amber hangat dan teal di atas cokelat tua.
    ThemePalette(
      key: 'RETRO_AMBER',
      name: 'Retro Amber',
      description: 'Amber hangat dan teal di atas cokelat tua',
      light: ThemePaletteColors(
        primary: Color(0xFF9A3412),
        secondary: Color(0xFF7C2D12),
        accent: Color(0xFF0F766E),
        background: Color(0xFFFBF1DC),
        surface: Color(0xFFFFF9EC),
        text: Color(0xFF3B2A18),
      ),
      dark: ThemePaletteColors(
        primary: Color(0xFFFFB000),
        secondary: Color(0xFFFF8C42),
        accent: Color(0xFF4ECDC4),
        background: Color(0xFF1A1208),
        surface: Color(0xFF2A1F10),
        text: Color(0xFFFFF1D0),
      ),
    ),
  ];

  /// Palet bawaan DATAWISE (identitas teal).
  static ThemePalette get defaultPalette => available.first;

  /// Key lama yang pernah tersimpan di `user_settings.palette_key`.
  ///
  /// Semua key lama diarahkan ke palet teal (identitas DATAWISE), termasuk
  /// palet yang sudah dihapus, agar pengguna lama tidak melihat tema yang tidak
  /// dikenal. Pemetaan hanya membaca; nilai database tidak diubah paksa.
  static const Map<String, String> _legacyKeys = {
    'BLUE': 'TEAL',
    'OCEAN': 'TEAL',
    'PURPLE': 'TEAL',
    'ORANGE': 'TEAL',
    'AMBER': 'TEAL',
    'YELLOW': 'TEAL',
    'RED': 'TEAL',
    'RED_ACCENT': 'TEAL',
    'YELLOW_GLOW': 'TEAL',
    'NEUTRAL': 'TEAL',
    'GREY': 'TEAL',
    'GRAY': 'TEAL',
  };

  /// Mengambil palet berdasarkan key dari database.
  ///
  /// Key yang tidak dikenal (termasuk key lama) dikembalikan ke palet teal.
  static ThemePalette fromKey(String? key) {
    final normalized = (key ?? '').trim().toUpperCase();
    if (normalized.isEmpty) return defaultPalette;

    final mapped = _legacyKeys[normalized] ?? normalized;

    for (final palette in available) {
      if (palette.key == mapped) {
        return palette;
      }
    }

    return defaultPalette;
  }
}
