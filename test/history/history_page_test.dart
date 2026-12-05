// Pengujian Package History (Kiki, pekan 5).
import 'package:datawise/features/alerts/alert_provider.dart';
import 'package:datawise/features/auth/auth_provider.dart';
import 'package:datawise/features/history/history_detail_provider.dart';
import 'package:datawise/features/history/history_page.dart';
import 'package:datawise/features/package/package_provider.dart';
import 'package:datawise/models/models.dart';
import 'package:datawise/repositories/in_memory/in_memory_repositories.dart';
import 'package:datawise/repositories/quota_category_repository.dart';
import 'package:datawise/repositories/usage_repository.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';

class _FakeAuth extends ChangeNotifier implements AuthProvider {
  _FakeAuth(this._user);

  final AppUser? _user;

  @override
  AppUser? get currentUser => _user;

  @override
  AuthStatus get status =>
      _user == null ? AuthStatus.unauthenticated : AuthStatus.authenticated;

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

DataPackage _package({
  required String userId,
  required String name,
  required PackageStatus status,
  required DateTime endDate,
}) {
  final start = DateTime(2026, 1, 1);

  return DataPackage(
    userId: userId,
    packageName: name,
    operatorName: 'Telkomsel',
    advertisedTotalQuotaBytes: 10000000000,
    startDate: start,
    endDate: endDate,
    status: status,
    createdAt: start,
    updatedAt: start,
  );
}

void main() {
  const user = AppUser(uid: 'u1', email: 'sarah@mail.com');

  late InMemoryPackageRepository packages;
  late InMemoryQuotaCategoryRepository categories;
  late InMemoryUsageRepository usage;
  late InMemoryAlertRepository alerts;

  setUp(() {
    packages = InMemoryPackageRepository();
    categories = InMemoryQuotaCategoryRepository(packages);
    usage = InMemoryUsageRepository(packages, categories);
    alerts = InMemoryAlertRepository(packages);
  });

  Widget app({AppUser? signedIn = user}) {
    return MultiProvider(
      providers: [
        ChangeNotifierProvider<AuthProvider>.value(value: _FakeAuth(signedIn)),
        ChangeNotifierProvider<PackageProvider>(
          create: (_) => PackageProvider(packages, usageRepo: usage),
        ),
        ChangeNotifierProvider<AlertProvider>(
          create: (_) => AlertProvider(alerts, packages),
        ),
        Provider<QuotaCategoryRepository>.value(value: categories),
        Provider<UsageRepository>.value(value: usage),
        ChangeNotifierProvider<HistoryDetailProvider>(
          create: (_) => HistoryDetailProvider(usage, categories),
        ),
      ],
      child: const MaterialApp(home: Scaffold(body: HistoryPage())),
    );
  }

  testWidgets('riwayat menampilkan paket kedaluwarsa dan diarsipkan', (
    tester,
  ) async {
    await tester.binding.setSurfaceSize(const Size(412, 1400));
    addTearDown(() => tester.binding.setSurfaceSize(null));

    await packages.add(
      _package(
        userId: 'u1',
        name: 'Paket Aktif',
        status: PackageStatus.active,
        endDate: dateOnly(DateTime.now().add(const Duration(days: 30))),
      ),
    );
    await packages.add(
      _package(
        userId: 'u1',
        name: 'Paket Kedaluwarsa',
        status: PackageStatus.expired,
        endDate: DateTime(2026, 10, 31),
      ),
    );
    await packages.add(
      _package(
        userId: 'u1',
        name: 'Paket Diarsipkan',
        status: PackageStatus.archived,
        endDate: DateTime(2026, 9, 30),
      ),
    );

    await tester.pumpWidget(app());
    await tester.pumpAndSettle();

    expect(find.text('Riwayat Paket'), findsOneWidget);
    expect(find.text('2 paket tersimpan'), findsOneWidget);
    expect(find.text('Paket Kedaluwarsa'), findsOneWidget);
    expect(find.text('Paket Diarsipkan'), findsOneWidget);
    expect(find.text('Kedaluwarsa'), findsOneWidget);
    expect(find.text('Diarsipkan'), findsOneWidget);

    // Paket yang masih aktif tidak termasuk riwayat.
    expect(find.text('Paket Aktif'), findsNothing);
  });

  testWidgets('riwayat kosong menampilkan keadaan kosong', (tester) async {
    await tester.binding.setSurfaceSize(const Size(412, 1400));
    addTearDown(() => tester.binding.setSurfaceSize(null));

    await packages.add(
      _package(
        userId: 'u1',
        name: 'Paket Aktif',
        status: PackageStatus.active,
        endDate: dateOnly(DateTime.now().add(const Duration(days: 30))),
      ),
    );

    await tester.pumpWidget(app());
    await tester.pumpAndSettle();

    expect(find.text('Belum Ada Riwayat Paket'), findsOneWidget);
    expect(find.text('2 paket tersimpan'), findsNothing);
  });

  testWidgets('riwayat diurutkan dari masa berlaku terbaru', (tester) async {
    await tester.binding.setSurfaceSize(const Size(412, 1400));
    addTearDown(() => tester.binding.setSurfaceSize(null));

    await packages.add(
      _package(
        userId: 'u1',
        name: 'Paket Lama',
        status: PackageStatus.expired,
        endDate: DateTime(2026, 10, 31),
      ),
    );
    await packages.add(
      _package(
        userId: 'u1',
        name: 'Paket Baru',
        status: PackageStatus.expired,
        endDate: DateTime(2026, 12, 20),
      ),
    );

    await tester.pumpWidget(app());
    await tester.pumpAndSettle();

    final newer = tester.getTopLeft(find.text('Paket Baru')).dy;
    final older = tester.getTopLeft(find.text('Paket Lama')).dy;

    expect(newer, lessThan(older));
  });

  testWidgets('paket nonaktif diberi label Belum Aktif', (tester) async {
    await tester.binding.setSurfaceSize(const Size(412, 1400));
    addTearDown(() => tester.binding.setSurfaceSize(null));

    // Masa berlaku masih berjalan sehingga tidak ditandai EXPIRED otomatis.
    await packages.add(
      _package(
        userId: 'u1',
        name: 'Paket Nonaktif',
        status: PackageStatus.inactive,
        endDate: dateOnly(DateTime.now().add(const Duration(days: 30))),
      ),
    );

    await tester.pumpWidget(app());
    await tester.pumpAndSettle();

    expect(find.text('Paket Nonaktif'), findsOneWidget);
    expect(find.text('Belum Aktif'), findsOneWidget);
  });

  testWidgets('riwayat hanya memuat data akun yang sedang aktif', (
    tester,
  ) async {
    await tester.binding.setSurfaceSize(const Size(412, 1400));
    addTearDown(() => tester.binding.setSurfaceSize(null));

    await packages.add(
      _package(
        userId: 'u1',
        name: 'Paket Milik Sarah',
        status: PackageStatus.expired,
        endDate: DateTime(2026, 10, 31),
      ),
    );
    await packages.add(
      _package(
        userId: 'u2',
        name: 'Paket Milik Akun Lain',
        status: PackageStatus.expired,
        endDate: DateTime(2026, 10, 31),
      ),
    );

    await tester.pumpWidget(app());
    await tester.pumpAndSettle();

    expect(find.text('Paket Milik Sarah'), findsOneWidget);
    expect(find.text('Paket Milik Akun Lain'), findsNothing);
  });

  testWidgets('mengetuk kartu riwayat membuka halaman detail', (tester) async {
    await tester.binding.setSurfaceSize(const Size(412, 1400));
    addTearDown(() => tester.binding.setSurfaceSize(null));

    await packages.add(
      _package(
        userId: 'u1',
        name: 'Paket Kedaluwarsa',
        status: PackageStatus.expired,
        endDate: DateTime(2026, 10, 31),
      ),
    );

    await tester.pumpWidget(app());
    await tester.pumpAndSettle();

    await tester.tap(find.text('Paket Kedaluwarsa'));
    await tester.pumpAndSettle();

    expect(find.text('Detail Riwayat'), findsOneWidget);
    expect(find.text('Ringkasan Pemakaian'), findsOneWidget);
    expect(find.text('Pemakaian per Kategori'), findsOneWidget);

    // Riwayat tanpa pemakaian tetap dapat dibuka.
    expect(find.text('Belum ada catatan pemakaian.'), findsOneWidget);
  });

  testWidgets('tanpa login menampilkan ajakan masuk', (tester) async {
    await tester.binding.setSurfaceSize(const Size(412, 1400));
    addTearDown(() => tester.binding.setSurfaceSize(null));

    await tester.pumpWidget(app(signedIn: null));
    await tester.pumpAndSettle();

    expect(
      find.text('Silakan masuk untuk melihat riwayat paket.'),
      findsOneWidget,
    );
  });
}
