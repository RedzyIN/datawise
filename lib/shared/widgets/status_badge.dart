// Badge status semantik DATAWISE.
//
// Warna badge diambil dari [AppStatusColors], bukan dari palet Custom Theme.
// Badge "Aman" harus tetap hijau, "Hampir" tetap amber, dan "Mencapai/
// Melebihi" tetap merah pada palet apa pun; hanya brand, permukaan, dan teks
// yang mengikuti palet pengguna.
import 'package:flutter/material.dart';

import '../../core/theme.dart';
import '../../services/dashboard_data_limit_calculator.dart';

class StatusBadge extends StatelessWidget {
  const StatusBadge({
    super.key,
    required this.label,
    this.dot = false,
    this.tone = DataLimitTone.unknown,
    this.scale = 1.0,
  });

  final String label;
  final bool dot;

  /// Nada status batas harian.
  final DataLimitTone tone;

  /// Pengali ukuran (dipakai Dashboard yang menggambar pada skala Figma).
  final double scale;

  @override
  Widget build(BuildContext context) {
    final status = AppStatusColors.of(context);

    final (Color background, Color foreground) = switch (tone) {
      DataLimitTone.safe => (status.safeBackground, status.safe),
      DataLimitTone.warning => (status.warningBackground, status.warning),
      DataLimitTone.danger => (status.dangerBackground, status.danger),
      DataLimitTone.unknown => (status.neutralBackground, status.neutral),
    };

    return Container(
      padding: EdgeInsets.symmetric(horizontal: 7 * scale, vertical: 3 * scale),
      decoration: BoxDecoration(
        color: background,
        borderRadius: BorderRadius.circular(20),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (dot) ...[
            Icon(Icons.circle, size: 5 * scale, color: foreground),
            SizedBox(width: 3 * scale),
          ],
          Text(
            label,
            style: TextStyle(
              color: foreground,
              fontSize: 7.5 * scale,
              fontWeight: FontWeight.w700,
            ),
          ),
        ],
      ),
    );
  }
}
