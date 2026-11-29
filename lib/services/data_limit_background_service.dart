// Evaluasi Data Limit Warning dan Smart Alerts di luar UI (Android WorkManager).
//
// Alur normal tetap: UI -> Provider -> Service -> Repository.
// Worker menjalankan jalur evaluasi yang sama tanpa UI, memakai repository
// SQLite yang sama sehingga AlertLog dan deduplikasi tetap konsisten.
//
// AKAR MASALAH NOTIFIKASI "HANYA MUNCUL SAAT APLIKASI DIBUKA" (diperbaiki):
// 1. Worker dahulu hanya membaca baris usage_records yang sudah tersimpan.
//    Ketika aplikasi ditutup tidak ada sinkronisasi, sehingga penggunaan baru
//    tidak pernah terlihat dan ambang 80%/100% tidak pernah terpicu.
//    Sekarang worker membaca NetworkStats lebih dulu (sinkronisasi yang sama
//    dengan Dashboard) sebelum mengevaluasi alert.
// 2. Channel 'datawise/usage' dahulu hanya didaftarkan di MainActivity,
//    sehingga tidak ada pada engine background WorkManager. Channel kini
//    bagian dari plugin `datawise_usage_stats` dan ikut terpasang di engine
//    background.
//
// Batasan Android yang tetap berlaku:
// - WorkManager periodik memiliki interval minimum 15 menit dan eksekusinya
//   best-effort; Android dapat menundanya (Doze/battery optimization).
// - Notifikasi karena perubahan pemakaian tidak real-time; jeda tercepat
//   kurang lebih satu interval WorkManager.
// - Worker tidak memutus atau mengubah koneksi internet.

import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:workmanager/workmanager.dart';

import '../models/models.dart';
import '../repositories/repositories.dart';
import 'alert_service.dart';
import 'app_usage_sync_service.dart';
import 'data_limit_service.dart';
import 'local_notification_service.dart';
import 'usage/usage_classification_service.dart';
import 'usage_service.dart';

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
      final report = await DataLimitBackgroundRunner.run();

      // Logcat: berguna saat memverifikasi eksekusi background di perangkat.
      debugPrint('[DATAWISE background] ${report.summary}');
    } catch (error, stack) {
      // Kegagalan background tidak boleh membuat aplikasi crash.
      debugPrint('[DATAWISE background] gagal: $error');
      debugPrintStack(stackTrace: stack, label: '[DATAWISE background]');
    }

    // Pekerjaan dianggap selesai agar WorkManager tidak mengulang terus-menerus;
    // kegagalan per paket sudah dicatat pada laporan.
    return true;
  });
}

/// Hasil satu siklus pemeriksaan background.
class BackgroundRunResult {
  const BackgroundRunResult({
    this.packagesEvaluated = 0,
    this.packagesSynced = 0,
    this.syncFailures = 0,
    this.permissionGranted = false,
    this.errorMessage,
  });

  /// Jumlah paket aktif yang dievaluasi alert-nya.
  final int packagesEvaluated;

  /// Jumlah paket yang pemakaiannya berhasil disegarkan dari Android.
  final int packagesSynced;

  /// Jumlah paket yang sinkronisasinya gagal/tidak menghasilkan data baru.
  final int syncFailures;

  /// Apakah Usage Access diizinkan saat pemeriksaan berjalan.
  final bool permissionGranted;

  final String? errorMessage;

  String get summary {
    final permission = permissionGranted ? 'izin aktif' : 'izin belum ada';
    final error = errorMessage == null ? '' : ' · $errorMessage';

    return 'paket=$packagesEvaluated, sinkron=$packagesSynced, '
        'gagal_sinkron=$syncFailures, $permission$error';
  }
}

