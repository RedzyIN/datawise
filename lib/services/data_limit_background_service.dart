// Evaluasi Data Limit Warning dan Smart Alerts di luar UI (Android WorkManager).
//
// Alur normal tetap: UI -> Provider -> Service -> Repository.
// Worker menjalankan jalur evaluasi yang sama tanpa UI, memakai repository
// SQLite yang sama sehingga AlertLog dan deduplikasi tetap konsisten.
//
// Batasan Android:
// - WorkManager periodik memiliki interval minimum 15 menit.
// - Eksekusi bersifat best-effort, bukan jaminan tepat setiap 15 menit.
// - Worker menggunakan data penggunaan terakhir yang sudah tersimpan di SQLite.
// - Worker tidak membaca statistik perangkat secara langsung.
// - Tidak ada tindakan untuk memutus atau mengubah koneksi internet.

import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:workmanager/workmanager.dart';

import '../models/models.dart';
import '../repositories/repositories.dart';
import 'alert_service.dart';
import 'data_limit_service.dart';
import 'local_notification_service.dart';

/// Nama tugas yang dikirim ke Workmanager.
const String dataLimitPeriodicTaskName = 'datawiseDataLimitCheck';

/// Nama unik pekerjaan periodik.
const String dataLimitPeriodicUniqueName = 'datawise-data-limit-periodic';

/// Interval minimum pemeriksaan berkala.
const Duration dataLimitCheckFrequency = Duration(minutes: 15);

/// Titik masuk isolate background.
@pragma('vm:entry-point')
void dataLimitBackgroundDispatcher() {
  Workmanager().executeTask((taskName, inputData) async {
    if (taskName != dataLimitPeriodicTaskName) return true;

    WidgetsFlutterBinding.ensureInitialized();

    try {
      await DataLimitBackgroundRunner.run();
    } catch (error) {
      debugPrint('Pemeriksaan alert background gagal: $error');
    }

    return true;
  });
}

/// Menjalankan evaluasi alert untuk seluruh paket aktif.
class DataLimitBackgroundRunner {
  const DataLimitBackgroundRunner._();

  /// Menggunakan repository SQLite produksi.
  ///
  /// Satu instance repository dan notifikasi dipakai bersama oleh
  /// DataLimitService dan AlertService.
  static Future<void> run() async {
    final packageRepo = SqlitePackageRepository();
    final usageRepo = SqliteUsageRepository();
    final alertRepo = SqliteAlertRepository();
    final settingsRepo = SqliteSettingsRepository();
    final categoryRepo = SqliteQuotaCategoryRepository();
    final dataLimitRepo = SqliteDataLimitRepository();

    final notificationService = FlutterLocalNotificationService();

    final dataLimitService = DataLimitService(
      dataLimitRepo,
      usageRepo,
      alertRepo,
      settingsRepo,
      notificationService,
    );

    final alertService = AlertServiceImpl(
      alertRepo,
      settingsRepo,
      categoryRepo: categoryRepo,
      usageRepo: usageRepo,
      sink: LocalNotificationSink(notificationService),
    );

    await evaluate(
      packageRepo: packageRepo,
      dataLimitService: dataLimitService,
      alertService: alertService,
    );
  }

  /// Evaluasi untuk setiap paket aktif.
  ///
  /// [alertService] menjalankan Smart Alerts yang sudah tersedia.
  /// [dataLimitService] menjalankan Data Limit Warning.
  ///
  /// Urutan evaluasi mengikuti Dashboard: Smart Alerts lebih dahulu,
  /// kemudian Data Limit Warning. Keduanya menggunakan dedupe key yang sama
  /// untuk jenis alert dan tanggal yang sama.
  ///
  /// Mengembalikan jumlah paket aktif yang dievaluasi.
  static Future<int> evaluate({
    required PackageRepository packageRepo,
    required DataLimitService dataLimitService,
    AlertService? alertService,
    DateTime? now,
  }) async {
    final triggeredAt = now ?? DateTime.now();
    final today = dateOnly(triggeredAt);

    final activePackages = await packageRepo.getActivePackages();
    var evaluated = 0;

    for (final package in activePackages) {
      final packageId = package.id;

      if (packageId == null || packageId.isEmpty) continue;

      final usedBytes = await dataLimitService.usedBytesOn(packageId, today);

      final plannerResult = await dataLimitService.plannerResultFor(
        package,
        now: triggeredAt,
      );

      // Evaluasi Smart Alerts, termasuk pengingat masa aktif dan sisa
      // kuota utama. Kegagalan jalur ini tidak menghentikan Data Limit Warning.
      if (alertService != null) {
        try {
          await alertService.evaluateAndNotify(
            package.userId,
            package,
            plannerResult,
          );
        } catch (error) {
          debugPrint('Smart Alert background gagal: $error');
        }
      }

      // Evaluasi Data Limit Warning menggunakan data yang sama.
      try {
        await dataLimitService.evaluateAndNotify(
          packageId: packageId,
          userId: package.userId,
          usedBytes: usedBytes,
          plannerResult: plannerResult,
          now: triggeredAt,
        );
      } catch (error) {
        debugPrint('Data Limit Warning background gagal: $error');
      }

      evaluated++;
    }

    return evaluated;
  }
}

/// Pendaftaran pekerjaan periodik.
class DataLimitBackgroundScheduler {
  const DataLimitBackgroundScheduler._();

  static bool _initialized = false;

  static Future<void> initialize() async {
    if (kIsWeb || !Platform.isAndroid || _initialized) return;

    try {
      await Workmanager().initialize(dataLimitBackgroundDispatcher);
      _initialized = true;
    } catch (error) {
      debugPrint('Workmanager gagal diinisialisasi: $error');
    }
  }

  /// Mendaftarkan pemeriksaan periodik.
  /// Pekerjaan yang sudah terdaftar tetap dipertahankan.
  static Future<void> schedule() async {
    await initialize();

    if (kIsWeb || !Platform.isAndroid) return;

    try {
      await Workmanager().registerPeriodicTask(
        dataLimitPeriodicUniqueName,
        dataLimitPeriodicTaskName,
        frequency: dataLimitCheckFrequency,
        constraints: Constraints(),
        existingWorkPolicy: ExistingPeriodicWorkPolicy.keep,
      );
    } catch (error) {
      debugPrint('Gagal menjadwalkan pemeriksaan batas data: $error');
    }
  }

  /// Menghentikan pemeriksaan periodik.
  static Future<void> cancel() async {
    if (kIsWeb || !Platform.isAndroid) return;

    try {
      await Workmanager().cancelByUniqueName(dataLimitPeriodicUniqueName);
    } catch (error) {
      debugPrint('Gagal menghentikan pemeriksaan batas data: $error');
    }
  }
}
