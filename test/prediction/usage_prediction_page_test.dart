import 'package:datawise/features/dashboard/dashboard_provider.dart';
import 'package:datawise/features/prediction/usage_prediction_page.dart';
import 'package:datawise/models/models.dart';
import 'package:datawise/repositories/repositories.dart';
import 'package:datawise/services/alert_service.dart';
import 'package:datawise/services/usage_service.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';

class _Usage implements UsageService {
  @override
  Future<bool> hasPermission() async => false;

  @override
  Future<void> openUsageAccessSettings() async {}

  @override
  Future<void> openInternetSettings() async {}

  @override
  Future<UsageReading> readMobileUsage(DateTime start, DateTime end) async {
    final now = DateTime.now();

    return UsageReading(
      status: UsageReadStatus.ok,
      totalBytes: 0,
      start: dateOnly(now),
      end: now,
      message: null,
    );
  }

  @override
  Future<UsageReading> refreshToday(DataPackage package) async {
    return readMobileUsage(DateTime.now(), DateTime.now());
  }
}

class _Alert implements AlertService {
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

Widget _app(DashboardProvider dashboard) {
  return ChangeNotifierProvider<DashboardProvider>.value(
    value: dashboard,
    child: const MaterialApp(home: UsagePredictionPage(userId: 'u1')),
  );
}

Future<void> _addDeviceUsage(
  InMemoryUsageRepository repository,
  String packageId,
  DateTime date,
  int bytes,
) async {
  final start = dateOnly(date);

  await repository.upsertRecord(
    UsageRecord(
      packageId: packageId,
      recordScope: UsageRecordScope.deviceTotal,
      networkType: NetworkType.mobile,
      periodStartAt: start,
      periodEndAt: start.add(const Duration(days: 1)),
      rxBytes: bytes,
      txBytes: 0,
      source: UsageSource.android,
      recordedAt: start.add(const Duration(days: 1)),
    ),
  );
}

void main() {
  late InMemoryPackageRepository packages;
  late InMemoryQuotaCategoryRepository categories;
  late InMemoryUsageRepository usage;

  Future<String> addPackage() {
    final now = DateTime.now();

    return packages.add(
      DataPackage(
        userId: 'u1',
        packageName: 'Paket Bulanan 30 GB',
        operatorName: 'Telkomsel',
        advertisedTotalQuotaBytes: 30 * 1000000000,
        startDate: dateOnly(now.subtract(const Duration(days: 5))),
        endDate: dateOnly(now.add(const Duration(days: 25))),
        status: PackageStatus.active,
        createdAt: now,
        updatedAt: now,
      ),
    );
  }

  DashboardProvider build() => DashboardProvider(
    packages,
    usage,
    _Usage(),
    _Alert(),
    categoryRepo: categories,
  );

  setUp(() {
    packages = InMemoryPackageRepository();
    categories = InMemoryQuotaCategoryRepository(packages);
    usage = InMemoryUsageRepository(packages, categories);
  });

  testWidgets('tiga hari catatan menampilkan prediksi aktif', (tester) async {
    await tester.binding.setSurfaceSize(const Size(412, 1400));
    addTearDown(() => tester.binding.setSurfaceSize(null));

    final id = await addPackage();
    final now = DateTime.now();

    for (var i = 0; i < 3; i++) {
      await _addDeviceUsage(
        usage,
        id,
        now.subtract(Duration(days: i)),
        100000000,
      );
    }

    final dashboard = build();
    await dashboard.refresh('u1');

    await tester.pumpWidget(_app(dashboard));
    await tester.pumpAndSettle();

    expect(find.text('Prediksi aktif'), findsOneWidget);
    expect(find.text('Aman sampai masa aktif'), findsOneWidget);
    expect(find.text('3 dari 7 hari'), findsOneWidget);
    expect(find.text('3 hari tercatat'), findsOneWidget);

    await tester.tap(find.text('14 hari'));
    await tester.pumpAndSettle();

    expect(find.text('3 dari 14 hari'), findsOneWidget);

    dashboard.dispose();
  });

  testWidgets('histori kurang dari tiga hari menandai belum aktif', (
    tester,
  ) async {
    await tester.binding.setSurfaceSize(const Size(412, 1400));
    addTearDown(() => tester.binding.setSurfaceSize(null));

    final id = await addPackage();

    await _addDeviceUsage(
      usage,
      id,
      DateTime.now().subtract(const Duration(days: 1)),
      200000000,
    );

    final dashboard = build();
    await dashboard.refresh('u1');

    await tester.pumpWidget(_app(dashboard));
    await tester.pumpAndSettle();

    expect(find.text('Belum aktif'), findsWidgets);
    expect(
      find.textContaining('minimal 3 hari catatan tersimpan'),
      findsWidgets,
    );
    expect(find.text('1 hari tercatat'), findsOneWidget);

    dashboard.dispose();
  });
}