/// Dependency worker background, dapat diganti pada pengujian.
class BackgroundServices {
  const BackgroundServices({
    required this.packageRepository,
    required this.usageRepository,
    required this.alertRepository,
    required this.settingsRepository,
    required this.categoryRepository,
    required this.ruleRepository,
    required this.dataLimitRepository,
    required this.notifications,
    required this.usageService,
    required this.syncService,
    required this.alertService,
    required this.dataLimitService,
  });

  /// Rangkaian produksi: seluruh repository SQLite dan service yang sama
  /// dengan aplikasi UI.
  factory BackgroundServices.production() {
    final packageRepo = SqlitePackageRepository();
    final usageRepo = SqliteUsageRepository();
    final alertRepo = SqliteAlertRepository();
    final settingsRepo = SqliteSettingsRepository();
    final categoryRepo = SqliteQuotaCategoryRepository();
    final ruleRepo = SqliteClassificationRuleRepository();
    final dataLimitRepo = SqliteDataLimitRepository();

    final notifications = FlutterLocalNotificationService();
    final usageService = UsageServiceImpl();
    final classificationService = UsageClassificationService(
      ruleRepository: ruleRepo,
      categoryRepository: categoryRepo,
      usageRepository: usageRepo,
    );

    return BackgroundServices(
      packageRepository: packageRepo,
      usageRepository: usageRepo,
      alertRepository: alertRepo,
      settingsRepository: settingsRepo,
      categoryRepository: categoryRepo,
      ruleRepository: ruleRepo,
      dataLimitRepository: dataLimitRepo,
      notifications: notifications,
      usageService: usageService,
      syncService: AppUsageSyncService(
        usageService,
        usageRepo,
        classificationService,
      ),
      alertService: AlertServiceImpl(
        alertRepo,
        settingsRepo,
        categoryRepo: categoryRepo,
        usageRepo: usageRepo,
        sink: LocalNotificationSink(notifications),
      ),
      dataLimitService: DataLimitService(
        dataLimitRepo,
        usageRepo,
        alertRepo,
        settingsRepo,
        notifications,
      ),
    );
  }

  final PackageRepository packageRepository;
  final UsageRepository usageRepository;
  final AlertRepository alertRepository;
  final SettingsRepository settingsRepository;
  final QuotaCategoryRepository categoryRepository;
  final ClassificationRuleRepository ruleRepository;
  final DataLimitRepository dataLimitRepository;
  final LocalNotificationService notifications;
  final UsageService usageService;
  final AppUsageSyncService syncService;
  final AlertService alertService;
  final DataLimitService dataLimitService;
}

/// Menjalankan evaluasi alert untuk seluruh paket aktif.
class DataLimitBackgroundRunner {
  const DataLimitBackgroundRunner._();

