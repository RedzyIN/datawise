// Pengujian Usage Monitor (Fitri, pekan 5).
//
// Tidak memakai perangkat Android: MethodChannel digantikan fake UsageService.
import 'package:datawise/features/usage_monitor/usage_provider.dart';
import 'package:datawise/models/models.dart';
import 'package:datawise/repositories/in_memory/in_memory_repositories.dart';
import 'package:datawise/services/app_usage_sync_service.dart';
import 'package:datawise/services/dashboard_data_limit_calculator.dart';
import 'package:datawise/services/usage/usage_classification_service.dart';
import 'package:datawise/services/usage_service.dart';
import 'package:flutter_test/flutter_test.dart';

const _gb = 1000000000;

class _FakeUsage implements UsageService {
  _FakeUsage({this.granted = true});

  bool granted;
  UsageReadStatus deviceStatus = UsageReadStatus.ok;
  int deviceBytes = 0;
  UsageReadStatus appStatus = UsageReadStatus.ok;
  List<AppUsageBucket> buckets = const [];

  @override
  Future<bool> hasPermission() async => granted;

  @override
  Future<void> openUsageAccessSettings() async {}

  @override
  Future<bool> openInternetSettings() async => true;

  @override
  Future<AppUsageReading> readAppUsage(DateTime start, DateTime end) async =>
      AppUsageReading(
        status: appStatus,
        buckets: appStatus == UsageReadStatus.ok ? buckets : const [],
        start: start,
        end: end,
        message: appStatus == UsageReadStatus.ok
            ? null
            : 'Statistik per aplikasi tidak dapat dibaca.',
      );

  @override
  Future<UsageReading> readMobileUsage(DateTime start, DateTime end) async =>
      UsageReading(
        status: deviceStatus,
        totalBytes: deviceStatus == UsageReadStatus.ok ? deviceBytes : 0,
        start: start,
        end: end,
        message: deviceStatus == UsageReadStatus.ok
            ? null
            : 'Izin Usage Access ditolak.',
      );

  @override
  Future<UsageReading> refreshToday(DataPackage package) =>
      readMobileUsage(dateOnly(DateTime.now()), DateTime.now());
}

AppUsageBucket _bucket({
  required String packageName,
  required String appName,
  required int bytes,
}) {
  final today = dateOnly(DateTime.now());

  return AppUsageBucket(
    uid: packageName.hashCode.abs() % 10000,
    packageName: packageName,
    appName: appName,
    rxBytes: bytes,
    txBytes: 0,
    start: today,
    end: today.add(const Duration(hours: 1)),
  );
}

