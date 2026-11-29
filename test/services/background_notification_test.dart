// Pengujian jalur background: scheduler terdaftar, worker menyegarkan pemakaian
// sebelum evaluasi alert, dan kegagalan tidak membuat proses crash.
import 'package:datawise/models/models.dart';
import 'package:datawise/repositories/repositories.dart';
import 'package:datawise/services/alert_service.dart';
import 'package:datawise/services/app_usage_sync_service.dart';
import 'package:datawise/services/data_limit_background_service.dart';
import 'package:datawise/services/data_limit_service.dart';
import 'package:datawise/services/local_notification_service.dart';
import 'package:datawise/services/usage/usage_classification_service.dart';
import 'package:datawise/services/usage_service.dart';
import 'package:flutter_test/flutter_test.dart';

class _FakeLocalNotificationService implements LocalNotificationService {
  final List<String> warningBodies = [];
  final List<String> alertBodies = [];

  bool deliver = true;

  @override
  Future<bool> init() async => true;

  @override
  Future<bool> requestPermission() async => true;

  @override
  Future<bool> notificationsAllowed() async => true;

  @override
  Future<bool> scheduleOnce({
    required int id,
    required String title,
    required String body,
    required DateTime scheduledAt,
    required String timezoneId,
    String? payload,
  }) async => true;

  @override
  Future<bool> showWarning({
    required int id,
    required String title,
    required String body,
    String? payload,
  }) async {
    if (!deliver) return false;

    warningBodies.add(body);
    return true;
  }

  @override
  Future<bool> showAlert({
    required int id,
    required String title,
    required String body,
    String? payload,
  }) async {
    if (!deliver) return false;

    alertBodies.add(body);
    return true;
  }

  @override
  Future<bool> scheduleReminder({
    required int id,
    required String title,
    required String body,
    required DateTime scheduledAt,
    required String timezoneId,
    required bool repeatWeekly,
  }) async => true;

  @override
  Future<void> cancelReminder(int id) async {}
}

class _ThrowingNotificationSink implements NotificationSink {
  @override
  Future<void> init() async {}

  @override
  Future<bool> requestPermission() async => true;

  @override
  Future<bool> show(int id, String title, String body) async {
    throw StateError('notifikasi gagal tampil');
  }
}

class _FakeUsageService implements UsageService {
  _FakeUsageService({
    required this.deviceBytes,
    this.granted = true,
    this.appBytes = const {},
  });

  final int deviceBytes;
  final Map<String, int> appBytes;
  bool granted;

  int deviceReads = 0;
  int appReads = 0;

  @override
  Future<bool> hasPermission() async => granted;

  @override
  Future<void> openUsageAccessSettings() async {}

  @override
  Future<bool> openInternetSettings() async => true;

  @override
  Future<UsageReading> readMobileUsage(DateTime start, DateTime end) async {
    deviceReads++;
    return UsageReading(
      status: UsageReadStatus.ok,
      totalBytes: deviceBytes,
      start: start,
      end: end,
      message: null,
    );
  }

  @override
  Future<AppUsageReading> readAppUsage(DateTime start, DateTime end) async {
    appReads++;

    final now = DateTime.now();
    final buckets = [
      for (final entry in appBytes.entries)
        AppUsageBucket(
          uid: entry.key.hashCode.abs(),
          packageName: entry.key,
          appName: entry.key,
          rxBytes: entry.value,
          txBytes: 0,
          start: DateTime(now.year, now.month, now.day, 8),
          end: DateTime(now.year, now.month, now.day, 9),
        ),
    ];

    return AppUsageReading(
      status: UsageReadStatus.ok,
      buckets: buckets,
      start: start,
      end: end,
      message: null,
    );
  }

  @override
  Future<UsageReading> refreshToday(DataPackage package) async {
    final now = DateTime.now();
    return readMobileUsage(DateTime(now.year, now.month, now.day), now);
  }
}

class _FakeRegistrar implements BackgroundTaskRegistrar {
  int initializeCalls = 0;
  int registerCalls = 0;
  int cancelCalls = 0;
  String? lastUniqueName;
  String? lastTaskName;
  Duration? lastFrequency;
  bool? lastReplaceExisting;

  bool failInitialize = false;
  bool failRegister = false;

  @override
  Future<void> initialize(Function dispatcher) async {
    initializeCalls++;
    if (failInitialize) throw StateError('initialize gagal');
  }

  @override
  Future<void> registerPeriodic({
    required String uniqueName,
    required String taskName,
    required Duration frequency,
    required bool replaceExisting,
  }) async {
    registerCalls++;
    lastUniqueName = uniqueName;
    lastTaskName = taskName;
    lastFrequency = frequency;
    lastReplaceExisting = replaceExisting;

    if (failRegister) throw StateError('register gagal');
  }

