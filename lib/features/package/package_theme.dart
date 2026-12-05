import 'package:flutter/material.dart';

import '../../core/theme.dart';
import '../../models/models.dart';

/// Palet Light Theme develop untuk halaman Paket.
///
/// Konstanta ini dipertahankan agar tidak merusak komponen
/// lain yang mungkin masih menggunakannya.
abstract final class PkgColors {
  static const bg = Color(0xFFE9FAF7);
  static const primary = Color(0xFF0F766E);
  static const accent = Color(0xFF8CE8DC);
  static const field = Color(0xFFDDF6F2);
  static const chip = Color(0xFFCBEEE9);
  static const text = Color(0xFF0B2B29);
  static const muted = Color(0xFF587371);
  static const avatar = Color(0xFF9BB3B0);

  static const danger = Color(0xFFC62828);
  static const dangerBg = Color(0xFFFFDAD6);

  // Badge peringatan (hampir mencapai batas).
  static const warning = Color(0xFFB26A00);
  static const warningBg = Color(0xFFFFF0D9);

  // Badge status paket.
  static const expiredFg = Color(0xFFB3261E);
  static const expiredBg = Color(0xFFFFDAD6);
  static const archivedFg = Color(0xFF5F6B69);
  static const archivedBg = Color(0xFFE2E7E6);
}

/// Warna halaman Paket yang mengikuti tema global DATAWISE.
class PkgPalette {
  const PkgPalette({
    required this.bg,
    required this.card,
    required this.primary,
    required this.onPrimary,
    required this.accent,
    required this.field,
    required this.chip,
    required this.text,
    required this.muted,
    required this.avatar,
    required this.onAvatar,
    required this.danger,
    required this.dangerBg,
    required this.warning,
    required this.warningBg,
    required this.expiredFg,
    required this.expiredBg,
    required this.archivedFg,
    required this.archivedBg,
  });

  /// Mengambil warna berdasarkan palet dan mode tema aktif.
  ///
  /// Warna berasal dari ThemeData yang dibuat oleh
  /// buildPaletteAppTheme() di core/theme.dart.
  static PkgPalette of(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final page = AppPageColors.of(context);
    // Warna status memakai token semantik agar tidak ikut berubah mengikuti
    // Custom Theme pengguna.
    final status = AppStatusColors.of(context);

    return PkgPalette(
      bg: page.background,
      card: scheme.surface,
      primary: scheme.primary,
      onPrimary: scheme.onPrimary,
      accent: page.surfaceAccent,
      field: page.surfaceAlt,
      chip: page.mint,
      text: page.ink,
      muted: page.muted,
      avatar: page.avatarBg,
      onAvatar: page.isDark ? page.ink : Colors.white,
      danger: status.danger,
      dangerBg: status.dangerBackground,
      warning: status.warning,
      warningBg: status.warningBackground,
      expiredFg: status.danger,
      expiredBg: status.dangerBackground,
      archivedFg: page.muted,
      archivedBg: page.surfaceAlt,
    );
  }

  /// Palet lama dipertahankan untuk kompatibilitas.
  /// Widget baru sebaiknya menggunakan PkgPalette.of(context).
  static const light = PkgPalette(
    bg: PkgColors.bg,
    card: Colors.white,
    primary: PkgColors.primary,
    onPrimary: Colors.white,
    accent: PkgColors.accent,
    field: PkgColors.field,
    chip: PkgColors.chip,
    text: PkgColors.text,
    muted: PkgColors.muted,
    avatar: PkgColors.avatar,
    onAvatar: Colors.white70,
    danger: PkgColors.danger,
    dangerBg: PkgColors.dangerBg,
    warning: PkgColors.warning,
    warningBg: PkgColors.warningBg,
    expiredFg: PkgColors.expiredFg,
    expiredBg: PkgColors.expiredBg,
    archivedFg: PkgColors.archivedFg,
    archivedBg: PkgColors.archivedBg,
  );

  static const dark = PkgPalette(
    bg: AppPalette.latarGelap,
    card: AppPalette.surfaceGelap,
    primary: AppPalette.tealTerang,
    onPrimary: AppPalette.inkGelap,
    accent: Color(0xFF1B2F2B),
    field: AppPalette.surfaceTinggi,
    chip: Color(0xFF243733),
    text: AppPalette.teksGelap,
    muted: AppPalette.teksMutedGelap,
    avatar: Color(0xFF33403D),
    onAvatar: Color(0xFFD9E4E1),
    danger: AppPalette.errorGelap,
    dangerBg: Color(0xFF4A1F1C),
    warning: Color(0xFFFFB74D),
    warningBg: Color(0xFF3A2C14),
    expiredFg: AppPalette.errorGelap,
    expiredBg: Color(0xFF4A1F1C),
    archivedFg: Color(0xFFB6C2BF),
    archivedBg: Color(0xFF26332F),
  );

  final Color bg;
  final Color card;
  final Color primary;
  final Color onPrimary;
  final Color accent;
  final Color field;
  final Color chip;
  final Color text;
  final Color muted;
  final Color avatar;
  final Color onAvatar;
  final Color danger;
  final Color dangerBg;
  final Color warning;
  final Color warningBg;
  final Color expiredFg;
  final Color expiredBg;
  final Color archivedFg;
  final Color archivedBg;
}

/// Avatar profil di app bar.
class PkgAvatar extends StatelessWidget {
  const PkgAvatar({super.key, this.onTap, this.size = 36});

  final VoidCallback? onTap;
  final double size;