void main() {
  late InMemoryPackageRepository packages;
  late InMemoryQuotaCategoryRepository categories;
  late InMemoryUsageRepository usage;
  late InMemoryClassificationRuleRepository rules;

  setUp(() {
    packages = InMemoryPackageRepository();
    categories = InMemoryQuotaCategoryRepository(packages);
    usage = InMemoryUsageRepository(packages, categories);
    rules = InMemoryClassificationRuleRepository(packages, categories);
  });

  Future<String> addPackage({String name = 'Paket 10 GB'}) {
    final now = DateTime.now();

    return packages.add(
      DataPackage(
        userId: 'u1',
        packageName: name,
        operatorName: 'Telkomsel',
        advertisedTotalQuotaBytes: 10 * _gb,
        startDate: dateOnly(now.subtract(const Duration(days: 2))),
        endDate: dateOnly(now.add(const Duration(days: 20))),
        status: PackageStatus.active,
        createdAt: now,
        updatedAt: now,
      ),
    );
  }

  UsageClassificationService classification() => UsageClassificationService(
    ruleRepository: rules,
    categoryRepository: categories,
    usageRepository: usage,
  );

  group('Izin Usage Access', () {
    test('izin diberikan membuat provider siap membaca', () async {
      final monitor = _FakeUsage(granted: true);
      final provider = UsageProvider(monitor, usage, categories);

      await provider.checkPermission();

      expect(provider.hasPermission, isTrue);
      expect(provider.errorMessage, isNull);
    });

    test('izin ditolak memberi pesan tanpa crash', () async {
      final monitor = _FakeUsage(granted: false);
      final provider = UsageProvider(monitor, usage, categories);

      await provider.checkPermission();

      expect(provider.hasPermission, isFalse);
      expect(provider.errorMessage, 'Izin Usage Access belum diberikan.');
    });
  });

  group('Pembacaan statistik', () {
    test('pembacaan berhasil menyimpan DEVICE_TOTAL', () async {
      final id = await addPackage();
      final monitor = _FakeUsage()..deviceBytes = 2 * _gb;
      final provider = UsageProvider(monitor, usage, categories);

      await provider.refresh(await packages.getById(id) as DataPackage);

      expect(provider.errorMessage, isNull);
      expect(provider.lastReading?.totalBytes, 2 * _gb);
      expect(provider.lastRefresh, isNotNull);

      final records = await usage.getRecords(id);

      expect(
        records.where((r) => r.recordScope == UsageRecordScope.deviceTotal),
        hasLength(1),
      );
      expect(records.single.totalBytes, 2 * _gb);
    });

    test('pembacaan gagal tidak menyimpan catatan', () async {
      final id = await addPackage();
      final monitor = _FakeUsage()..deviceStatus = UsageReadStatus.error;
      final provider = UsageProvider(monitor, usage, categories);

      await provider.refresh(await packages.getById(id) as DataPackage);

      expect(provider.errorMessage, 'Izin Usage Access ditolak.');
      expect(await usage.getRecords(id), isEmpty);
    });

    test('sinkronisasi berulang memperbarui catatan yang sama', () async {
      final id = await addPackage();
      final package = (await packages.getById(id))!;

      final monitor = _FakeUsage()..deviceBytes = 1 * _gb;
      final sync = AppUsageSyncService(monitor, usage, classification());

      await sync.syncToday(package);

      monitor.deviceBytes = 3 * _gb;
      await sync.syncToday(package);

      final deviceRecords = (await usage.getRecords(id))
          .where((r) => r.recordScope == UsageRecordScope.deviceTotal);

      expect(deviceRecords, hasLength(1));
      expect(deviceRecords.single.totalBytes, 3 * _gb);
    });
  });

  group('Data per aplikasi', () {
    test(
      'bucket Android disimpan sebagai APP_USAGE dengan alokasi MAIN',
      () async {
        final id = await addPackage();
        final package = (await packages.getById(id))!;

        final monitor = _FakeUsage()
          ..deviceBytes = 300000000
          ..buckets = [
            _bucket(
              packageName: 'com.instagram.android',
              appName: 'Instagram',
              bytes: 200000000,
            ),
            _bucket(
              packageName: 'com.whatsapp',
              appName: 'WhatsApp',
              bytes: 100000000,
            ),
          ];

        final sync = AppUsageSyncService(monitor, usage, classification());
        final result = await sync.syncToday(package);

        expect(result.savedAppRecords, 2);

        final appRecords = (await usage.getRecords(id))
            .where((r) => r.recordScope == UsageRecordScope.appUsage)
            .toList();

        expect(appRecords, hasLength(2));
        expect(
          appRecords.map((r) => r.appName),
          containsAll(<String>['Instagram', 'WhatsApp']),
        );

        final allocations = await usage.getAllocationsByPackage(id);

        expect(allocations, hasLength(2));
        expect(
          allocations.every(
            (a) => a.allocationMethod == AllocationMethod.mainFallback,
          ),
          isTrue,
        );

        final main = (await categories.getByPackage(id))
            .firstWhere((c) => c.categoryType == QuotaCategoryType.main);

        expect(allocations.every((a) => a.quotaCategoryId == main.id), isTrue);
      },
    );

    test('pembacaan per aplikasi gagal tidak menyimpan alokasi', () async {
      final id = await addPackage();
      final package = (await packages.getById(id))!;

      final monitor = _FakeUsage()..appStatus = UsageReadStatus.unsupported;
      final sync = AppUsageSyncService(monitor, usage, classification());

      final result = await sync.syncToday(package);

      expect(result.savedAppRecords, 0);
      expect(await usage.getAllocationsByPackage(id), isEmpty);
    });
  });

  group('Fallback manual', () {
    test('input manual tersimpan saat izin tidak tersedia', () async {
      final id = await addPackage();
      final package = (await packages.getById(id))!;

      final monitor = _FakeUsage(granted: false);
      final provider = UsageProvider(monitor, usage, categories);

      await provider.checkPermission();
      await provider.saveManualToday(package, 500000000);

      expect(provider.errorMessage, isNull);

      final records = await usage.getRecords(id);

      expect(records, hasLength(1));
      expect(records.single.recordScope, UsageRecordScope.manualTotal);
      expect(records.single.totalBytes, 500000000);

      final allocations = await usage.getAllocationsByPackage(id);

      expect(allocations, hasLength(1));
      expect(allocations.single.allocationMethod, AllocationMethod.manualUser);
    });

    test(
      'input manual menggantikan statistik perangkat pada hari yang sama',
      () async {
        final id = await addPackage();
        final package = (await packages.getById(id))!;

        final monitor = _FakeUsage()..deviceBytes = 1 * _gb;
        final provider = UsageProvider(monitor, usage, categories);

        await provider.refresh(package);
        await provider.saveManualToday(package, 250000000);

        final records = await usage.getRecords(id);

        expect(
          records.where((r) => r.recordScope == UsageRecordScope.deviceTotal),
          hasLength(1),
        );
        expect(
          records.where((r) => r.recordScope == UsageRecordScope.manualTotal),
          hasLength(1),
        );
      },
    );
  });

  group('Data Limit Warning', () {
    DataLimitSetting setting() => DataLimitSetting(
      packageId: 'p1',
      dailyLimitBytes: 100000000,
      isEnabled: true,
      updatedAt: DateTime.now(),
    );

    test('pemakaian 50% belum memicu peringatan', () {
      final status = DashboardDataLimitCalculator.evaluate(setting(), 50000000);

      expect(status.percent, closeTo(50, 0.001));
      expect(status.shouldWarn, isFalse);
      expect(status.isExceeded, isFalse);
      expect(status.tone, DataLimitTone.safe);
    });

    test('pemakaian 80% memicu peringatan', () {
      final status = DashboardDataLimitCalculator.evaluate(setting(), 80000000);

      expect(status.percent, closeTo(80, 0.001));
      expect(status.shouldWarn, isTrue);
      expect(status.isExceeded, isFalse);
      expect(status.tone, DataLimitTone.warning);
    });

    test('pemakaian 100% dan lebih dianggap terlampaui', () {
      final full = DashboardDataLimitCalculator.evaluate(setting(), 100000000);
      final over = DashboardDataLimitCalculator.evaluate(setting(), 120000000);

      expect(full.percent, closeTo(100, 0.001));
      expect(full.isExceeded, isTrue);
      expect(full.tone, DataLimitTone.danger);

      expect(over.percent, closeTo(120, 0.001));
      expect(over.isExceeded, isTrue);
    });
  });

  group('Pergantian paket aktif', () {
    test('pemakaian paket lama tidak terbawa ke paket baru', () async {
      final oldId = await addPackage(name: 'Paket Lama');
      final oldPackage = (await packages.getById(oldId))!;

      final monitor = _FakeUsage()..deviceBytes = 4 * _gb;
      final provider = UsageProvider(monitor, usage, categories);

      await provider.refresh(oldPackage);

      // Paket baru menggantikan paket lama sebagai paket aktif.
      final newId = await addPackage(name: 'Paket Baru');
      final active = await packages.getActive('u1');

      expect(active!.id, newId);

      monitor.deviceBytes = 1 * _gb;
      await provider.refresh(active);

      final oldRecords = await usage.getRecords(oldId);
      final newRecords = await usage.getRecords(newId);

      expect(oldRecords.single.totalBytes, 4 * _gb);
      expect(newRecords.single.totalBytes, 1 * _gb);
      expect(newRecords.single.packageId, newId);
    });
  });
}
