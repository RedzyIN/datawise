// MILIK ARSITEK. firebase_options.dart dibuat oleh `flutterfire configure`.
// Integrasi ThemeProvider untuk Light/Dark Mode dan pilihan palet warna.

import 'dart:async';

import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:provider/single_child_widget.dart';

import 'core/app_providers.dart';
import 'core/routes.dart';
import 'core/theme.dart';
import 'core/theme_provider.dart';
import 'features/auth/auth_provider.dart';
import 'features/schedule/usage_schedule_provider.dart';
import 'firebase_options.dart';
import 'services/data_limit_background_service.dart';
import 'services/package_reminder_service.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

  await Firebase.initializeApp(options: DefaultFirebaseOptions.currentPlatform);

  runApp(const DatawiseApp());

  // Pemeriksaan Data Limit Warning di latar belakang (Android). Dijadwalkan
  // setelah aplikasi tampil agar pembukaan tidak menunggu platform channel
  // WorkManager; `schedule()` juga melakukan inisialisasi dan menelan
  // kegagalannya.
  unawaited(DataLimitBackgroundScheduler.schedule());
}

class DatawiseApp extends StatefulWidget {
  const DatawiseApp({super.key});

  @override
  State<DatawiseApp> createState() => _DatawiseAppState();
}

class _DatawiseAppState extends State<DatawiseApp> {
  late final List<SingleChildWidget> _providers = buildAppProviders();

  @override
  Widget build(BuildContext context) {
    return MultiProvider(providers: _providers, child: const _ThemeModeApp());
  }
}

class _ThemeModeApp extends StatefulWidget {
  const _ThemeModeApp();

  @override
  State<_ThemeModeApp> createState() => _ThemeModeAppState();
}

class _ThemeModeAppState extends State<_ThemeModeApp> {
  String? _lastUid;
  bool _sessionSynced = false;

  /// Memuat state yang bergantung pada akun: tema dan pengingat jadwal.
  ///
  /// Pengingat didaftarkan ulang setiap sesi dimulai (aplikasi dibuka, akun
  /// berganti, atau izin notifikasi baru diberikan) tanpa menunggu halaman
  /// Jadwal Penggunaan dibuka. Scheduled notification sendiri tetap disimpan
  /// Android, sehingga pengingat tetap berbunyi saat aplikasi ditutup.
  void _syncSession(String? uid) {
    if (_sessionSynced && uid == _lastUid) return;

    _sessionSynced = true;
    _lastUid = uid;

    WidgetsBinding.instance.addPostFrameCallback((_) async {
      if (!mounted) return;

      final themeProvider = context.read<ThemeProvider>();
      final scheduleProvider = context.read<UsageScheduleProvider>();
      final packageReminders = context.read<PackageReminderService>();

      await themeProvider.loadForUser(uid);

      if (uid == null) return;

      await scheduleProvider.loadForUser(uid);

      // Pengingat masa aktif paket didaftarkan ulang setiap sesi dimulai.
      try {
        await packageReminders.syncForUser(uid);
      } catch (error) {
        debugPrint('[DATAWISE] gagal menyelaraskan pengingat paket: $error');
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    return Consumer<AuthProvider>(
      builder: (context, auth, child) {
        _syncSession(auth.currentUser?.uid);

        return Consumer<ThemeProvider>(
          builder: (context, themeProvider, child) {
            return MaterialApp(
              title: 'DATAWISE',
              debugShowCheckedModeBanner: false,

              // Tema Light mengikuti palet yang dipilih.
              theme: buildPaletteAppTheme(themeProvider.palette, isDark: false),

              // Tema Dark mengikuti palet yang dipilih.
              darkTheme: buildPaletteAppTheme(
                themeProvider.palette,
                isDark: true,
              ),

              themeMode: themeProvider.themeMode,
              initialRoute: Routes.gate,
              routes: appRoutes,
            );
          },
        );
      },
    );
  }
}
