// PEMILIK: Anggota C (Kiki). Pekan 4 (PRD 12.3, FUT-06) - Usage Schedule.
//
// Jadwal pengingat pemakaian. Model ini hanya menyimpan jam lokal pengguna dan
// hari yang dipilih; tidak ada tindakan pemutusan koneksi (mobile data/Wi-Fi)
// dalam bentuk apa pun.
import 'date_codec.dart';

class UsageSchedule {
  const UsageSchedule({
    this.id,
    required this.userId,
    required this.label,
    required this.hour,
    required this.minute,
    this.daysMask = allDaysMask,
    this.enabled = true,
    required this.createdAt,
    required this.updatedAt,
  });

  /// Semua hari Senin–Minggu aktif.
  static const int allDaysMask = 127;

  final String? id;
  final String userId;
  final String label;

  /// Jam lokal pengguna (0–23).
  final int hour;

  /// Menit lokal pengguna (0–59).
  final int minute;

  /// Bitmask hari: bit 0 = Senin … bit 6 = Minggu.
  final int daysMask;

  final bool enabled;
  final DateTime createdAt;
  final DateTime updatedAt;

  bool get isDaily => daysMask == allDaysMask;

  /// Hari aktif dalam penomoran `DateTime.weekday` (1 = Senin … 7 = Minggu).
  List<int> get weekdays => [
    for (var day = 1; day <= 7; day++)
      if (daysMask & (1 << (day - 1)) != 0) day,
  ];

  /// Teks jam `HH:mm` untuk ditampilkan.
  String get timeLabel =>
      '${hour.toString().padLeft(2, '0')}:${minute.toString().padLeft(2, '0')}';

  UsageSchedule copyWith({
    String? id,
    String? label,
    int? hour,
    int? minute,
    int? daysMask,
    bool? enabled,
    DateTime? updatedAt,
  }) {
    return UsageSchedule(
      id: id ?? this.id,
      userId: userId,
      label: label ?? this.label,
      hour: hour ?? this.hour,
      minute: minute ?? this.minute,
      daysMask: daysMask ?? this.daysMask,
      enabled: enabled ?? this.enabled,
      createdAt: createdAt,
      updatedAt: updatedAt ?? this.updatedAt,
    );
  }

  Map<String, Object?> toMap() => {
    'id': id,
    'user_id': userId,
    'label': label,
    'hour': hour,
    'minute': minute,
    'days_of_week_mask': daysMask,
    'is_enabled': enabled ? 1 : 0,
    'created_at': timeToIso(createdAt),
    'updated_at': timeToIso(updatedAt),
  };

  factory UsageSchedule.fromMap(Map<String, Object?> map) => UsageSchedule(
    id: map['id'] as String?,
    userId: map['user_id'] as String,
    label: map['label'] as String,
    hour: (map['hour'] as num).toInt(),
    minute: (map['minute'] as num).toInt(),
    daysMask: (map['days_of_week_mask'] as num?)?.toInt() ?? allDaysMask,
    enabled: ((map['is_enabled'] as num?)?.toInt() ?? 1) == 1,
    createdAt: timeFromIso(map['created_at'] as String),
    updatedAt: timeFromIso(map['updated_at'] as String),
  );
}
