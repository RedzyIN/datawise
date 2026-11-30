// Dialog autentikasi ulang untuk operasi sensitif Firebase.
//
// Password hanya berada di memori selama dialog terbuka dan tidak pernah
// disimpan ke SQLite, SharedPreferences, atau log.
import 'package:flutter/material.dart';

Future<String?> askCurrentPassword(
  BuildContext context, {
  String reason =
      'Sesi sudah terlalu lama. Masukkan password saat ini untuk melanjutkan.',
}) {
  final controller = TextEditingController();

  return showDialog<String>(
    context: context,
    builder: (dialogContext) {
      return AlertDialog(
        title: const Text('Konfirmasi password'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text('$reason Password tidak disimpan.'),
            const SizedBox(height: 14),
            TextField(
              controller: controller,
              obscureText: true,
              autofocus: true,
              decoration: const InputDecoration(labelText: 'Password saat ini'),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext),
            child: const Text('Batal'),
          ),
          ElevatedButton(
            onPressed: () => Navigator.pop(dialogContext, controller.text),
            child: const Text('Lanjutkan'),
          ),
        ],
      );
    },
  );
}
