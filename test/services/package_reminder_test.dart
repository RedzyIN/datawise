// Pengingat masa aktif paket dijadwalkan lebih dulu ke Android, sehingga tetap
// berbunyi saat aplikasi ditutup, dan dibatalkan ketika paket berubah.
import 'package:datawise/models/models.dart';
import 'package:datawise/repositories/repositories.dart';
import 'package:datawise/services/local_notification_service.dart';
import 'package:datawise/services/package_reminder_service.dart';
import 'package:flutter_test/flutter_test.dart';

class _FakeNotifications implements LocalNotificationService {
  final List<({int id, String title, DateTime at, String timezoneId})>
  scheduled = [];
  final List<int> cancelled = [];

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
  }) async {
    scheduled.add((
      id: id,
      title: title,
      at: scheduledAt,
      timezoneId: timezoneId,
    ));
    return true;
  }

  @override
  Future<void> cancelReminder(int id) async {
    cancelled.add(id);
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

void main() {
  final now = DateTime(2026, 11, 30, 10);

  late InMemoryPackageRepository packages;
  late InMemorySettingsRepository settings;
  late _FakeNotifications notifications;
  late PackageReminderService service;

  setUp(() {
    // Jam repository disamakan dengan jam service agar masa aktif fixture
    // tetap valid kapan pun pengujian dijalankan.
    packages = InMemoryPackageRepository(clock: () => now);
    settings = InMemorySettingsRepository();
    notifications = _FakeNotifications();
    service = PackageReminderService(
      packages,
      notifications,
      settingsRepository: settings,
      now: () => now,
    );
  });

  Future<String> addPackage({
    required DateTime endDate,
    PackageStatus status = PackageStatus.active,
  }) {
    return packages.add(
      DataPackage(
        userId: 'u1',
        packageName: 'Paket Uji',
        operatorName: 'Telkomsel',
        advertisedTotalQuotaBytes: 10 * 1024 * 1024 * 1024,
        startDate: DateTime(2026, 11, 1),
        endDate: endDate,
        status: status,
        createdAt: DateTime(2026, 11, 1),
        updatedAt: DateTime(2026, 11, 1),
      ),
    );
  }

  test('menjadwalkan pengingat pada H-1 pukul 09.00 zona pengguna', () async {
    await settings.upsert(
      UserSetting(
        userId: 'u1',
        themeMode: 'LIGHT',
        paletteKey: 'TEAL',
        notificationsEnabled: true,
        timezoneId: 'Asia/Jakarta',
        updatedAt: now,
      ),
    );

    final packageId = await addPackage(endDate: DateTime(2026, 12, 10));

    await service.syncForUser('u1');

    expect(notifications.scheduled, hasLength(1));

    final reminder = notifications.scheduled.single;
    expect(reminder.id, PackageReminderService.notificationIdFor(packageId));
    expect(reminder.at, DateTime(2026, 12, 9, 9));
    expect(reminder.timezoneId, 'Asia/Jakarta');
    expect(reminder.title, 'Paket berakhir besok');
  });

  test('paket yang diperpanjang memindahkan jadwal, bukan menambah', () async {
    final packageId = await addPackage(endDate: DateTime(2026, 12, 10));

    await service.syncForUser('u1');

    final pkg = await packages.getById(packageId);
    await packages.update(pkg!.copyWith(endDate: DateTime(2026, 12, 20)));

    notifications.scheduled.clear();

    await service.syncForUser('u1');

    expect(notifications.scheduled, hasLength(1));
    expect(notifications.scheduled.single.at, DateTime(2026, 12, 19, 9));
    expect(
      notifications.scheduled.single.id,
      PackageReminderService.notificationIdFor(packageId),
      reason: 'id stabil agar pengingat lama diganti',
    );
  });

  test('paket arsip/kedaluwarsa membatalkan pengingat', () async {
    await addPackage(
      endDate: DateTime(2026, 12, 10),
      status: PackageStatus.archived,
    );
    await addPackage(
      endDate: DateTime(2026, 11, 20),
      status: PackageStatus.expired,
    );

    await service.syncForUser('u1');

    expect(notifications.scheduled, isEmpty);
    expect(notifications.cancelled, hasLength(2));
  });

  test('paket yang dihapus membatalkan pengingatnya', () async {
    final packageId = await addPackage(endDate: DateTime(2026, 12, 10));

    await service.cancelFor(packageId);

    expect(
      notifications.cancelled,
      contains(PackageReminderService.notificationIdFor(packageId)),
    );
  });

  test('pengingat hari ini yang sudah lewat tidak dijadwalkan', () async {
    // endDate besok => pengingat hari ini 09.00, sedangkan sekarang 10.00.
    await addPackage(endDate: DateTime(2026, 12, 1));

    await service.syncForUser('u1');

    expect(notifications.scheduled, isEmpty);
    expect(notifications.cancelled, hasLength(1));
  });

  test('UID kosong tidak memproses apa pun', () async {
    await service.syncForUser('   ');

    expect(notifications.scheduled, isEmpty);
    expect(notifications.cancelled, isEmpty);
  });
}
