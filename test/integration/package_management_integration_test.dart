// Pengujian integrasi Package Management (Faatih, pekan 5).
//
// Jalur produksi: SQLite -> Repository -> Service -> Provider.
import 'package:datawise/core/db_helper.dart';
import 'package:datawise/features/dashboard/dashboard_provider.dart';
import 'package:datawise/models/models.dart';
import 'package:datawise/repositories/sqlite/sqlite_repositories.dart';
import 'package:datawise/services/alert_service.dart';
import 'package:datawise/services/app_usage_sync_service.dart';
import 'package:datawise/services/planner_service.dart';
import 'package:datawise/services/usage/usage_classification_service.dart';
import 'package:datawise/services/usage_service.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

const _gb = 1000000000;
const _userId = 'user-faatih';
const _otherUser = 'user-lain';

class _FakeUsage implements UsageService {
  int deviceBytes = 0;
  List<AppUsageBucket> buckets = const [];

  @override
  Future<bool> hasPermission() async => true;

  @override
  Future<void> openUsageAccessSettings() async {}

  @override
  Future<bool> openInternetSettings() async => true;

  @override
  Future<AppUsageReading> readAppUsage(DateTime start, DateTime end) async =>
      AppUsageReading(
        status: UsageReadStatus.ok,
        buckets: buckets,
        start: start,
        end: end,
        message: null,
      );

  @override
  Future<UsageReading> readMobileUsage(DateTime start, DateTime end) async =>
      UsageReading(
        status: UsageReadStatus.ok,
        totalBytes: deviceBytes,
        start: start,
        end: end,
        message: null,
      );

  @override
  Future<UsageReading> refreshToday(DataPackage package) =>
      readMobileUsage(dateOnly(DateTime.now()), DateTime.now());
}

class _NoopAlert implements AlertService {
  @override
  Future<void> init() async {}

  @override
  Future<bool> requestPermission() async => false;

  @override
  Future<void> evaluateAndNotify(
    String userId,
    DataPackage package,
    PlannerResult result,
  ) async {}
}