  @override
  Widget build(BuildContext context) {
    final pal = PkgPalette.of(context);

    return InkWell(
      customBorder: const CircleBorder(),
      onTap: onTap,
      child: Container(
        width: size,
        height: size,
        decoration: BoxDecoration(color: pal.avatar, shape: BoxShape.circle),
        clipBehavior: Clip.antiAlias,
        child: Align(
          alignment: Alignment.bottomCenter,
          child: Icon(Icons.person, size: size * 0.9, color: pal.onAvatar),
        ),
      ),
    );
  }
}

/// App bar halaman: tombol kembali + judul.
///
/// Header ini sengaja tidak menampilkan avatar profil karena dipakai halaman
/// form/detail yang bukan halaman utama.
class PkgAppBar extends StatelessWidget implements PreferredSizeWidget {
  const PkgAppBar({super.key, required this.title});

  final String title;

  @override
  Size get preferredSize => const Size.fromHeight(56);

  @override
  Widget build(BuildContext context) {
    final pal = PkgPalette.of(context);

    return Material(
      color: pal.bg,
      elevation: 0,
      child: SafeArea(
        bottom: false,
        child: SizedBox(
          height: 56,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 12),
            child: Row(
              children: [
                IconButton(
                  onPressed: () => Navigator.maybePop(context),
                  icon: Icon(Icons.arrow_back, color: pal.text),
                ),
                const SizedBox(width: 2),
                Expanded(
                  child: Text(
                    title,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 18,
                      fontWeight: FontWeight.w700,
                      color: pal.text,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// Kartu bersudut membulat sesuai tema.
class PkgCard extends StatelessWidget {
  const PkgCard({
    super.key,
    required this.child,
    this.padding = const EdgeInsets.all(14),
    this.margin = EdgeInsets.zero,
  });

  final Widget child;
  final EdgeInsetsGeometry padding;
  final EdgeInsetsGeometry margin;

  @override
  Widget build(BuildContext context) {
    final pal = PkgPalette.of(context);
    final page = AppPageColors.of(context);

    return Container(
      margin: margin,
      padding: padding,
      decoration: BoxDecoration(
        color: pal.card,
        borderRadius: BorderRadius.circular(18),
        boxShadow: page.isDark
            ? null
            : [
                BoxShadow(
                  color: pal.primary.withValues(alpha: 0.08),
                  blurRadius: 10,
                  offset: const Offset(0, 3),
                ),
              ],
      ),
      child: child,
    );
  }
}

/// Pil kecil untuk label.
class PkgPill extends StatelessWidget {
  const PkgPill(
    this.label, {
    super.key,
    this.bg,
    this.fg,
    this.icon,
    this.dot = false,
  });

  final String label;
  final Color? bg;
  final Color? fg;
  final IconData? icon;
  final bool dot;

  @override
  Widget build(BuildContext context) {
    final pal = PkgPalette.of(context);
    final background = bg ?? pal.accent;
    final foreground = fg ?? pal.primary;

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
      decoration: BoxDecoration(
        color: background,
        borderRadius: BorderRadius.circular(999),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (dot) ...[
            Container(
              width: 7,
              height: 7,
              decoration: BoxDecoration(
                color: foreground,
                shape: BoxShape.circle,
              ),
            ),
            const SizedBox(width: 6),
          ],
          if (icon != null) ...[
            Icon(icon, size: 14, color: foreground),
            const SizedBox(width: 5),
          ],
          Flexible(
            child: Text(
              label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                color: foreground,
                fontWeight: FontWeight.w700,
                fontSize: 11,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// Badge status paket.
///
/// Status diambil dari [resolvePackageLifecycle] sehingga badge, daftar paket,
/// riwayat, dan detail paket selalu konsisten. [usedBytes] adalah pemakaian
/// efektif paket; wajib diisi agar status "Kuota Habis" dapat ditentukan.
class PkgStatusPill extends StatelessWidget {
  const PkgStatusPill(this.package, {super.key, this.usedBytes = 0});

  final DataPackage package;
  final int usedBytes;

  PackageLifecycle get lifecycle =>
      resolvePackageLifecycle(package, usedBytes: usedBytes);

  static String labelOf(DataPackage p, {int usedBytes = 0}) =>
      resolvePackageLifecycle(p, usedBytes: usedBytes).label;

  @override
  Widget build(BuildContext context) {
    final pal = PkgPalette.of(context);

    final Color bg;
    final Color fg;

    switch (lifecycle) {
      case PackageLifecycle.archived:
        bg = pal.archivedBg;
        fg = pal.archivedFg;
      case PackageLifecycle.expired:
        bg = pal.expiredBg;
        fg = pal.expiredFg;
      case PackageLifecycle.quotaExhausted:
        bg = pal.warningBg;
        fg = pal.warning;
      case PackageLifecycle.active:
        bg = pal.accent;
        fg = pal.primary;
      case PackageLifecycle.notStarted:
      case PackageLifecycle.inactive:
        bg = pal.chip;
        fg = pal.primary;
    }

    return PkgPill(lifecycle.label, bg: bg, fg: fg);
  }
}

/// Kotak ikon (persegi membulat).
class PkgIconBox extends StatelessWidget {
  const PkgIconBox(this.icon, {super.key, this.size = 44, this.bg});

  final IconData icon;
  final double size;
  final Color? bg;

  @override
  Widget build(BuildContext context) {
    final pal = PkgPalette.of(context);

    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        color: bg ?? pal.accent,
        borderRadius: BorderRadius.circular(14),
      ),
      child: Icon(icon, color: pal.primary, size: size * 0.5),
    );
  }
}
