import 'package:flutter_test/flutter_test.dart';

import 'package:datawise/models/models.dart';
import 'package:datawise/repositories/repositories.dart';

DataPackage createPackage({
  PackageStatus status = PackageStatus.active,
  String userId = 'u1',
  DateTime? endDate,
}) {
  // Fixture memakai tanggal relatif agar paket aktif selalu berada di dalam
  // masa berlakunya, kapan pun pengujian dijalankan.
  final now = DateTime.now();

  return DataPackage(
    userId: userId,
    packageName: 'Paket',
    operatorName: 'Operator',
    advertisedTotalQuotaBytes: 10000000000,
    startDate: now.subtract(const Duration(days: 30)),
    endDate: endDate ?? now.add(const Duration(days: 30)),
    status: status,
    createdAt: now,
    updatedAt: now,
  );
}

UsageRecord createUsageRecord({
  required String packageId,
  UsageSource source = UsageSource.android,
  String? sourceKey,
  UsageRecordScope scope = UsageRecordScope.deviceTotal,
  int rxBytes = 60,
  int txBytes = 40,
}) {
  final start = DateTime(2026, 11, 12);
  final end = DateTime(2026, 11, 13);

  return UsageRecord(
    packageId: packageId,
    recordScope: scope,
    appPackageName: scope == UsageRecordScope.appUsage
        ? 'com.example.app'
        : null,
    networkType: NetworkType.mobile,
    periodStartAt: start,
    periodEndAt: end,
    rxBytes: rxBytes,
    txBytes: txBytes,
    source: source,
    sourceKey: sourceKey,
    recordedAt: end,
  );
}

