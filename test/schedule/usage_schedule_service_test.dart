// Pengujian Usage Schedule (Kiki, pekan 4 / FUT-06).
//
// Zona waktu tetap dipakai agar hasil tidak bergantung pada zona mesin uji.
import 'dart:io';

import 'package:datawise/core/db_helper.dart';
import 'package:datawise/models/models.dart';
import 'package:datawise/repositories/in_memory/in_memory_repositories.dart';
import 'package:datawise/repositories/sqlite/sqlite_repositories.dart';
import 'package:datawise/services/local_notification_service.dart';
import 'package:datawise/services/schedule_timezone.dart';
import 'package:datawise/services/usage_schedule_service.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'package:timezone/timezone.dart' as tz;

class _Scheduled {
  const _Scheduled({
    required this.id,
    required this.title,
    required this.body,
    required this.at,
    required this.timezoneId,
    required this.repeatWeekly,
  });

  final int id;
  final String title;
  final String body;
  final DateTime at;
  final String timezoneId;
  final bool repeatWeekly;
}

class _FakeNotifier implements LocalNotificationService {
  final List<_Scheduled> scheduled = [];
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
  }) async => true;

  @override
  Future<bool> showWarning({
    required int id,
    required String title,
    required String body,
    String? payload,
  }) async => true;

  @override
  Future<bool> showAlert({
    required int id,
    required String title,
    required String body,
    String? payload,
  }) async => true;

  @override
  Future<bool> scheduleReminder({
    required int id,
    required String title,
    required String body,
    required DateTime scheduledAt,
    required String timezoneId,
    required bool repeatWeekly,
  }) async {
    scheduled.add(
      _Scheduled(
        id: id,
        title: title,
        body: body,
        at: scheduledAt,
        timezoneId: timezoneId,
        repeatWeekly: repeatWeekly,
      ),
    );

    return true;
  }

  @override
  Future<void> cancelReminder(int id) async {
    cancelled.add(id);
  }
}

