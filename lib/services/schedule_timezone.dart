// Resolusi zona waktu untuk Usage Schedule.
//
// Zona pengguna dibaca dari `user_settings.timezone_id`. Bila nilainya belum
// diisi, tidak dikenal, atau masih bawaan 'UTC' (aplikasi belum punya layar
// pemilih zona waktu), zona perangkat dipakai agar jam pengingat tetap sesuai
// waktu lokal pengguna.
import 'package:timezone/data/latest.dart' as tzdata;
import 'package:timezone/timezone.dart' as tz;

/// Apakah [timezoneId] merupakan nama zona IANA yang dikenal database tz?
bool isKnownTimezone(String? timezoneId) {
  final name = timezoneId?.trim();
  if (name == null || name.isEmpty) return false;

  tzdata.initializeTimeZones();

  try {
    tz.getLocation(name);
    return true;
  } catch (_) {
    return false;
  }
}

/// Zona perangkat saat ini sebagai lokasi tz.
///
/// Database tz tidak menyediakan nama IANA dari sistem, jadi offset UTC dipakai
/// lewat zona `Etc/GMT` (tandanya terbalik: UTC+7 = `Etc/GMT-7`). Offset yang
/// bukan kelipatan jam penuh tidak dapat dipetakan dan jatuh ke UTC.
tz.Location deviceScheduleLocation([Duration? offset]) {
  tzdata.initializeTimeZones();

  final value = offset ?? DateTime.now().timeZoneOffset;
  final hours = value.inMinutes / 60;

  if (hours == 0) return tz.UTC;

  if (hours == hours.roundToDouble() && hours.abs() <= 12) {
    final sign = hours > 0 ? '-' : '+';
    final name = 'Etc/GMT$sign${hours.abs().toInt()}';

    try {
      return tz.getLocation(name);
    } catch (_) {
      return tz.UTC;
    }
  }

  return tz.UTC;
}

/// Zona yang dipakai untuk menghitung dan menjadwalkan pengingat.
tz.Location resolveScheduleLocation(
  String? timezoneId, {
  Duration? deviceOffset,
}) {
  final name = timezoneId?.trim();

  // 'UTC' adalah nilai bawaan tanpa pilihan pengguna, bukan pilihan sadar.
  if (name != null && name.isNotEmpty && name.toUpperCase() != 'UTC') {
    if (isKnownTimezone(name)) {
      return tz.getLocation(name);
    }
  }

  return deviceScheduleLocation(deviceOffset);
}
