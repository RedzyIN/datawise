// Kerangka visual halaman profil agar Profil, Edit Akun, dan Ganti Password
// konsisten dengan kartu Dashboard (radius, border, dan shadow yang sama).
import 'package:flutter/material.dart';

import '../../core/theme.dart';
import '../../shared/widgets/datawise_header.dart';

const double _k = 1.2;
double _u(double value) => value * _k;

BoxDecoration profileCardDecoration(AppPageColors pal) {
  return BoxDecoration(
    color: pal.surface,
    borderRadius: BorderRadius.circular(_u(14)),
    border: Border.all(color: pal.line),
    boxShadow: pal.isDark
        ? null
        : const [
            BoxShadow(
              color: Color(0x0F00695C),
              blurRadius: 14,
              offset: Offset(0, 4),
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
              DatawiseHeader(
                pageLabel: title,
                onBack: () => Navigator.pop(context),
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
