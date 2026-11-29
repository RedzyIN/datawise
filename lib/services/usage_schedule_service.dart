// PEMILIK: Anggota C (Kiki). Pekan 4 (PRD 12.3, FUT-06) - Usage Schedule.
//
// Service jadwal pengingat pemakaian. Tanggung jawabnya:
// 1. menyimpan jadwal lewat UsageScheduleRepository (SQLite),
// 2. menghitung waktu pengingat berikutnya pada zona waktu pengguna,
// 3. mendaftarkan/membatalkan notifikasi lokal yang sudah tersedia.
//
// Service ini TIDAK memutus koneksi: tidak ada pemanggilan pengaturan jaringan,
// tidak ada perubahan mobile data/Wi-Fi. Pengingat hanya berupa notifikasi.
import 'package:timezone/data/latest.dart' as tzdata;
import 'package:timezone/timezone.dart' as tz;

import '../models/models.dart';
import '../repositories/repositories.dart';
import 'local_notification_service.dart';
import 'schedule_timezone.dart';

class UsageScheduleService {
  UsageScheduleService(
    this._repository,
    this._notifier, {
    DateTime Function()? now,
  }) : _now = now ?? DateTime.now;

  final UsageScheduleRepository _repository;
  final LocalNotificationService _notifier;
  final DateTime Function() _now;

  /// Seluruh jadwal milik [userId].
  Future<List<UsageSchedule>> load(String userId) =>
      _repository.getByUser(userId);

  /// Membuat atau memperbarui satu jadwal, lalu menyegarkan pengingat.
  Future<UsageSchedule> save({
    UsageSchedule? existing,
    required String userId,
    required String label,
    required int hour,
    required int minute,
    required int daysMask,
    required bool enabled,
    String? timezoneId,
  }) async {
    final trimmed = label.trim();

    if (trimmed.isEmpty) {
      throw const AppException(
        AppException.validation,
        'Nama jadwal wajib diisi.',
      );
    }

    if (hour < 0 || hour > 23) {
      throw const AppException(
        AppException.validation,
        'Jam jadwal harus antara 00 dan 23.',
      );
    }

    if (minute < 0 || minute > 59) {
      throw const AppException(
        AppException.validation,
        'Menit jadwal harus antara 00 dan 59.',
      );
    }

    if (daysMask < 1 || daysMask > UsageSchedule.allDaysMask) {
      throw const AppException(
        AppException.validation,
        'Pilih minimal satu hari untuk jadwal ini.',
      );
    }

    final now = _now();
    final schedule = UsageSchedule(
      id: existing?.id ?? _newId(userId),
      userId: userId,
      label: trimmed,
      hour: hour,
      minute: minute,
      daysMask: daysMask,
      enabled: enabled,
      createdAt: existing?.createdAt ?? now,
      updatedAt: now,
    );

    await _repository.upsert(schedule);
    await applyReminders(userId, timezoneId: timezoneId);

    return schedule;
  }

  /// Menghapus jadwal beserta pengingatnya.
  Future<void> delete(String id, String userId, {String? timezoneId}) async {
    await _repository.delete(id, userId);
    await _cancelSchedule(id);
    await applyReminders(userId, timezoneId: timezoneId);
  }