void main() {
  // 29 Nov 2026 01:00 UTC = 08:00 WIB (hari Minggu).
  final now = DateTime.utc(2026, 11, 29, 1);
  const timezone = 'Asia/Jakarta';

  late InMemoryUsageScheduleRepository repository;
  late _FakeNotifier notifier;
  late UsageScheduleService service;

  setUp(() {
    repository = InMemoryUsageScheduleRepository();
    notifier = _FakeNotifier();
    service = UsageScheduleService(repository, notifier, now: () => now);
  });

  Future<UsageSchedule> create({
    String label = 'Cek pagi',
    int hour = 9,
    int minute = 0,
    int mask = UsageSchedule.allDaysMask,
    bool enabled = true,
  }) {
    return service.save(
      userId: 'u1',
      label: label,
      hour: hour,
      minute: minute,
      daysMask: mask,
      enabled: enabled,
      timezoneId: timezone,
    );
  }

  test('membuat jadwal menyimpan data dan mendaftarkan pengingat', () async {
    final schedule = await create();

    expect(schedule.id, isNotNull);

    final stored = await repository.getByUser('u1');

    expect(stored, hasLength(1));
    expect(stored.single.label, 'Cek pagi');
    expect(stored.single.hour, 9);
    expect(stored.single.minute, 0);
    expect(stored.single.enabled, isTrue);
    expect(stored.single.isDaily, isTrue);
    expect(notifier.scheduled, isNotEmpty);
  });

  test('jadwal harian hanya mendaftarkan satu pengingat berulang', () async {
    await create();

    expect(notifier.scheduled, hasLength(1));
    expect(notifier.scheduled.single.repeatWeekly, isFalse);

    final at = notifier.scheduled.single.at;

    // 08:00 WIB sekarang, jadwal 09:00 WIB masih hari ini.
    expect(at.year, 2026);
    expect(at.month, 11);
    expect(at.day, 29);
    expect(at.hour, 9);
    expect(at.minute, 0);
  });

  test(
    'jadwal hari tertentu dihitung per hari dan berulang mingguan',
    () async {
      // Senin (1) dan Rabu (3).
      await create(mask: 1 | 4);

      expect(notifier.scheduled, hasLength(2));

      final days = notifier.scheduled.map((item) => item.at.weekday).toSet();

      expect(days, {DateTime.monday, DateTime.wednesday});
      expect(notifier.scheduled.every((item) => item.repeatWeekly), isTrue);

      // 29 Nov 2026 adalah hari Minggu, sehingga Senin berikutnya 30 Nov.
      final monday = notifier.scheduled.firstWhere(
        (item) => item.at.weekday == DateTime.monday,
      );

      expect(monday.at.day, 30);
      expect(monday.at.hour, 9);
    },
  );

  test('jadwal melewati pergantian hari memakai hari berikutnya', () async {
    await create(hour: 7, minute: 0);

    final at = notifier.scheduled.single.at;

    // 07:00 WIB sudah lewat saat 08:00 WIB.
    expect(at.day, 30);
    expect(at.hour, 7);
  });

  test('zona waktu pengguna dipakai untuk jam dinding', () async {
    await create(hour: 9);

    expect(notifier.scheduled.single.timezoneId, timezone);
    expect(notifier.scheduled.single.at.hour, 9);

    final location = tz.getLocation(timezone);
    // Instant UTC 01:00 = 08:00 di Asia/Jakarta.
    final zoneNow = tz.TZDateTime.from(now, location);

    expect(zoneNow.hour, 8);
  });

  test(
    'mengubah jadwal memperbarui data tanpa menggandakan pengingat',
    () async {
      final schedule = await create();

      final firstId = notifier.scheduled.single.id;

      notifier.scheduled.clear();

      final updated = await service.save(
        existing: schedule,
        userId: 'u1',
        label: 'Cek siang',
        hour: 13,
        minute: 30,
        daysMask: 2, // Selasa
        enabled: true,
        timezoneId: timezone,
      );

      final stored = await repository.getByUser('u1');

      expect(stored, hasLength(1));
      expect(stored.single.id, schedule.id);
      expect(stored.single.label, 'Cek siang');
      expect(stored.single.hour, 13);
      expect(stored.single.minute, 30);
      expect(stored.single.daysMask, 2);
      expect(updated.id, schedule.id);

      expect(notifier.scheduled, hasLength(1));
      expect(notifier.scheduled.single.at.hour, 13);
      expect(notifier.scheduled.single.repeatWeekly, isTrue);
      expect(notifier.scheduled.single.id, isNot(firstId));
    },
  );

  test('menghapus jadwal menghapus data dan membatalkan pengingat', () async {
    final schedule = await create();

    await service.delete(schedule.id!, 'u1', timezoneId: timezone);

    expect(await repository.getByUser('u1'), isEmpty);

    final cancelledIds = notifier.cancelled.toSet();

    for (var weekday = 1; weekday <= 7; weekday++) {
      expect(
        cancelledIds.contains(
          UsageScheduleService.reminderIdFor(schedule.id!, weekday),
        ),
        isTrue,
      );
    }
  });

  test('kegagalan validasi tidak menyimpan jadwal', () async {
    await expectLater(
      service.save(
        userId: 'u1',
        label: '   ',
        hour: 9,
        minute: 0,
        daysMask: 127,
        enabled: true,
      ),
      throwsA(isA<AppException>()),
    );

    await expectLater(
      service.save(
        userId: 'u1',
        label: 'Salah jam',
        hour: 24,
        minute: 0,
        daysMask: 127,
        enabled: true,
      ),
      throwsA(isA<AppException>()),
    );

    await expectLater(
      service.save(
        userId: 'u1',
        label: 'Tanpa hari',
        hour: 9,
        minute: 0,
        daysMask: 0,
        enabled: true,
      ),
      throwsA(isA<AppException>()),
    );

    expect(await repository.getByUser('u1'), isEmpty);
  });

  test('jadwal nonaktif tidak mendaftarkan pengingat', () async {
    await create(enabled: false);

    expect(notifier.scheduled, isEmpty);
    expect(await repository.getByUser('u1'), hasLength(1));
  });

  test('pendaftaran ulang tidak membuat notifikasi ganda', () async {
    await create(mask: 1 | 4);

    final firstIds = notifier.scheduled.map((item) => item.id).toList();
    notifier.scheduled.clear();

    await service.applyReminders('u1', timezoneId: timezone);

    final secondIds = notifier.scheduled.map((item) => item.id).toList();

    expect(secondIds.toSet(), firstIds.toSet());
    expect(secondIds, hasLength(2));
    // Seluruh id lama dibatalkan sebelum didaftarkan kembali.
    expect(notifier.cancelled.toSet(), containsAll(firstIds));
  });

  test('nextOccurrence menangani hari ini, besok, dan tanpa hari', () {
    final base = DateTime(2026, 11, 29, 8);

    expect(
      UsageScheduleService.nextOccurrence(
        now: base,
        hour: 8,
        minute: 30,
        daysMask: UsageSchedule.allDaysMask,
      ),
      DateTime(2026, 11, 29, 8, 30),
    );

    expect(
      UsageScheduleService.nextOccurrence(
        now: base,
        hour: 7,
        minute: 0,
        daysMask: UsageSchedule.allDaysMask,
      ),
      DateTime(2026, 11, 30, 7),
    );

    expect(
      UsageScheduleService.nextOccurrence(
        now: base,
        hour: 7,
        minute: 0,
        daysMask: 0,
      ),
      isNull,
    );
  });

  test('pergantian bulan dan tahun tetap dihitung', () {
    expect(
      UsageScheduleService.nextOccurrence(
        now: DateTime(2026, 12, 31, 23, 30),
        hour: 23,
        minute: 45,
        daysMask: UsageSchedule.allDaysMask,
      ),
      DateTime(2026, 12, 31, 23, 45),
    );

    expect(
      UsageScheduleService.nextOccurrence(
        now: DateTime(2026, 12, 31, 23, 50),
        hour: 23,
        minute: 45,
        daysMask: UsageSchedule.allDaysMask,
      ),
      DateTime(2027, 1, 1, 23, 45),
    );
  });

  test('zona waktu tidak dikenal jatuh ke zona perangkat', () {
    final resolved = resolveScheduleLocation(
      'Bukan/Zona',
      deviceOffset: const Duration(hours: 7),
    );

    expect(resolved.name, 'Etc/GMT-7');
    expect(
      resolveScheduleLocation(
        'UTC',
        deviceOffset: const Duration(hours: 7),
      ).name,
      'Etc/GMT-7',
    );
    expect(resolveScheduleLocation('Asia/Jakarta').name, 'Asia/Jakarta');
  });

  test('service jadwal tidak memutus koneksi internet', () async {
    final source = await File('lib/services/usage_schedule_service.dart')
        .readAsString();

    for (final forbidden in [
      'openInternetSettings',
      'setMobileDataEnabled',
      'setWifiEnabled',
      'WifiManager',
      'ConnectivityManager',
    ]) {
      expect(
        source.contains(forbidden),
        isFalse,
        reason: 'Jadwal tidak boleh memakai $forbidden',
      );
    }

    // Alur jadwal hanya memakai repository dan notifikasi.
    final page = await File('lib/features/schedule/usage_schedule_page.dart')
        .readAsString();

    expect(page.contains('openInternetSettings'), isFalse);
    expect(page.contains('UsageService'), isFalse);
  });

  group('persistensi SQLite', () {
    const dbPath = 'datawise_usage_schedule_test.db';

    late DbHelper helper;
    late SqliteUsageScheduleRepository sqlite;

    setUpAll(() {
      sqfliteFfiInit();
      databaseFactory = databaseFactoryFfi;
    });

    setUp(() async {
      await databaseFactory.deleteDatabase(dbPath);

      helper = DbHelper.forTesting(dbPath);
      sqlite = SqliteUsageScheduleRepository(helper);

      final db = await helper.database;
      final stamp = DateTime.now().toIso8601String();

      await db.insert('users', {
        'id': 'u1',
        'display_name': 'Pengguna',
        'email': 'u1@example.com',
        'created_at': stamp,
        'updated_at': stamp,
      });
    });

    tearDown(() => helper.close());

    test('tabel usage_schedules tersedia pada skema v4', () async {
      final db = await helper.database;
      final tables = await db.rawQuery(
        "SELECT name FROM sqlite_master WHERE type = 'table' AND name = ?",
        ['usage_schedules'],
      );

      expect(tables, hasLength(1));
      expect(await db.getVersion(), 4);
    });

    test(
      'jadwal tersimpan dan terbaca kembali setelah service dibuat ulang',
      () async {
        final firstNotifier = _FakeNotifier();
        final first = UsageScheduleService(
          sqlite,
          firstNotifier,
          now: () => now,
        );

        await first.save(
          userId: 'u1',
          label: 'Cek malam',
          hour: 21,
          minute: 15,
          daysMask: 62, // Selasa–Sabtu
          enabled: true,
          timezoneId: timezone,
        );

        final secondNotifier = _FakeNotifier();
        final second = UsageScheduleService(
          SqliteUsageScheduleRepository(helper),
          secondNotifier,
          now: () => now,
        );

        final loaded = await second.load('u1');

        expect(loaded, hasLength(1));
        expect(loaded.single.label, 'Cek malam');
        expect(loaded.single.hour, 21);
        expect(loaded.single.minute, 15);
        expect(loaded.single.daysMask, 62);
        expect(loaded.single.weekdays, [2, 3, 4, 5, 6]);

        await second.applyReminders('u1', timezoneId: timezone);

        expect(secondNotifier.scheduled, hasLength(5));
      },
    );

    test('jadwal satu akun tidak terbaca oleh akun lain', () async {
      final db = await helper.database;
      final stamp = DateTime.now().toIso8601String();

      await db.insert('users', {
        'id': 'u2',
        'display_name': 'Pengguna 2',
        'email': 'u2@example.com',
        'created_at': stamp,
        'updated_at': stamp,
      });

      await sqlite.upsert(
        UsageSchedule(
          id: 's1',
          userId: 'u1',
          label: 'Milik u1',
          hour: 8,
          minute: 0,
          createdAt: now,
          updatedAt: now,
        ),
      );

      expect(await sqlite.getByUser('u2'), isEmpty);
      expect(await sqlite.getByUser('u1'), hasLength(1));
    });

    test(
      'menghapus pengguna menghapus jadwalnya (foreign key cascade)',
      () async {
        await sqlite.upsert(
          UsageSchedule(
            id: 's1',
            userId: 'u1',
            label: 'Milik u1',
            hour: 8,
            minute: 0,
            createdAt: now,
            updatedAt: now,
          ),
        );

        await (await helper.database).delete(
          'users',
          where: 'id = ?',
          whereArgs: ['u1'],
        );

        expect(await sqlite.getByUser('u1'), isEmpty);
      },
    );
  });
}
