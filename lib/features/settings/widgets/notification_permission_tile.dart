// Status izin notifikasi Android yang sebenarnya, terpisah dari preferensi
// aplikasi (`notificationsEnabled`).
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../settings_provider.dart';

class NotificationPermissionTile extends StatefulWidget {
  const NotificationPermissionTile({super.key});

  @override
  State<NotificationPermissionTile> createState() =>
      _NotificationPermissionTileState();
}

class _NotificationPermissionTileState extends State<NotificationPermissionTile>
    with WidgetsBindingObserver {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);

    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      context.read<SettingsProvider>().refreshNotificationPermission();
    });
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    // Izin dapat diubah dari pengaturan sistem; periksa ulang saat kembali.
    if (state == AppLifecycleState.resumed && mounted) {
      context.read<SettingsProvider>().refreshNotificationPermission();
    }
  }

  @override
  Widget build(BuildContext context) {
    final settings = context.watch<SettingsProvider>();
    final allowed = settings.notificationsAllowed;
    final checking = settings.isCheckingNotificationPermission;

    return ListTile(
      leading: Icon(
        allowed
            ? Icons.notifications_active_outlined
            : Icons.notifications_off_outlined,
      ),
      title: const Text('Izin notifikasi Android'),
      subtitle: Text(
        allowed
            ? 'Diizinkan. Peringatan dapat tampil walaupun aplikasi ditutup.'
            : 'Belum diizinkan. Android tidak menampilkan notifikasi DATAWISE.',
      ),
      trailing: allowed
          ? (checking
                ? const SizedBox(
                    width: 18,
                    height: 18,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  )
                : const Icon(Icons.check_circle, semanticLabel: 'Diizinkan'))
          : TextButton(
              onPressed: checking
                  ? null
                  : settings.requestNotificationPermission,
              child: const Text('Izinkan'),
            ),
    );
  }
}
