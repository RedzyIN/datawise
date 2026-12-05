// Status paket: satu sumber logika untuk badge/daftar/riwayat.
import 'package:datawise/core/constants.dart';
import 'package:datawise/features/package/package_provider.dart';
import 'package:datawise/models/models.dart';
import 'package:datawise/repositories/repositories.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  const gb = kBytesPerGB;
  final now = DateTime(2026, 12, 1);

  DataPackage buildPackage({
    PackageStatus status = PackageStatus.active,
    int quotaBytes = 10 * gb,
    DateTime? startDate,
    DateTime? endDate,
  }) {
    return DataPackage(
      id: 'p1',
      userId: 'u1',
      packageName: 'Paket Uji',
      advertisedTotalQuotaBytes: quotaBytes,
      startDate: startDate ?? now.subtract(const Duration(days: 5)),
      endDate: endDate ?? now.add(const Duration(days: 10)),
      status: status,
      createdAt: now,
      updatedAt: now,
    );
  }

  group('resolvePackageLifecycle', () {
    test('paket aktif dengan sisa kuota berstatus aktif', () {
      expect(
        resolvePackageLifecycle(buildPackage(), usedBytes: 4 * gb, now: now),
        PackageLifecycle.active,
      );
    });

    test('kuota tepat nol berstatus Kuota Habis', () {
      expect(
        resolvePackageLifecycle(buildPackage(), usedBytes: 10 * gb, now: now),
        PackageLifecycle.quotaExhausted,
      );
    });

    test('pemakaian melebihi kuota tetap Kuota Habis', () {
      expect(
        resolvePackageLifecycle(buildPackage(), usedBytes: 12 * gb, now: now),
        PackageLifecycle.quotaExhausted,
      );
    });

    test('kuota habis tidak bergantung pada tanggal berakhir', () {
      // Masih jauh dari tanggal berakhir.
      expect(
        resolvePackageLifecycle(
          buildPackage(endDate: now.add(const Duration(days: 60))),
          usedBytes: 10 * gb,
          now: now,
        ),
        PackageLifecycle.quotaExhausted,
      );
    });

    test('tanggal mulai belum tiba berstatus Belum Aktif', () {
      expect(
        resolvePackageLifecycle(
          buildPackage(startDate: now.add(const Duration(days: 2))),
          usedBytes: 0,
          now: now,
        ),
        PackageLifecycle.notStarted,
      );
    });

    test('masa aktif berakhir berstatus Kedaluwarsa', () {
      expect(
        resolvePackageLifecycle(
          buildPackage(endDate: now.subtract(const Duration(days: 1))),
          usedBytes: 0,
          now: now,
        ),
        PackageLifecycle.expired,
      );
    });

    test('arsip manual menang atas kuota habis', () {
      expect(
        resolvePackageLifecycle(
          buildPackage(status: PackageStatus.archived),
          usedBytes: 10 * gb,
          now: now,
        ),
        PackageLifecycle.archived,
      );
    });

    test('kedaluwarsa menang atas kuota habis', () {
      expect(
        resolvePackageLifecycle(
          buildPackage(endDate: now.subtract(const Duration(days: 3))),
          usedBytes: 10 * gb,
          now: now,
        ),
        PackageLifecycle.expired,
      );
    });

    test('status database expired tetap Kedaluwarsa walau kuota tersisa', () {
      expect(
        resolvePackageLifecycle(
          buildPackage(status: PackageStatus.expired),
          usedBytes: 0,
          now: now,
        ),
        PackageLifecycle.expired,
      );
    });

    test('setiap status memiliki label yang ditampilkan', () {
      expect(PackageLifecycle.archived.label, 'Diarsipkan');
      expect(PackageLifecycle.expired.label, 'Kedaluwarsa');
      expect(PackageLifecycle.notStarted.label, 'Belum Aktif');
      expect(PackageLifecycle.quotaExhausted.label, 'Kuota Habis');
      expect(PackageLifecycle.active.label, 'Aktif');
      expect(PackageLifecycle.inactive.label, 'Belum Aktif');
    });
  });

  group('perilaku paket saat kuota habis', () {
    late InMemoryPackageRepository packages;
    late InMemoryQuotaCategoryRepository categories;
    late InMemoryUsageRepository usage;

    setUp(() {
      packages = InMemoryPackageRepository();
      categories = InMemoryQuotaCategoryRepository(packages);
      usage = InMemoryUsageRepository(packages, categories);
    });

    Future<String> addPackage({int initialUsed = 10 * gb}) async {
      final id = await packages.add(
        DataPackage(
          userId: 'u1',
          packageName: 'Paket Habis',
          advertisedTotalQuotaBytes: 10 * gb,
          startDate: dateOnly(now.subtract(const Duration(days: 2))),
          endDate: dateOnly(now.add(const Duration(days: 20))),
          status: PackageStatus.active,
          createdAt: now,
          updatedAt: now,
        ),
      );

      final main = (await categories.getByPackage(id)).single;
      final today = dateOnly(now);

      await usage.upsertRecordWithAllocations(
        UsageRecord(
          packageId: id,
          recordScope: UsageRecordScope.manualTotal,
          networkType: NetworkType.mobile,
          periodStartAt: today,
          periodEndAt: today.add(const Duration(hours: 1)),
          rxBytes: initialUsed,
          txBytes: 0,
          source: UsageSource.manual,
          sourceKey: 'manual-habis',
          recordedAt: now,
        ),
        (usageRecordId) => [
          UsageAllocation(
            packageId: id,
            usageRecordId: usageRecordId,
            quotaCategoryId: main.id,
            allocatedBytes: initialUsed,
            allocationMethod: AllocationMethod.manualUser,
            createdAt: now,
          ),
        ],
      );

      return id;
    }

    test(
      'kuota habis otomatis menonaktifkan paket, tidak mengarsipkan',
      () async {
        final id = await addPackage();

        final provider = PackageProvider(packages, usageRepo: usage);
        await provider.load('u1');

        final stored = (await packages.getById(id))!;

        expect(stored.status, PackageStatus.inactive);
        expect(provider.packages.single.id, id);
        expect(
          provider.lifecycleOf(provider.packages.single),
          PackageLifecycle.quotaExhausted,
        );
        expect(provider.activePackage, isNull);
        expect(provider.usedBytesFor(id), 10 * gb);
      },
    );

    test('paket kuota habis tidak dipakai sebagai paket aktif baru', () async {
      await addPackage();

      final provider = PackageProvider(packages, usageRepo: usage);
      await provider.load('u1');

      final active = await packages.getActive('u1');
      expect(active, isNull);
      expect(provider.activePackage, isNull);
    });

    test('paket kuota habis tidak dapat dijadikan paket utama lagi', () async {
      final id = await addPackage();

      final provider = PackageProvider(packages, usageRepo: usage);
      await provider.load('u1');

      final ok = await provider.setActive('u1', id);

      expect(ok, isFalse);
      expect(provider.errorMessage, contains('Kuota paket ini sudah habis'));
      expect((await packages.getById(id))!.status, PackageStatus.inactive);
    });

    test('membuka ulang aplikasi tidak mengaktifkan paket lama', () async {
      final id = await addPackage();

      await PackageProvider(packages, usageRepo: usage).load('u1');

      // Simulasi aplikasi dibuka kembali dengan provider baru.
      final reopened = PackageProvider(packages, usageRepo: usage);
      await reopened.load('u1');

      expect((await packages.getById(id))!.status, PackageStatus.inactive);
      expect(reopened.activePackage, isNull);
    });

    test('arsip manual tetap Arsip, bukan Kuota Habis', () async {
      final id = await addPackage(initialUsed: 0);

      final provider = PackageProvider(packages, usageRepo: usage);
      await provider.load('u1');

      expect(await provider.archivePackage(id, 'u1'), isTrue);

      final archived = provider.findById(id)!;
      expect(archived.status, PackageStatus.archived);
      expect(provider.lifecycleOf(archived), PackageLifecycle.archived);
    });

    test('paket dengan sisa kuota tetap aktif', () async {
      final id = await addPackage(initialUsed: 3 * gb);

      final provider = PackageProvider(packages, usageRepo: usage);
      await provider.load('u1');

      final stored = (await packages.getById(id))!;

      expect(stored.status, PackageStatus.active);
      expect(provider.lifecycleOf(stored), PackageLifecycle.active);
      expect((await packages.getActive('u1'))?.id, id);
    });
  });
}