void main() {
  const dbPath = 'datawise_package_management_test.db';

  late DbHelper helper;
  late SqlitePackageRepository packages;
  late SqliteQuotaCategoryRepository categories;
  late SqliteUsageRepository usage;
  late SqliteClassificationRuleRepository rules;

  setUpAll(() {
    sqfliteFfiInit();
    databaseFactory = databaseFactoryFfi;
  });

  setUp(() async {
    await databaseFactory.deleteDatabase(dbPath);

    helper = DbHelper.forTesting(dbPath);
    packages = SqlitePackageRepository(helper);
    categories = SqliteQuotaCategoryRepository(helper);
    usage = SqliteUsageRepository(helper);
    rules = SqliteClassificationRuleRepository(helper);

    final db = await helper.database;
    final stamp = DateTime.now().toIso8601String();

    for (final id in [_userId, _otherUser]) {
      await db.insert('users', {
        'id': id,
        'display_name': id,
        'email': '$id@example.com',
        'created_at': stamp,
        'updated_at': stamp,
      });
    }
  });

  tearDown(() => helper.close());

  DataPackage packageFor({
    String userId = _userId,
    String name = 'Paket 10 GB',
    int quota = 10 * _gb,
    PackageStatus status = PackageStatus.active,
  }) {
    final now = DateTime.now();

    return DataPackage(
      userId: userId,
      packageName: name,
      operatorName: 'Telkomsel',
      advertisedTotalQuotaBytes: quota,
      startDate: dateOnly(now.subtract(const Duration(days: 4))),
      endDate: dateOnly(now.add(const Duration(days: 5))),
      status: status,
      createdAt: now,
      updatedAt: now,
    );
  }

  Future<String> addPackage({String userId = _userId}) {
    return packages.add(packageFor(userId: userId));
  }

  group('Paket dan kategori', () {
    test('kategori MAIN selalu tersedia dan menampung sisa kuota', () async {
      final id = await packages.addWithCategories(
        packageFor(),
        categories: [
          QuotaCategory(
            packageId: '',
            categoryName: 'Kuota Malam',
            categoryType: QuotaCategoryType.night,
            capacityBytes: 2 * _gb,
            isEnabled: true,
            createdAt: DateTime.now(),
          ),
        ],
      );

      final stored = await categories.getByPackage(id);
      final main = stored.firstWhere(
        (c) => c.categoryType == QuotaCategoryType.main,
      );

      expect(stored, hasLength(2));
      expect(main.categoryName, 'Kuota Utama');
      expect(main.capacityBytes, 8 * _gb);
    });

    test('kapasitas kategori tidak boleh melebihi kuota paket', () async {
      await expectLater(
        packages.addWithCategories(
          packageFor(),
          categories: [
            QuotaCategory(
              packageId: '',
              categoryName: 'Terlalu Besar',
              categoryType: QuotaCategoryType.social,
              capacityBytes: 10 * _gb,
              isEnabled: true,
              createdAt: DateTime.now(),
            ),
          ],
        ),
        throwsA(isA<AppException>()),
      );

      expect(await packages.getAll(_userId), isEmpty);
    });

    test('hanya satu paket aktif per akun', () async {
      final first = await addPackage();
      final second = await addPackage();

      final active = await packages.getActive(_userId);

      expect(active!.id, second);
      expect((await packages.getById(first))!.status, PackageStatus.inactive);
    });

    test('paket dapat diarsipkan dan dihapus tanpa riwayat', () async {
      final id = await addPackage();

      await packages.update(
        (await packages.getById(
          id,
        ))!.copyWith(status: PackageStatus.archived, updatedAt: DateTime.now()),
      );

      expect((await packages.getById(id))!.status, PackageStatus.archived);

      await packages.delete(id);

      expect(await packages.getById(id), isNull);
    });

    test(
      'pemakaian awal disimpan sebagai MANUAL_TOTAL ke kategori MAIN',
      () async {
        final id = await packages.add(packageFor(), initialUsedBytes: 3 * _gb);

        final records = await usage.getRecords(id);
        final allocations = await usage.getAllocationsByPackage(id);
        final main = (await categories.getByPackage(id))
            .firstWhere((c) => c.categoryType == QuotaCategoryType.main);

        expect(records, hasLength(1));
        expect(records.single.recordScope, UsageRecordScope.manualTotal);
        expect(records.single.sourceKey, 'initial_$id');
        expect(allocations.single.quotaCategoryId, main.id);
        expect(allocations.single.allocatedBytes, 3 * _gb);
      },
    );
  });

  group('Klasifikasi dan alokasi', () {
    test('aturan aplikasi dipakai lalu fallback ke MAIN', () async {
      final id = await packages.addWithCategories(
        packageFor(),
        categories: [
          QuotaCategory(
            packageId: '',
            categoryName: 'Kuota Sosial',
            categoryType: QuotaCategoryType.social,
            capacityBytes: 3 * _gb,
            isEnabled: true,
            createdAt: DateTime.now(),
          ),
        ],
      );

      final stored = await categories.getByPackage(id);
      final social = stored.firstWhere(
        (c) => c.categoryType == QuotaCategoryType.social,
      );
      final main = stored.firstWhere(
        (c) => c.categoryType == QuotaCategoryType.main,
      );

      await rules.add(
        ClassificationRule(
          quotaCategoryId: social.id!,
          ruleName: 'Instagram ke kuota sosial',
          appPackageName: 'com.instagram.android',
          priority: 100,
          isEnabled: true,
          createdAt: DateTime.now(),
        ),
      );

      final today = dateOnly(DateTime.now());
      final monitor = _FakeUsage()
        ..buckets = [
          AppUsageBucket(
            uid: 101,
            packageName: 'com.instagram.android',
            appName: 'Instagram',
            rxBytes: 500000000,
            txBytes: 0,
            start: today,
            end: today.add(const Duration(hours: 1)),
          ),
          AppUsageBucket(
            uid: 102,
            packageName: 'com.example.other',
            appName: 'Aplikasi Lain',
            rxBytes: 200000000,
            txBytes: 0,
            start: today,
            end: today.add(const Duration(hours: 1)),
          ),
        ];

      final sync = AppUsageSyncService(
        monitor,
        usage,
        UsageClassificationService(
          ruleRepository: rules,
          categoryRepository: categories,
          usageRepository: usage,
        ),
      );

      await sync.syncToday((await packages.getById(id))!);

      final allocations = await usage.getAllocationsByPackage(id);

      expect(allocations, hasLength(2));

      final instagram = allocations.firstWhere(
        (a) => a.allocationMethod == AllocationMethod.autoRule,
      );
      final fallback = allocations.firstWhere(
        (a) => a.allocationMethod == AllocationMethod.mainFallback,
      );

      expect(instagram.quotaCategoryId, social.id);
      expect(instagram.classificationRuleId, isNotNull);
      expect(instagram.allocatedBytes, 500000000);

      expect(fallback.quotaCategoryId, main.id);
      expect(fallback.classificationRuleId, isNull);
      expect(fallback.allocatedBytes, 200000000);
    });
  });

  group('Planner dan Dashboard', () {
    test('Dashboard memakai PlannerService yang sama', () async {
      final id = await addPackage();

      // Pemakaian tersimpan tiga hari terakhir.
      final today = dateOnly(DateTime.now());

      for (var i = 1; i <= 3; i++) {
        final day = today.subtract(Duration(days: i));

        await usage.upsertRecord(
          UsageRecord(
            packageId: id,
            recordScope: UsageRecordScope.deviceTotal,
            networkType: NetworkType.mobile,
            periodStartAt: day,
            periodEndAt: day.add(const Duration(days: 1)),
            rxBytes: 1 * _gb,
            txBytes: 0,
            source: UsageSource.android,
            // Skema v3 mewajibkan source_key untuk catatan ANDROID.
            sourceKey: 'integration_device_${id}_$i',
            recordedAt: day,
          ),
        );
      }

      final monitor = _FakeUsage();
      final dashboard = DashboardProvider(
        packages,
        usage,
        monitor,
        _NoopAlert(),
        categoryRepo: categories,
        syncService: AppUsageSyncService(
          monitor,
          usage,
          UsageClassificationService(
            ruleRepository: rules,
            categoryRepository: categories,
            usageRepository: usage,
          ),
        ),
      );

      addTearDown(dashboard.dispose);

      await dashboard.refresh(_userId);

      final expected = PlannerService.calculate(
        package: dashboard.package!,
        totalUsedBytes: dashboard.totalUsedBytes,
        todayUsedBytes: dashboard.dailyUsage[today] ?? 0,
        today: today,
      );

      expect(dashboard.totalUsedBytes, 3 * _gb);
      expect(dashboard.plan!.remainingBytes, expected.remainingBytes);
      expect(dashboard.plan!.remainingDays, 6);
      expect(dashboard.plan!.dailyTargetBytes, expected.dailyTargetBytes);
      expect(dashboard.plan!.weeklyTargetBytes, expected.weeklyTargetBytes);
      expect(dashboard.plan!.dailyTargetBytes, closeTo(7 * _gb / 6, 1));
    });
  });

  group('Integritas database', () {
    test('foreign key kategori ke paket ditegakkan', () async {
      final db = await helper.database;

      await expectLater(
        db.insert('quota_categories', {
          'id': 'cat-invalid',
          'package_id': 'tidak-ada',
          'category_name': 'Tidak valid',
          'category_type': 'MAIN',
          'capacity_bytes': 1,
          'is_enabled': 1,
          'created_at': DateTime.now().toIso8601String(),
        }),
        throwsA(anything),
      );
    });

    test('menghapus pengguna menghapus paket dan kategorinya', () async {
      final id = await addPackage();

      final db = await helper.database;

      await db.delete('users', where: 'id = ?', whereArgs: [_userId]);

      expect(await packages.getById(id), isNull);
      expect(await categories.getByPackage(id), isEmpty);
    });

    test('isolasi data antar akun', () async {
      await addPackage(userId: _userId);
      await addPackage(userId: _otherUser);

      expect(await packages.getAll(_userId), hasLength(1));
      expect(await packages.getAll(_otherUser), hasLength(1));
      expect((await packages.getActive(_userId))!.userId, _userId);
      expect((await packages.getActive(_otherUser))!.userId, _otherUser);
    });

    test('skema database berada pada versi terbaru', () async {
      final db = await helper.database;

      expect(await db.getVersion(), 4);

      final tables = (await db.rawQuery(
        "SELECT name FROM sqlite_master WHERE type = 'table'",
      )).map((row) => row['name']).toSet();

      expect(
        tables,
        containsAll(<String>[
          'users',
          'data_packages',
          'quota_categories',
          'usage_records',
          'usage_allocations',
          'classification_rules',
          'data_limit_settings',
          'user_settings',
          'alert_logs',
          'usage_schedules',
        ]),
      );
    });
  });
}