  @override
  Future<void> cancel(String uniqueName) async {
    cancelCalls++;
    lastUniqueName = uniqueName;
  }
}

class _Harness {
  _Harness({this.notificationsEnabled = true, bool granted = true})
    : packageRepo = InMemoryPackageRepository() {
    final packages = packageRepo;
    categories = InMemoryQuotaCategoryRepository(packages);
    rules = InMemoryClassificationRuleRepository(packages, categories);
    usage = InMemoryUsageRepository(packages, categories, rules);
    alerts = InMemoryAlertRepository(packages);
    settings = InMemorySettingsRepository();
    dataLimits = InMemoryDataLimitRepository(packages);
    notifications = _FakeLocalNotificationService();

    final now = DateTime.now();
    today = DateTime(now.year, now.month, now.day);

    usageService = _FakeUsageService(
      deviceBytes: 90 * 1024 * 1024,
      granted: granted,
      appBytes: {'com.example.app': 10 * 1024 * 1024},
    );

    syncService = AppUsageSyncService(
      usageService,
      usage,
      UsageClassificationService(
        ruleRepository: rules,
        categoryRepository: categories,
        usageRepository: usage,
      ),
    );

    dataLimitService = DataLimitService(
      dataLimits,
      usage,
      alerts,
      settings,
      notifications,
    );
  }

  final InMemoryPackageRepository packageRepo;
  late final InMemoryQuotaCategoryRepository categories;
  late final InMemoryClassificationRuleRepository rules;
  late final InMemoryUsageRepository usage;
  late final InMemoryAlertRepository alerts;
  late final InMemorySettingsRepository settings;
  late final InMemoryDataLimitRepository dataLimits;
  late final _FakeLocalNotificationService notifications;
  late final _FakeUsageService usageService;
  late final AppUsageSyncService syncService;
  late final DataLimitService dataLimitService;

  late DateTime today;
  bool notificationsEnabled;

  final _RecordingSink recordedSink = _RecordingSink();

  NotificationSink get sink => recordedSink;

  Future<String> addPackage() async {
    final id = await packageRepo.add(
      DataPackage(
        userId: 'user-1',
        packageName: 'Paket Background',
        operatorName: 'Operator',
        advertisedTotalQuotaBytes: 10 * 1024 * 1024 * 1024,
        startDate: today.subtract(const Duration(days: 5)),
        endDate: today.add(const Duration(days: 20)),
        status: PackageStatus.active,
        createdAt: today,
        updatedAt: today,
      ),
    );

    await dataLimits.upsert(
      DataLimitSetting(
        packageId: id,
        dailyLimitBytes: 100 * 1024 * 1024,
        warnAtPercent: 80,
        limitAtPercent: 100,
        isEnabled: true,
        updatedAt: today,
      ),
    );

    await settings.upsert(
      UserSetting(
        userId: 'user-1',
        themeMode: 'LIGHT',
        paletteKey: 'TEAL',
        notificationsEnabled: notificationsEnabled,
        timezoneId: 'Asia/Jakarta',
        updatedAt: today,
      ),
    );

    return id;
  }

  BackgroundServices services({NotificationSink? alertSink}) {
    final sinkToUse = alertSink ?? sink;

    return BackgroundServices(
      packageRepository: packageRepo,
      usageRepository: usage,
      alertRepository: alerts,
      settingsRepository: settings,
      categoryRepository: categories,
      ruleRepository: rules,
      dataLimitRepository: dataLimits,
      notifications: notifications,
      usageService: usageService,
      syncService: syncService,
      alertService: AlertServiceImpl(
        alerts,
        settings,
        categoryRepo: categories,
        usageRepo: usage,
        sink: sinkToUse,
        now: () => today,
      ),
      dataLimitService: dataLimitService,
    );
  }
}

class _RecordingSink implements NotificationSink {
  final List<String> titles = [];

  @override
  Future<void> init() async {}

  @override
  Future<bool> requestPermission() async => true;

  @override
  Future<bool> show(int id, String title, String body) async {
    titles.add(title);
    return true;
  }
}

