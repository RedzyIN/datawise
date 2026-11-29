// Regresi Dashboard setelah perbaikan konflik integrasi (Nero, pekan 5).
//
// Memastikan seluruh fitur yang dipertahankan pada blok import konflik tetap
// dapat dibuka dari Dashboard: Notification Center (Alert History), Usage
// Analytics, Usage Prediction, dan Detail Aplikasi. Grafik beserta tooltip-nya
// juga diperiksa.
import 'package:datawise/features/alerts/alert_provider.dart';
import 'package:datawise/features/auth/auth_provider.dart';
import 'package:datawise/features/dashboard/dashboard_page.dart';
import 'package:datawise/features/dashboard/dashboard_provider.dart';
import 'package:datawise/features/usage_breakdown/usage_breakdown_provider.dart';
import 'package:datawise/models/models.dart';
import 'package:datawise/repositories/in_memory/in_memory_repositories.dart';
import 'package:datawise/repositories/repositories.dart';
import 'package:datawise/services/alert_service.dart';
import 'package:datawise/services/app_usage_sync_service.dart';
import 'package:datawise/services/usage/usage_classification_service.dart';
import 'package:datawise/services/usage_breakdown_service.dart';
import 'package:datawise/services/usage_service.dart';
import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';

class _FakeAuth extends ChangeNotifier implements AuthProvider {
  _FakeAuth(this._user);

  final AppUser? _user;

