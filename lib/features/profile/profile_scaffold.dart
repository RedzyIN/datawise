// Kerangka visual halaman profil agar Profil, Edit Akun, dan Ganti Password
// konsisten dengan kartu Dashboard (radius, border, dan shadow yang sama).
import 'package:flutter/material.dart';

import '../../core/theme.dart';
import '../../shared/widgets/simple_page_header.dart';

const double _k = 1.2;
double _u(double value) => value * _k;

BoxDecoration profileCardDecoration(AppPageColors pal) {
  return BoxDecoration(
    color: pal.surface,
    borderRadius: BorderRadius.circular(_u(14)),
    border: Border.all(color: pal.line),
    boxShadow: pal.isDark
        ? null
        : [
            BoxShadow(
              color: pal.primary.withValues(alpha: 0.08),
              blurRadius: 14,
              offset: const Offset(0, 4),
            ),
          ],
  );
}

class ProfileScaffold extends StatelessWidget {
  const ProfileScaffold({super.key, required this.title, required this.child});

  final String title;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final pal = AppPageColors.of(context);

    return Scaffold(
      body: Container(
        decoration: BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [pal.background, pal.backgroundEnd],
          ),
        ),
        child: SafeArea(
          child: Column(
            children: [
              // Header sederhana: halaman pengelolaan akun tidak menampilkan
              // avatar, nama pengguna, lonceng, atau dropdown akun.
              SimplePageHeader(
                title: title,
                onBack: () => Navigator.maybePop(context),
              ),
              Expanded(
                child: SingleChildScrollView(
                  padding: EdgeInsets.fromLTRB(_u(14), _u(4), _u(14), _u(24)),
                  child: child,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