  /// Mendaftarkan ulang seluruh pengingat milik [userId].
  ///
  /// Dipanggil setiap jadwal dimuat agar perubahan zona waktu atau pergantian
  /// hari tetap dihitung dari waktu sekarang, dan agar tidak ada pengingat
  /// ganda: seluruh id milik jadwal dibatalkan lebih dulu, lalu didaftarkan
  /// sekali untuk setiap hari yang dipilih.
  Future<void> applyReminders(String userId, {String? timezoneId}) async {
    final schedules = await _repository.getByUser(userId);

    for (final schedule in schedules) {
      await _cancelSchedule(schedule.id);
    }

    final location = resolveScheduleLocation(timezoneId);

    for (final schedule in schedules) {
      final id = schedule.id;
      if (id == null || !schedule.enabled) continue;
      if (schedule.daysMask & UsageSchedule.allDaysMask == 0) continue;

      final zoneNow = tz.TZDateTime.from(_now(), location);
      final wallNow = DateTime(
        zoneNow.year,
        zoneNow.month,
        zoneNow.day,
        zoneNow.hour,
        zoneNow.minute,
        zoneNow.second,
      );

      if (schedule.isDaily) {
        // Jadwal harian cukup satu pengingat yang berulang setiap hari.
        // Mendaftarkan tujuh pengingat (satu per hari) akan menampilkan
        // notifikasi yang sama berkali-kali dalam sehari.
        final at = nextOccurrence(
          now: wallNow,
          hour: schedule.hour,
          minute: schedule.minute,
          daysMask: UsageSchedule.allDaysMask,
        );

        if (at == null) continue;

        await _register(
          id: reminderIdFor(id, at.weekday),
          schedule: schedule,
          at: at,
          timezoneId: location.name,
          repeatWeekly: false,
        );
        continue;
      }

      for (final weekday in schedule.weekdays) {
        final at = nextOccurrence(
          now: wallNow,
          hour: schedule.hour,
          minute: schedule.minute,
          daysMask: 1 << (weekday - 1),
        );

        if (at == null) continue;

        await _register(
          id: reminderIdFor(id, weekday),
          schedule: schedule,
          at: at,
          timezoneId: location.name,
          repeatWeekly: true,
        );
      }
    }
  }

  Future<void> _register({
    required int id,
    required UsageSchedule schedule,
    required DateTime at,
    required String timezoneId,
    required bool repeatWeekly,
  }) {
    return _notifier.scheduleReminder(
      id: id,
      title: 'Pengingat pemakaian kuota',
      body:
          '${schedule.label}: cek pemakaian kuota DATAWISE sekarang. '
          'Pengingat ini tidak memutus koneksi internet.',
      scheduledAt: at,
      timezoneId: timezoneId,
      repeatWeekly: repeatWeekly,
    );
  }

  Future<void> _cancelSchedule(String? id) async {
    if (id == null || id.isEmpty) return;

    for (var weekday = 1; weekday <= 7; weekday++) {
      await _notifier.cancelReminder(reminderIdFor(id, weekday));
    }
  }

  /// Waktu pengingat berikutnya pada jam dinding [hour]:[minute].
  ///
  /// Mengembalikan `null` bila tidak ada hari yang dipilih. Bila jam hari ini
  /// sudah lewat, jadwal berpindah ke hari berikutnya yang dipilih sehingga
  /// pergantian hari dan pergantian minggu tetap tertangani.
  static DateTime? nextOccurrence({
    required DateTime now,
    required int hour,
    required int minute,
    required int daysMask,
  }) {
    if (daysMask & UsageSchedule.allDaysMask == 0) return null;

    for (var offset = 0; offset <= 7; offset++) {
      final day = DateTime(now.year, now.month, now.day + offset);

      if (daysMask & (1 << (day.weekday - 1)) == 0) continue;

      final candidate = DateTime(day.year, day.month, day.day, hour, minute);

      if (candidate.isAfter(now)) return candidate;
    }

    return null;
  }

  /// Id notifikasi stabil untuk satu jadwal pada satu hari.
  ///
  /// Id tetap untuk (jadwal, hari) sehingga pendaftaran ulang mengganti
  /// pengingat lama, bukan menambah notifikasi ganda.
  static int reminderIdFor(String scheduleId, int weekday) {
    tzdata.initializeTimeZones();

    var hash = 7;
    for (final unit in scheduleId.codeUnits) {
      hash = (hash * 31 + unit) & 0x1FFFFFFF;
    }

    return (hash % 200000) * 10 + weekday;
  }

  String _newId(String userId) {
    final stamp = _now().microsecondsSinceEpoch;
    return 'schedule_${userId.hashCode.abs()}_$stamp';
  }
}
