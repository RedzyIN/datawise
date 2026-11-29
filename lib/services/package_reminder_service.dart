// Pengingat masa aktif paket (PRD minggu 3: Package Renewal Reminder).
//
// Berbeda dari Smart Alert `expiring1d` yang baru terbentuk ketika evaluasi
// berjalan, pengingat ini DIJADWALKAN lebih dulu ke Android pada
// (end_date - 1 hari) pukul 09.00 waktu pengguna. Dengan begitu pengingat tetap
// berbunyi walaupun aplikasi sedang ditutup dan WorkManager belum berjalan.
//
// Jadwal diperbarui setiap kali paket berubah (tambah, edit, aktivasi, arsip,
// hapus) dan didaftarkan ulang saat sesi dimulai.
import '../models/models.dart';
import '../repositories/package_repository.dart';
import '../repositories/settings_repository.dart';
import 'alert_dedupe.dart';
import 'local_notification_service.dart';
import 'schedule_timezone.dart';

class PackageReminderService {
  PackageReminderService(
    this._packageRepository,
    this._notifications, {
    this.settingsRepository,
    DateTime Function()? now,
  }) : _now = now ?? DateTime.now;

  final PackageRepository _packageRepository;
  final LocalNotificationService _notifications;

  /// Sumber zona waktu pengguna; opsional agar service dapat dipakai tanpa
  /// pengaturan (zona perangkat dipakai sebagai fallback).
  final SettingsRepository? settingsRepository;
  final DateTime Function() _now;

  /// Jam pengingat pada hari sebelum masa aktif berakhir.
  static const int reminderHour = 9;
  static const int reminderMinute = 0;

  /// Id notifikasi stabil per paket, sehingga pembaruan jadwal mengganti
  /// pengingat lama (tidak menumpuk).
  static int notificationIdFor(String packageId) {
    return stableNotificationId('package_expiry_reminder:$packageId');
  }

  /// Menyelaraskan pengingat seluruh paket milik [userId].
  ///
  /// Paket ACTIVE yang masa aktifnya belum lewat mendapat satu pengingat di
  /// hari sebelum `endDate`; paket lain (arsip, kedaluwarsa, atau jadwal yang
  /// sudah lewat) pengingatnya dibatalkan.
  Future<void> syncForUser(String userId) async {
    if (userId.trim().isEmpty) return;

    final packages = await _packageRepository.getAll(userId);
    final timezoneId = await _timezoneFor(userId);
    final now = _now();

    for (final package in packages) {
      final packageId = package.id;

      if (packageId == null || packageId.isEmpty) continue;

      final at = _reminderAt(package);

      final shouldSchedule =
          package.status == PackageStatus.active &&
          !package.isExpiredAt(now) &&
          at != null &&
          at.isAfter(now);

      if (!shouldSchedule) {
        await _notifications.cancelReminder(notificationIdFor(packageId));
        continue;
      }

      await _notifications.scheduleOnce(
        id: notificationIdFor(packageId),
        title: 'Paket berakhir besok',
        body:
            '${package.packageName} akan berakhir besok. '
            'Perpanjang paket agar pemantauan kuota tetap berjalan.',
        scheduledAt: at,
        timezoneId: timezoneId,
      );
    }
  }

  /// Membatalkan pengingat satu paket (dipakai sebelum paket dihapus).
  Future<void> cancelFor(String packageId) {
    return _notifications.cancelReminder(notificationIdFor(packageId));
  }

  DateTime? _reminderAt(DataPackage package) {
    final end = dateOnly(package.endDate);
    final day = end.subtract(const Duration(days: 1));

    return DateTime(day.year, day.month, day.day, reminderHour, reminderMinute);
  }

  Future<String> _timezoneFor(String userId) async {
    String? zone;

    try {
      zone = (await settingsRepository?.getByUserId(userId))?.timezoneId;
    } catch (_) {
      zone = null;
    }

    return resolveScheduleLocation(zone).name;
  }
}