  /// Pemeriksaan lengkap: segarkan pemakaian, lalu evaluasi alert.
  ///
  /// Pemakaian dibaca dari NetworkStats lewat [BackgroundServices.usageService]
  /// dan disimpan memakai jalur sinkronisasi yang sama dengan Dashboard. Bila
  /// izin belum ada atau pembacaan gagal, evaluasi tetap berjalan dengan data
  /// terakhir yang tersimpan (tidak ada notifikasi palsu, tidak ada crash).
  static Future<BackgroundRunResult> run({
    BackgroundServices? services,
    DateTime? now,
  }) async {
    final deps = services ?? BackgroundServices.production();
    final triggeredAt = now ?? DateTime.now();

    var permissionGranted = false;
    String? errorMessage;

    try {
      permissionGranted = await deps.usageService.hasPermission();
    } catch (error) {
      errorMessage = 'cek izin gagal';
      debugPrint('[DATAWISE background] gagal memeriksa izin: $error');
    }

    final activePackages = await deps.packageRepository.getActivePackages();

    var synced = 0;
    var syncFailures = 0;

    if (permissionGranted) {
      for (final package in activePackages) {
        final packageId = package.id;

        if (packageId == null || packageId.isEmpty) continue;

        try {
          final result = await deps.syncService.syncToday(package);
          final savedDevice =
              result.deviceReading?.status == UsageReadStatus.ok;
          final savedApps = result.savedAppRecords > 0;

          if (savedDevice || savedApps) {
            synced++;
          } else {
            syncFailures++;
          }
        } catch (error) {
          syncFailures++;
          debugPrint(
            '[DATAWISE background] sinkronisasi paket $packageId gagal: $error',
          );
        }
      }
    }

    var evaluated = 0;

    for (final package in activePackages) {
      final packageId = package.id;

      if (packageId == null || packageId.isEmpty) continue;

      try {
        await _evaluatePackage(
          package: package,
          packageId: packageId,
          dataLimitService: deps.dataLimitService,
          alertService: deps.alertService,
          triggeredAt: triggeredAt,
        );
        evaluated++;
      } catch (error, stack) {
        debugPrint(
          '[DATAWISE background] evaluasi paket $packageId gagal: $error',
        );
        debugPrintStack(
          stackTrace: stack,
          label: '[DATAWISE background] evaluate($packageId)',
        );
      }
    }

    return BackgroundRunResult(
      packagesEvaluated: evaluated,
      packagesSynced: synced,
      syncFailures: syncFailures,
      permissionGranted: permissionGranted,
      errorMessage: errorMessage,
    );
  }

  /// Evaluasi tanpa sinkronisasi; dipakai pengujian dan jalur lama.
  ///
  /// Mengembalikan jumlah paket aktif yang dievaluasi.
  static Future<int> evaluate({
    required PackageRepository packageRepo,
    required DataLimitService dataLimitService,
    AlertService? alertService,
    DateTime? now,
  }) async {
    final triggeredAt = now ?? DateTime.now();
    final activePackages = await packageRepo.getActivePackages();
    var evaluated = 0;

    for (final package in activePackages) {
      final packageId = package.id;

      if (packageId == null || packageId.isEmpty) continue;

      try {
        await _evaluatePackage(
          package: package,
          packageId: packageId,
          dataLimitService: dataLimitService,
          alertService: alertService,
          triggeredAt: triggeredAt,
        );
        evaluated++;
      } catch (error) {
        debugPrint(
          '[DATAWISE background] evaluasi paket $packageId gagal: $error',
        );
      }
    }

    return evaluated;
  }

  /// Urutan evaluasi mengikuti Dashboard: Smart Alerts lebih dahulu, kemudian
  /// Data Limit Warning. Keduanya memakai dedupe key yang sama untuk jenis
  /// alert dan tanggal yang sama.
  static Future<void> _evaluatePackage({
    required DataPackage package,
    required String packageId,
    required DataLimitService dataLimitService,
    required AlertService? alertService,
    required DateTime triggeredAt,
  }) async {
    final today = dateOnly(triggeredAt);

    final usedBytes = await dataLimitService.usedBytesOn(packageId, today);

    final plannerResult = await dataLimitService.plannerResultFor(
      package,
      now: triggeredAt,
    );

    // Evaluasi Smart Alerts, termasuk pengingat masa aktif dan sisa kuota
    // utama. Kegagalan jalur ini tidak menghentikan Data Limit Warning.
    if (alertService != null) {
      try {
        await alertService.evaluateAndNotify(
          package.userId,
          package,
          plannerResult,
        );
      } catch (error) {
        debugPrint('[DATAWISE background] Smart Alert gagal: $error');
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
      debugPrint('[DATAWISE background] Data Limit Warning gagal: $error');
    }
  }
}

/// Pembungkus operasi WorkManager agar pendaftaran pekerjaan dapat diuji.
abstract class BackgroundTaskRegistrar {
  Future<void> initialize(Function dispatcher);

  Future<void> registerPeriodic({
    required String uniqueName,
    required String taskName,
    required Duration frequency,
    required bool replaceExisting,
  });

