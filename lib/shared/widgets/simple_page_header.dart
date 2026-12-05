// Header halaman sederhana: tombol kembali + judul.
//
// Dipakai halaman yang tidak membutuhkan header utama DATAWISE (avatar, nama
// pengguna, popup akun, lonceng) seperti pengelolaan profil dan form paket.
// Warna mengikuti tema aktif lewat AppPageColors.
import 'package:flutter/material.dart';

import '../../core/theme.dart';

const double _kHeaderScale = 1.2;

double _headerUnit(double value) => value * _kHeaderScale;

class SimplePageHeader extends StatelessWidget {
  const SimplePageHeader({
    super.key,
    required this.title,
    this.onBack,
    this.padding,
  });

  final String title;

  /// Bila null, tombol kembali memakai Navigator.maybePop.
  final VoidCallback? onBack;

  final EdgeInsetsGeometry? padding;

  @override
  Widget build(BuildContext context) {
    final pal = AppPageColors.of(context);

    return Padding(
      padding:
          padding ??
          EdgeInsets.fromLTRB(
            _headerUnit(12),
            _headerUnit(10),
            _headerUnit(12),
            _headerUnit(5),
          ),
      child: Row(
        children: [
          IconButton(
            key: const ValueKey('page-header-back'),
            onPressed: onBack ?? () => Navigator.maybePop(context),
            tooltip: 'Kembali',
            visualDensity: VisualDensity.compact,
            padding: EdgeInsets.all(_headerUnit(4)),
            constraints: const BoxConstraints(),
            icon: Icon(
              Icons.arrow_back_rounded,
              color: pal.ink,
              size: _headerUnit(15),
            ),
          ),
          SizedBox(width: _headerUnit(4)),
          Expanded(
            child: Text(
              title,
              key: const ValueKey('page-header-title'),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                color: pal.ink,
                fontWeight: FontWeight.w800,
                fontSize: _headerUnit(15),
                letterSpacing: .2,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