void main() {
  group('InMemoryPackageRepository', () {
    test('hanya satu paket aktif per pengguna', () async {
      final repo = InMemoryPackageRepository();

      final first = await repo.add(createPackage());
      final second = await repo.add(createPackage());

      expect((await repo.getById(first))!.status, PackageStatus.inactive);
      expect((await repo.getById(second))!.status, PackageStatus.active);
      expect((await repo.getActive('u1'))!.id, second);
    });

    test('mengarsipkan paket mempertahankan riwayat penggunaan', () async {
      final packages = InMemoryPackageRepository();
      final categories = InMemoryQuotaCategoryRepository(packages);
      final packageId = await packages.add(createPackage());
      final usage = InMemoryUsageRepository(packages, categories);

      await usage.upsertRecord(createUsageRecord(packageId: packageId));

      final current = await packages.getById(packageId);
      await packages.update(
        current!.copyWith(
          status: PackageStatus.archived,
          updatedAt: DateTime(2026, 11, 15),
        ),
      );

      expect(
        (await packages.getById(packageId))!.status,
        PackageStatus.archived,
      );
      expect(await usage.getRecords(packageId), hasLength(1));
    });

    test('pengguna lain tidak terpengaruh saat paket diaktifkan', () async {
      final repo = InMemoryPackageRepository();

      final first = await repo.add(createPackage());
      final second = await repo.add(createPackage(userId: 'u2'));

      await repo.setActive('u1', first);

      expect((await repo.getById(second))!.status, PackageStatus.active);
    });

    test('menolak aktivasi paket expired, archived, dan kedaluwarsa', () async {
      final repo = InMemoryPackageRepository();

      final expiredId = await repo.add(
        createPackage(status: PackageStatus.expired),
      );

      final archivedId = await repo.add(
        createPackage(status: PackageStatus.archived),
      );

      final pastEndDateId = await repo.add(
        createPackage(
          status: PackageStatus.inactive,
          endDate: DateTime.now().subtract(const Duration(days: 1)),
        ),
      );

      await expectLater(
        repo.setActive('u1', expiredId),
        throwsA(isA<AppException>()),
      );

      await expectLater(
        repo.setActive('u1', archivedId),
        throwsA(isA<AppException>()),
      );

      await expectLater(
        repo.setActive('u1', pastEndDateId),
        throwsA(isA<AppException>()),
      );
    });

    test('markExpired mengubah paket yang lewat tanggal berakhir', () async {
      final repo = InMemoryPackageRepository();

      final oldId = await repo.add(
        createPackage(
          status: PackageStatus.inactive,
          endDate: DateTime.now().subtract(const Duration(days: 1)),
        ),
      );
      final okId = await repo.add(
        createPackage(status: PackageStatus.inactive),
      );

      final changed = await repo.markExpired('u1');

      expect(changed, 1);
      expect((await repo.getById(oldId))!.status, PackageStatus.expired);
      expect((await repo.getById(okId))!.status, PackageStatus.inactive);
    });

    test('validasi masa aktif memakai jam yang disuntikkan', () async {
      final repo = InMemoryPackageRepository(
        clock: () => DateTime(2026, 11, 1),
      );

      final activeId = await repo.add(
        DataPackage(
          userId: 'u1',
          packageName: 'Paket Aktif',
          advertisedTotalQuotaBytes: 10000000000,
          startDate: DateTime(2026, 11, 1),
          endDate: DateTime(2026, 11, 30),
          status: PackageStatus.active,
          createdAt: DateTime(2026, 11, 1),
          updatedAt: DateTime(2026, 11, 1),
        ),
      );

      expect((await repo.getById(activeId))!.status, PackageStatus.active);

      await expectLater(
        repo.add(
          DataPackage(
            userId: 'u1',
            packageName: 'Paket Lewat',
            advertisedTotalQuotaBytes: 10000000000,
            startDate: DateTime(2026, 9, 1),
            endDate: DateTime(2026, 9, 30),
            status: PackageStatus.active,
            createdAt: DateTime(2026, 9, 1),
            updatedAt: DateTime(2026, 9, 1),
          ),
        ),
        throwsA(isA<AppException>()),
      );
    });

    test('kuota awal terpakai dihitung sebagai riwayat pemakaian', () async {
      final repo = InMemoryPackageRepository();

      final withUsage = await repo.add(createPackage(), initialUsedBytes: 1000);
      final withoutUsage = await repo.add(createPackage(userId: 'u2'));

      expect(await repo.hasUsageHistory(withUsage), isTrue);
      expect(await repo.hasUsageHistory(withoutUsage), isFalse);

      await expectLater(repo.delete(withUsage), throwsA(isA<AppException>()));
      await repo.delete(withoutUsage);
      expect(await repo.getById(withoutUsage), isNull);
    });
  });

  group('InMemoryClassificationRuleRepository', () {
    test(
      'classification rules order honors priority and specificity',
      () async {
        final packages = InMemoryPackageRepository();
        final categories = InMemoryQuotaCategoryRepository(packages);
        final packageId = await packages.add(createPackage());
        final main = (await categories.getByPackage(packageId)).single;
        final rules = InMemoryClassificationRuleRepository(
          packages,
          categories,
        );
        final now = DateTime(2026, 11, 15);

        await rules.add(
          ClassificationRule(
            id: 'rule-general',
            quotaCategoryId: main.id!,
            ruleName: 'Semua aplikasi',
            priority: 100,
            isEnabled: true,
            createdAt: now,
          ),
        );
        await rules.add(
          ClassificationRule(
            id: 'rule-specific',
            quotaCategoryId: main.id!,
            ruleName: 'Aplikasi tertentu',
            appPackageName: 'com.example.app',
            startMinute: 0,
            endMinute: 1440,
            priority: 100,
            isEnabled: true,
            createdAt: now,
          ),
        );
        await rules.add(
          ClassificationRule(
            id: 'rule-higher',
            quotaCategoryId: main.id!,
            ruleName: 'Prioritas tertinggi',
            priority: 200,
            isEnabled: true,
            createdAt: now,
          ),
        );

        final ordered = await rules.getByPackage(packageId);
        expect(ordered.map((rule) => rule.id).toList(), [
          'rule-higher',
          'rule-specific',
          'rule-general',
        ]);
      },
    );
  });

  group('InMemoryUsageRepository', () {
    test('catatan otomatis dan manual dapat disimpan terpisah', () async {
      final packages = InMemoryPackageRepository();
      final packageId = await packages.add(createPackage());
      final usage = InMemoryUsageRepository(packages);

      await usage.upsertRecord(
        createUsageRecord(
          packageId: packageId,
          source: UsageSource.android,
          sourceKey: 'android-record-1',
        ),
      );

      await usage.upsertRecordWithAllocations(
        createUsageRecord(
          packageId: packageId,
          source: UsageSource.manual,
          sourceKey: 'manual-record-1',
          scope: UsageRecordScope.manualTotal,
          rxBytes: 200,
          txBytes: 100,
        ),
        (recordId) => [
          UsageAllocation(
            packageId: packageId,
            usageRecordId: recordId,
            allocatedBytes: 300,
            allocationMethod: AllocationMethod.unclassified,
            createdAt: DateTime(2026, 11, 12),
          ),
        ],
      );

      final records = await usage.getRecords(packageId);

      expect(records, hasLength(2));
      expect(
        records.where((record) => record.source == UsageSource.android),
        hasLength(1),
      );
      expect(
        records.where((record) => record.source == UsageSource.manual),
        hasLength(1),
      );
    });

    test('sourceKey yang sama memperbarui catatan yang sudah ada', () async {
      final packages = InMemoryPackageRepository();
      final packageId = await packages.add(createPackage());
      final usage = InMemoryUsageRepository(packages);

      final firstId = await usage.upsertRecord(
        createUsageRecord(packageId: packageId, sourceKey: 'android-record-1'),
      );

      final secondId = await usage.upsertRecord(
        createUsageRecord(
          packageId: packageId,
          sourceKey: 'android-record-1',
          rxBytes: 300,
          txBytes: 200,
        ),
      );

      final records = await usage.getRecords(packageId);

      expect(secondId, firstId);
      expect(records, hasLength(1));
      expect(records.single.totalBytes, 500);
    });

    test('sourceKey tidak boleh digunakan oleh paket berbeda', () async {
      final packages = InMemoryPackageRepository();

      final firstPackageId = await packages.add(createPackage());

      final secondPackageId = await packages.add(createPackage(userId: 'u2'));

      final usage = InMemoryUsageRepository(packages);

      await usage.upsertRecord(
        createUsageRecord(
          packageId: firstPackageId,
          sourceKey: 'shared-source-key',
        ),
      );

      await expectLater(
        usage.upsertRecord(
          createUsageRecord(
            packageId: secondPackageId,
            sourceKey: 'shared-source-key',
          ),
        ),
        throwsA(isA<AppException>()),
      );
    });

    test('total alokasi tidak boleh melebihi pemakaian record', () async {
      final packages = InMemoryPackageRepository();
      final packageId = await packages.add(createPackage());
      final usage = InMemoryUsageRepository(packages);

      final record = createUsageRecord(
        packageId: packageId,
        scope: UsageRecordScope.appUsage,
      );

      expect(
        () => usage.upsertRecordWithAllocations(
          record,
          (recordId) => [
            UsageAllocation(
              packageId: packageId,
              usageRecordId: recordId,
              allocatedBytes: 101,
              allocationMethod: AllocationMethod.unclassified,
              createdAt: DateTime(2026, 11, 12),
            ),
          ],
        ),
        throwsA(isA<AppException>()),
      );
    });

    test('alokasi parsial ditolak dan record tidak disimpan', () async {
      final packages = InMemoryPackageRepository();
      final packageId = await packages.add(createPackage());
      final usage = InMemoryUsageRepository(packages);
      final record = createUsageRecord(
        packageId: packageId,
        scope: UsageRecordScope.appUsage,
      );

      await expectLater(
        usage.upsertRecordWithAllocations(
          record,
          (recordId) => [
            UsageAllocation(
              packageId: packageId,
              usageRecordId: recordId,
              allocatedBytes: 99,
              allocationMethod: AllocationMethod.unclassified,
              createdAt: DateTime(2026, 11, 12),
            ),
          ],
        ),
        throwsA(isA<AppException>()),
      );

      expect(await usage.getRecords(packageId), isEmpty);
    });

    test('kategori dengan alokasi tidak dapat dihapus', () async {
      final packages = InMemoryPackageRepository();
      final categories = InMemoryQuotaCategoryRepository(packages);
      final packageId = await packages.add(createPackage());
      final now = DateTime(2026, 11, 12);
      final categoryId = await categories.add(
        QuotaCategory(
          packageId: packageId,
          categoryName: 'Kuota Sosial',
          categoryType: QuotaCategoryType.social,
          capacityBytes: 1000000000,
          isEnabled: true,
          createdAt: now,
        ),
      );
      final usage = InMemoryUsageRepository(packages, categories);
      final recordId = await usage.upsertRecordWithAllocations(
        createUsageRecord(
          packageId: packageId,
          scope: UsageRecordScope.appUsage,
        ),
        (recordId) => [
          UsageAllocation(
            packageId: packageId,
            usageRecordId: recordId,
            quotaCategoryId: categoryId,
            allocatedBytes: 100,
            allocationMethod: AllocationMethod.manualUser,
            createdAt: now,
          ),
        ],
      );

      await expectLater(
        categories.delete(categoryId),
        throwsA(isA<AppException>()),
      );
      expect(await categories.getById(categoryId), isNotNull);
      expect(await usage.getAllocations(recordId), hasLength(1));
    });

    test('paket dengan riwayat pemakaian tidak dapat dihapus', () async {
      final packages = InMemoryPackageRepository();
      final packageId = await packages.add(createPackage());
      final usage = InMemoryUsageRepository(packages);

      final recordId = await usage.upsertRecordWithAllocations(
        createUsageRecord(
          packageId: packageId,
          scope: UsageRecordScope.appUsage,
        ),
        (recordId) => [
          UsageAllocation(
            packageId: packageId,
            usageRecordId: recordId,
            allocatedBytes: 100,
            allocationMethod: AllocationMethod.unclassified,
            createdAt: DateTime(2026, 11, 12),
          ),
        ],
      );

      expect(await packages.hasUsageHistory(packageId), isTrue);

      await expectLater(
        packages.delete(packageId),
        throwsA(isA<AppException>()),
      );

      // Paket, catatan, dan alokasi tetap utuh.
      expect(await packages.getById(packageId), isNotNull);
      expect(await usage.getRecords(packageId), hasLength(1));
      expect(await usage.getAllocations(recordId), hasLength(1));
    });

    test(
      'paket tanpa riwayat pemakaian dapat dihapus beserta kategorinya',
      () async {
        final packages = InMemoryPackageRepository();
        final categories = InMemoryQuotaCategoryRepository(packages);
        final packageId = await packages.add(createPackage());
        final usage = InMemoryUsageRepository(packages, categories);

        expect(await packages.hasUsageHistory(packageId), isFalse);
        expect(await categories.getByPackage(packageId), hasLength(1));

        await packages.delete(packageId);

        expect(await packages.getById(packageId), isNull);
        expect(await categories.getByPackage(packageId), isEmpty);
        expect(await usage.getRecords(packageId), isEmpty);
      },
    );
  });
}
