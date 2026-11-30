// Dialog konfirmasi logout bersama.
//
// Dipakai oleh popup avatar di header dan halaman Pengaturan agar hanya ada
// satu perilaku konfirmasi logout di seluruh aplikasi.
import 'package:flutter/material.dart';

import '../../core/theme.dart';
import 'auth_provider.dart';

Future<void> showLogoutConfirmation(
  BuildContext context,
  AuthProvider auth,
) async {
  final pal = AppPageColors.of(context);

  final result = await showDialog<bool>(
    context: context,
    builder: (dialogContext) {
      return AlertDialog(
        title: const Text('Keluar dari akun?'),
        content: const Text(
          'Apakah kamu yakin ingin keluar dari akun DATAWISE?',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: const Text('Batal'),
          ),
          ElevatedButton(
            onPressed: () => Navigator.pop(dialogContext, true),
            child: Text('Keluar', style: TextStyle(color: pal.danger)),
          ),
        ],
      );
    },
  );

  if (result != true || !context.mounted) return;

  // Logout hanya mengakhiri sesi Firebase. Data SQLite milik akun tetap utuh.
  await auth.logout();

  if (!context.mounted) return;

  final message = auth.errorMessage;
  if (message != null) {
    ScaffoldMessenger.of(context)
        .showSnackBar(SnackBar(content: Text(message)));
  }
}
