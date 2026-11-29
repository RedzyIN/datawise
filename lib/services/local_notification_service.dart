// Satu-satunya infrastruktur notifikasi lokal DATAWISE
// (flutter_local_notifications).
//
// Dipakai bersama oleh Data Limit Warning (`showWarning`) dan Smart Alerts
// (`showAlert`). Keduanya berbagi satu instance plugin, satu inisialisasi, dan
// satu alur izin POST_NOTIFICATIONS, tetapi tetap memakai channel Android yang
// berbeda agar pengguna dapat mengatur keduanya secara terpisah.
//
// Setiap metode pengiriman mengembalikan `true` bila notifikasi berada di
// notification shade (baru dikirim, atau sudah dikirim pada proses ini).
// Pemanggil sengaja TIDAK mengulang pengiriman ketika hasilnya `false`:
// AlertLog yang sudah tercatat adalah penanda "sudah diberitahukan hari ini",
// sehingga kegagalan sesaat tidak boleh memunculkan notifikasi berulang.
import 'package:flutter/foundation.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:timezone/data/latest.dart' as tzdata;
import 'package:timezone/timezone.dart' as tz;

import 'schedule_timezone.dart';

abstract class LocalNotificationService {
  Future<bool> init();

  Future<bool> requestPermission();

  /// Status izin POST_NOTIFICATIONS Android (Android 13+) tanpa memunculkan
  /// dialog. `true` juga berarti notifikasi aplikasi tidak dimatikan pengguna
  /// di pengaturan sistem.
  Future<bool> notificationsAllowed();

  Future<bool> showWarning({
    required int id,
    required String title,
    required String body,
    String? payload,
  });

  Future<bool> showAlert({
    required int id,
    required String title,
    required String body,
    String? payload,
  });

  /// Mendaftarkan pengingat berulang pada jam dinding [timezoneId].
  ///
  /// [repeatWeekly] `true` mengulang setiap minggu pada hari yang sama;
  /// `false` mengulang setiap hari. Mengembalikan `true` bila jadwal diterima
  /// plugin notifikasi.
  Future<bool> scheduleReminder({
    required int id,
    required String title,
    required String body,
    required DateTime scheduledAt,
    required String timezoneId,
    required bool repeatWeekly,
  });

  /// Mendaftarkan satu pengingat yang hanya muncul sekali pada [scheduledAt]
  /// (jam dinding [timezoneId]). Dipakai pengingat masa aktif paket.
  Future<bool> scheduleOnce({
    required int id,
    required String title,
    required String body,
    required DateTime scheduledAt,
    required String timezoneId,
    String? payload,
  });

  /// Membatalkan pengingat dengan [id].
  Future<void> cancelReminder(int id);
}

class FlutterLocalNotificationService implements LocalNotificationService {
  FlutterLocalNotificationService({FlutterLocalNotificationsPlugin? plugin})
    : _plugin = plugin ?? FlutterLocalNotificationsPlugin();

  static const String warningChannelId = 'data_limit_warning';
  static const String warningChannelName = 'Peringatan Batas Data';
  static const String warningChannelDescription =
      'Peringatan pemakaian data harian DATAWISE.';

  static const String alertChannelId = 'datawise_alerts';
  static const String alertChannelName = 'Peringatan kuota';
  static const String alertChannelDescription =
      'Peringatan target, sisa kuota, dan masa aktif paket.';

  static const String reminderChannelId = 'usage_schedule';
  static const String reminderChannelName = 'Jadwal Penggunaan';
  static const String reminderChannelDescription =
      'Pengingat memeriksa pemakaian kuota sesuai jadwal pengguna.';

  final FlutterLocalNotificationsPlugin _plugin;
  Future<bool>? _initialization;

  /// Id notifikasi yang sudah dikirim pada proses aplikasi ini.
  ///
  /// Deduplikasi AlertLog saja tidak cukup: bila baris riwayat terhapus atau
  /// beberapa jalur evaluasi berjalan hampir bersamaan, notifikasi dengan
  /// id yang sama tidak boleh ditampilkan dua kali. Id berasal dari kunci
  /// deduplikasi (paket + jenis + tanggal lokal), jadi kejadian baru tetap
  /// mendapat id baru dan tetap tampil.
  final Set<int> _delivered = <int>{};

  @override
  Future<bool> init() => _initialization ??= _init();

  Future<bool> _init() async {
    // Plugin tidak tersedia di web/desktop; alert tetap disimpan sebagai
    // riwayat tanpa menghentikan alur aplikasi.
    if (kIsWeb) return false;

    try {
      tzdata.initializeTimeZones();

      await _plugin.initialize(
        settings: const InitializationSettings(
          android: AndroidInitializationSettings('@mipmap/ic_launcher'),
        ),
      );

      final android = _plugin
          .resolvePlatformSpecificImplementation<
            AndroidFlutterLocalNotificationsPlugin
          >();

      await android?.createNotificationChannel(
        const AndroidNotificationChannel(
          warningChannelId,
          warningChannelName,
          description: warningChannelDescription,
          importance: Importance.high,
        ),
      );

      await android?.createNotificationChannel(
        const AndroidNotificationChannel(
          alertChannelId,
          alertChannelName,
          description: alertChannelDescription,
          importance: Importance.high,
        ),
      );

      await android?.createNotificationChannel(
        const AndroidNotificationChannel(
          reminderChannelId,
          reminderChannelName,
          description: reminderChannelDescription,
          importance: Importance.high,
        ),
      );

      // Android 13+ meminta izin POST_NOTIFICATIONS saat runtime. Penolakan
      // tidak boleh menghentikan aplikasi.
      try {
        await android?.requestNotificationsPermission();
      } catch (_) {
        // Izin ditolak atau tidak tersedia; aplikasi tetap berjalan.
      }

      return true;
    } catch (_) {
      return false;
    }
  }