  Future<void> cancel(String uniqueName);
}

/// Implementasi produksi memakai plugin workmanager.
class WorkmanagerTaskRegistrar implements BackgroundTaskRegistrar {
  const WorkmanagerTaskRegistrar();

  @override
  Future<void> initialize(Function dispatcher) {
    return Workmanager().initialize(dispatcher);
  }

  @override
  Future<void> registerPeriodic({
    required String uniqueName,
    required String taskName,
    required Duration frequency,
    required bool replaceExisting,
  }) {
    return Workmanager().registerPeriodicTask(
      uniqueName,
      taskName,
      frequency: frequency,
      constraints: Constraints(),
      // `update` dipakai agar interval/kode terbaru benar-benar diterapkan
      // setelah pembaruan aplikasi; `keep` akan mempertahankan pekerjaan lama.
      existingWorkPolicy: replaceExisting
          ? ExistingPeriodicWorkPolicy.update
          : ExistingPeriodicWorkPolicy.keep,
    );
  }

  @override
  Future<void> cancel(String uniqueName) {
    return Workmanager().cancelByUniqueName(uniqueName);
  }
}

/// Pemeriksaan platform; dapat diganti pada pengujian.
typedef BackgroundPlatformCheck = bool Function();

/// Pendaftaran pekerjaan periodik.
class DataLimitBackgroundScheduler {
  const DataLimitBackgroundScheduler._();

  static bool _isAndroid() => !kIsWeb && Platform.isAndroid;

  /// Registrar yang sudah diinisialisasi pada proses ini.
  ///
  /// Disimpan per instance agar pengujian dengan registrar berbeda tidak saling
  /// memengaruhi, sementara produksi tetap hanya menginisialisasi sekali.
  static final Set<BackgroundTaskRegistrar> _initialized =
      <BackgroundTaskRegistrar>{};

  static BackgroundTaskRegistrar _registrar([
    BackgroundTaskRegistrar? registrar,
  ]) => registrar ?? const WorkmanagerTaskRegistrar();

  static Future<void> initialize({
    BackgroundTaskRegistrar? registrar,
    BackgroundPlatformCheck? isSupported,
  }) async {
    if (!(isSupported ?? _isAndroid)()) return;

    final target = _registrar(registrar);

    if (_initialized.contains(target)) return;

    try {
      await target.initialize(dataLimitBackgroundDispatcher);
      _initialized.add(target);
    } catch (error) {
      debugPrint('Workmanager gagal diinisialisasi: $error');
    }
  }

  /// Mendaftarkan pemeriksaan periodik.
  ///
  /// [replaceExisting] `true` memperbarui pekerjaan yang sudah ada sehingga
  /// konfigurasi baru berlaku setelah aplikasi diperbarui.
  static Future<void> schedule({
    BackgroundTaskRegistrar? registrar,
    bool replaceExisting = true,
    BackgroundPlatformCheck? isSupported,
  }) async {
    await initialize(registrar: registrar, isSupported: isSupported);

    if (!(isSupported ?? _isAndroid)()) return;

    try {
      await _registrar(registrar).registerPeriodic(
        uniqueName: dataLimitPeriodicUniqueName,
        taskName: dataLimitPeriodicTaskName,
        frequency: dataLimitCheckFrequency,
        replaceExisting: replaceExisting,
      );
    } catch (error) {
      debugPrint('Gagal menjadwalkan pemeriksaan batas data: $error');
    }
  }

  /// Menghentikan pemeriksaan periodik.
  static Future<void> cancel({
    BackgroundTaskRegistrar? registrar,
    BackgroundPlatformCheck? isSupported,
  }) async {
    if (!(isSupported ?? _isAndroid)()) return;

    try {
      await _registrar(registrar).cancel(dataLimitPeriodicUniqueName);
    } catch (error) {
      debugPrint('Gagal menghentikan pemeriksaan batas data: $error');
    }
  }
}