  @override
  AppUser? get currentUser => _user;

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _Usage implements UsageService {
  _Usage(this.granted);

  final bool granted;

  @override
  Future<bool> hasPermission() async => granted;

  @override
  Future<void> openUsageAccessSettings() async {}

  @override
  Future<bool> openInternetSettings() async => true;

  @override
  Future<AppUsageReading> readAppUsage(DateTime start, DateTime end) async {
    return AppUsageReading(
      status: UsageReadStatus.ok,
      buckets: const [],
      start: start,
      end: end,
      message: null,
    );
  }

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
  Future<UsageReading> refreshToday(DataPackage package) =>
      readMobileUsage(DateTime.now(), DateTime.now());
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

void main() {
  const user = AppUser(uid: 'u1', email: 'sarah@mail.com');

  late InMemoryPackageRepository packages;
  late InMemoryQuotaCategoryRepository categories;
  late InMemoryUsageRepository usage;
  late InMemoryAlertRepository alerts;
  late InMemoryClassificationRuleRepository rules;
  late _Usage monitor;
  late AppUsageSyncService sync;

  setUp(() {
    packages = InMemoryPackageRepository();
    categories = InMemoryQuotaCategoryRepository(packages);
    usage = InMemoryUsageRepository(packages, categories);
    alerts = InMemoryAlertRepository(packages);
    rules = InMemoryClassificationRuleRepository(packages, categories);
    monitor = _Usage(false);

    sync = AppUsageSyncService(
      monitor,
      usage,
      UsageClassificationService(
        ruleRepository: rules,
        categoryRepository: categories,
        usageRepository: usage,
      ),
    );
  });

  Future<String> addPackage() {
    final now = DateTime.now();

    return packages.add(
      DataPackage(
        userId: 'u1',
        packageName: 'Paket Bulanan 30 GB',
        operatorName: 'Telkomsel',
        advertisedTotalQuotaBytes: 30000000000,
        startDate: dateOnly(now.subtract(const Duration(days: 5))),
        endDate: dateOnly(now.add(const Duration(days: 25))),
        status: PackageStatus.active,
        createdAt: now,
        updatedAt: now,
      ),
    );
  }

  Future<void> addUsage(String packageId, int bytes) {
    final now = DateTime.now();
    final start = dateOnly(now);

    return usage.upsertRecord(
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

  Widget app({
    UsageBreakdownProvider? breakdown,
    AlertProvider? alertProvider,
  }) {
    final dashboard = DashboardProvider(
      packages,
      usage,
      monitor,
      _Alert(),
      categoryRepo: categories,
      syncService: sync,
    );

    addTearDown(dashboard.dispose);

    return MultiProvider(
      providers: [
        ChangeNotifierProvider<AuthProvider>.value(value: _FakeAuth(user)),
        ChangeNotifierProvider<DashboardProvider>.value(value: dashboard),
        if (breakdown != null)
          ChangeNotifierProvider<UsageBreakdownProvider>.value(
            value: breakdown,
          ),
        ChangeNotifierProvider<AlertProvider>(
          create: (_) => alertProvider ?? AlertProvider(alerts, packages),
        ),
      ],
      child: const MaterialApp(home: DashboardPage()),
    );
  }

  testWidgets('grafik Dashboard tampil dengan tujuh batang dan tooltip aktif', (
    tester,
  ) async {
    await tester.binding.setSurfaceSize(const Size(412, 1600));
    addTearDown(() => tester.binding.setSurfaceSize(null));

    final id = await addPackage();
    await addUsage(id, 900000000);

    await tester.pumpWidget(app());
    await tester.pumpAndSettle();

    expect(find.text('Pemakaian 7 Hari Terakhir'), findsOneWidget);

    final chart = tester.widget<BarChart>(find.byType(BarChart));

    expect(chart.data.barGroups, hasLength(7));
    expect(chart.data.barTouchData.enabled, isTrue);

    // Tooltip hari ini ditampilkan tanpa perlu disentuh.
    expect(chart.data.barGroups.last.showingTooltipIndicators, isNotEmpty);

    final group = chart.data.barGroups.last;
    final item = chart.data.barTouchData.touchTooltipData.getTooltipItem(
      group,
      chart.data.barGroups.length - 1,
      group.barRods.first,
      0,
    );

    expect(item, isNotNull);
    expect(item!.text, contains('GB'));
  });

  testWidgets('ikon lonceng membuka riwayat notifikasi', (tester) async {
    await tester.binding.setSurfaceSize(const Size(412, 1600));
    addTearDown(() => tester.binding.setSurfaceSize(null));

    final packageId = await addPackage();
    final now = DateTime.now();

    await alerts.createIfAbsent(
      AlertLog(
        packageId: packageId,
        alertType: alertTypeToDb(AlertType.quota20),
        message: 'Sisa kuota utama menipis',
        dedupeKey: '$packageId:quota20:1',
        triggeredAt: now,
        isRead: false,
      ),
    );

    await tester.pumpWidget(app());
    await tester.pumpAndSettle();

    await tester.tap(find.byKey(const ValueKey('header-bell')));
    await tester.pumpAndSettle();

    expect(find.text('Semua Notifikasi'), findsOneWidget);
  });

  testWidgets('tombol Analitik membuka halaman Usage Analytics', (
    tester,
  ) async {
    await tester.binding.setSurfaceSize(const Size(412, 1600));
    addTearDown(() => tester.binding.setSurfaceSize(null));

    final id = await addPackage();
    await addUsage(id, 500000000);

    await tester.pumpWidget(app());
    await tester.pumpAndSettle();

    await tester.ensureVisible(find.text('Analitik'));
    await tester.tap(find.text('Analitik'));
    await tester.pumpAndSettle();

    expect(find.text('Tren Pemakaian'), findsOneWidget);
    expect(find.text('Sumber Data'), findsOneWidget);
  });

  testWidgets('kartu prediksi membuka halaman Usage Prediction', (
    tester,
  ) async {
    await tester.binding.setSurfaceSize(const Size(412, 1600));
    addTearDown(() => tester.binding.setSurfaceSize(null));

    final id = await addPackage();
    await addUsage(id, 500000000);

    await tester.pumpWidget(app());
    await tester.pumpAndSettle();

    await tester.ensureVisible(find.text('Prediksi Kuota'));
    await tester.tap(find.text('Prediksi Kuota'));
    await tester.pumpAndSettle();

    expect(find.text('Perkiraan Kuota Habis'), findsOneWidget);
    expect(find.text('Dasar Prediksi'), findsOneWidget);
  });

  testWidgets('Detail Aplikasi tetap dapat dibuka dari Dashboard', (
    tester,
  ) async {
    await tester.binding.setSurfaceSize(const Size(412, 1600));
    addTearDown(() => tester.binding.setSurfaceSize(null));

    final id = await addPackage();
    await addUsage(id, 500000000);

    final breakdown = UsageBreakdownProvider(
      UsageBreakdownService(usage),
      sync,
      monitor,
    );

    addTearDown(breakdown.dispose);

    await tester.pumpWidget(app(breakdown: breakdown));
    await tester.pumpAndSettle();

    await tester.ensureVisible(find.text('Detail Aplikasi'));
    await tester.tap(find.text('Detail Aplikasi'));
    await tester.pumpAndSettle();

    expect(find.text('Izin Usage Access belum diberikan'), findsOneWidget);
    expect(find.text('Beri Izin Usage Access'), findsOneWidget);
  });
}