void main() {
  group('DataLimitBackgroundRunner.run', () {
    test('menyegarkan pemakaian dari Android sebelum evaluasi alert', () async {
      final harness = _Harness();
      final packageId = await harness.addPackage();

      final report = await DataLimitBackgroundRunner.run(
        services: harness.services(),
      );

      expect(report.permissionGranted, isTrue);
      expect(report.packagesEvaluated, 1);
      expect(report.packagesSynced, 1);
      expect(report.syncFailures, 0);

      // Data baru benar-benar tersimpan di SQLite (in-memory) sebelum alert
      // dievaluasi: inilah yang dahulu tidak terjadi saat aplikasi ditutup.
      final records = await harness.usage.getRecords(packageId);
      expect(
        records.any((r) => r.recordScope == UsageRecordScope.deviceTotal),
        isTrue,
      );
      expect(
        records.any((r) => r.recordScope == UsageRecordScope.appUsage),
        isTrue,
      );

      // 90 MB dari batas 100 MB => ambang 80% terpicu di background.
      expect(harness.notifications.warningBodies, isNotEmpty);
      expect(harness.notifications.warningBodies.single, contains('90%'));
    });

    test('tanpa izin Usage Access tetap mengevaluasi data tersimpan', () async {
      final harness = _Harness(granted: false);
      await harness.addPackage();

      final report = await DataLimitBackgroundRunner.run(
        services: harness.services(),
      );

      expect(report.permissionGranted, isFalse);
      expect(report.packagesSynced, 0);
      expect(report.packagesEvaluated, 1);
      expect(harness.usageService.deviceReads, 0);
      expect(harness.notifications.warningBodies, isEmpty);
    });

    test('preferensi notifikasi nonaktif menghentikan notifikasi', () async {
      final harness = _Harness(notificationsEnabled: false);
      await harness.addPackage();

      final report = await DataLimitBackgroundRunner.run(
        services: harness.services(),
      );

      expect(report.packagesSynced, 1);
      expect(harness.notifications.warningBodies, isEmpty);
      expect(harness.recordedSink.titles, isEmpty);
    });

    test(
      'kegagalan notifikasi tidak membuat proses background crash',
      () async {
        final harness = _Harness();
        final packageId = await harness.addPackage();

        final report = await DataLimitBackgroundRunner.run(
          services: harness.services(alertSink: _ThrowingNotificationSink()),
        );

        expect(report.packagesEvaluated, 1);

        final logs = await harness.alerts.getByPackage(packageId);
        expect(
          logs,
          isNotEmpty,
          reason: 'riwayat tetap tercatat walau notifikasi gagal',
        );
      },
    );

    test(
      'dedupe: dua run pada hari yang sama tidak menggandakan notifikasi',
      () async {
        final harness = _Harness();
        await harness.addPackage();

        await DataLimitBackgroundRunner.run(services: harness.services());
        final firstCount = harness.notifications.warningBodies.length;

        await DataLimitBackgroundRunner.run(services: harness.services());

        expect(harness.notifications.warningBodies.length, firstCount);
        expect(firstCount, 1);
      },
    );
  });

  group('DataLimitBackgroundScheduler', () {
    test('mendaftarkan pekerjaan periodik 15 menit', () async {
      final registrar = _FakeRegistrar();

      await DataLimitBackgroundScheduler.schedule(
        registrar: registrar,
        isSupported: () => true,
      );

      expect(registrar.initializeCalls, 1);
      expect(registrar.registerCalls, 1);
      expect(registrar.lastUniqueName, dataLimitPeriodicUniqueName);
      expect(registrar.lastTaskName, dataLimitPeriodicTaskName);
      expect(registrar.lastFrequency, const Duration(minutes: 15));
      expect(registrar.lastReplaceExisting, isTrue);
    });

    test('tidak menginisialisasi ulang registrar yang sama', () async {
      final registrar = _FakeRegistrar();

      await DataLimitBackgroundScheduler.schedule(
        registrar: registrar,
        isSupported: () => true,
      );
      await DataLimitBackgroundScheduler.schedule(
        registrar: registrar,
        isSupported: () => true,
      );

      expect(registrar.initializeCalls, 1);
      expect(registrar.registerCalls, 2);
    });

    test('kegagalan inisialisasi tidak melempar error', () async {
      final registrar = _FakeRegistrar()..failInitialize = true;

      await expectLater(
        DataLimitBackgroundScheduler.schedule(
          registrar: registrar,
          isSupported: () => true,
        ),
        completes,
      );
    });

    test('kegagalan pendaftaran tidak melempar error', () async {
      final registrar = _FakeRegistrar()..failRegister = true;

      await expectLater(
        DataLimitBackgroundScheduler.schedule(
          registrar: registrar,
          isSupported: () => true,
        ),
        completes,
      );
      expect(registrar.registerCalls, 1);
    });

    test('cancel menghentikan pekerjaan dengan nama unik yang sama', () async {
      final registrar = _FakeRegistrar();

      await DataLimitBackgroundScheduler.cancel(
        registrar: registrar,
        isSupported: () => true,
      );

      expect(registrar.cancelCalls, 1);
      expect(registrar.lastUniqueName, dataLimitPeriodicUniqueName);
    });

    test('platform tanpa dukungan tidak mendaftarkan pekerjaan', () async {
      final registrar = _FakeRegistrar();

      await DataLimitBackgroundScheduler.schedule(
        registrar: registrar,
        isSupported: () => false,
      );

      expect(registrar.initializeCalls, 0);
      expect(registrar.registerCalls, 0);
    });
  });
}