  @override
  Future<bool> requestPermission() async {
    await init();

    final android = _plugin
        .resolvePlatformSpecificImplementation<
          AndroidFlutterLocalNotificationsPlugin
        >();

    if (android == null) return false;

    try {
      return await android.requestNotificationsPermission() ?? false;
    } catch (_) {
      return false;
    }
  }

  @override
  Future<bool> notificationsAllowed() async {
    if (kIsWeb) return false;

    final android = _plugin
        .resolvePlatformSpecificImplementation<
          AndroidFlutterLocalNotificationsPlugin
        >();

    if (android == null) return false;

    try {
      return await android.areNotificationsEnabled() ?? false;
    } catch (_) {
      return false;
    }
  }

  @override
  Future<bool> showWarning({
    required int id,
    required String title,
    required String body,
    String? payload,
  }) {
    return _show(
      channelId: warningChannelId,
      channelName: warningChannelName,
      channelDescription: warningChannelDescription,
      id: id,
      title: title,
      body: body,
      payload: payload,
    );
  }

  @override
  Future<bool> showAlert({
    required int id,
    required String title,
    required String body,
    String? payload,
  }) {
    return _show(
      channelId: alertChannelId,
      channelName: alertChannelName,
      channelDescription: alertChannelDescription,
      id: id,
      title: title,
      body: body,
      payload: payload,
    );
  }

  @override
  Future<bool> scheduleReminder({
    required int id,
    required String title,
    required String body,
    required DateTime scheduledAt,
    required String timezoneId,
    required bool repeatWeekly,
  }) async {
    if (kIsWeb) return false;

    if (!await init()) return false;

    try {
      final location = resolveScheduleLocation(timezoneId);

      // Komponen tanggal/jam diperlakukan sebagai jam dinding pada zona
      // pengguna, bukan sebagai instant pada zona perangkat.
      final when = tz.TZDateTime(
        location,
        scheduledAt.year,
        scheduledAt.month,
        scheduledAt.day,
        scheduledAt.hour,
        scheduledAt.minute,
      );

      await _plugin.zonedSchedule(
        id: id,
        title: title,
        body: body,
        scheduledDate: when,
        notificationDetails: const NotificationDetails(
          android: AndroidNotificationDetails(
            reminderChannelId,
            reminderChannelName,
            channelDescription: reminderChannelDescription,
            importance: Importance.high,
            priority: Priority.high,
          ),
        ),
        // Inexact dipakai agar tidak memerlukan izin SCHEDULE_EXACT_ALARM.
        androidScheduleMode: AndroidScheduleMode.inexactAllowWhileIdle,
        matchDateTimeComponents: repeatWeekly
            ? DateTimeComponents.dayOfWeekAndTime
            : DateTimeComponents.time,
      );

      return true;
    } catch (error) {
      debugPrint('Pengingat jadwal gagal didaftarkan: $error');
      return false;
    }
  }

  @override
  Future<bool> scheduleOnce({
    required int id,
    required String title,
    required String body,
    required DateTime scheduledAt,
    required String timezoneId,
    String? payload,
  }) async {
    if (kIsWeb) return false;

    if (!await init()) return false;

    try {
      final location = resolveScheduleLocation(timezoneId);

      final when = tz.TZDateTime(
        location,
        scheduledAt.year,
        scheduledAt.month,
        scheduledAt.day,
        scheduledAt.hour,
        scheduledAt.minute,
      );

      await _plugin.zonedSchedule(
        id: id,
        title: title,
        body: body,
        payload: payload,
        scheduledDate: when,
        notificationDetails: const NotificationDetails(
          android: AndroidNotificationDetails(
            reminderChannelId,
            reminderChannelName,
            channelDescription: reminderChannelDescription,
            importance: Importance.high,
            priority: Priority.high,
          ),
        ),
        androidScheduleMode: AndroidScheduleMode.inexactAllowWhileIdle,
      );

      return true;
    } catch (error) {
      debugPrint('Pengingat sekali jalan gagal didaftarkan: $error');
      return false;
    }
  }

  @override
  Future<void> cancelReminder(int id) async {
    try {
      await _plugin.cancel(id: id);
    } catch (error) {
      debugPrint('Pengingat jadwal gagal dibatalkan: $error');
    }
  }

  Future<bool> _show({
    required String channelId,
    required String channelName,
    required String channelDescription,
    required int id,
    required String title,
    required String body,
    String? payload,
  }) async {
    if (!await init()) return false;

    // Sudah dikirim pada proses ini: jangan tampilkan ulang, termasuk setelah
    // pengguna menggeser notifikasi tersebut dari notification shade.
    if (_delivered.contains(id)) return true;

    try {
      await _plugin.show(
        id: id,
        title: title,
        body: body,
        payload: payload,
        notificationDetails: NotificationDetails(
          android: AndroidNotificationDetails(
            channelId,
            channelName,
            channelDescription: channelDescription,
            importance: Importance.high,
            priority: Priority.high,
          ),
        ),
      );

      _delivered.add(id);
      return true;
    } catch (error) {
      // Kegagalan tidak diulang oleh pemanggil, jadi catat agar tetap dapat
      // didiagnosis saat pengujian perangkat.
      debugPrint('Notifikasi lokal gagal ditampilkan: $error');
      return false;
    }
  }
}
