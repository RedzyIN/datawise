// PEMILIK: Anggota D (Nero). Pekan 4 (PRD 12.4) - Usage Prediction (FUT-01).
//
// Perhitungan MURNI: hanya membaca peta pemakaian harian yang sudah tersimpan
// dan sisa kuota. Tidak menulis database, tidak memakai jam sistem, dan tidak
// membuat target/rumus kuota baru. Prediksi baru layak ditampilkan bila
// historinya cukup, sesuai ketentuan FUT-01.
import '../../models/models.dart';

enum PredictionStatus {
  /// Histori cukup; perkiraan tanggal kuota habis tersedia.
  active,

  /// Catatan tersimpan belum mencapai batas minimal.
  insufficientHistory,

  /// Sisa kuota sudah nol.
  quotaEmpty,

  /// Masa aktif paket sudah berakhir.
  packageExpired,
}

/// Perkiraan kapan kuota paket habis dari pola pemakaian sebelumnya.
class UsagePrediction {
  const UsagePrediction({
    required this.status,
    required this.windowDays,
    required this.minRecordedDays,
    required this.recordedDays,
    required this.averageDailyBytes,
    required this.remainingBytes,
    required this.daysLeftInPackage,
    required this.daysUntilEmpty,
    required this.emptyDate,
    required this.packageEndDate,
  });

  static const int defaultWindowDays = 7;
  static const int defaultMinRecordedDays = 3;

  final PredictionStatus status;

  /// Jumlah hari terakhir yang diperiksa sebagai dasar prediksi.
  final int windowDays;

  /// Jumlah hari catatan minimal agar prediksi dianggap layak.
  final int minRecordedDays;

  /// Hari yang benar-benar memiliki catatan di dalam [windowDays].
  final int recordedDays;

  final int averageDailyBytes;
  final int remainingBytes;
  final int daysLeftInPackage;

  /// null bila prediksi belum layak dihitung.
  final int? daysUntilEmpty;
  final DateTime? emptyDate;

  final DateTime packageEndDate;

  bool get isActive => status == PredictionStatus.active;

  /// Perkiraan habis sebelum masa aktif paket berakhir.
  bool get isTight =>
      daysUntilEmpty != null && daysUntilEmpty! < daysLeftInPackage;

  /// Rata-rata pemakaian tersedia sebagai dasar prediksi.
  bool get hasUsagePattern => averageDailyBytes > 0;

  /// Menghitung prediksi dari catatan pemakaian tersimpan.
  ///
  /// [storedDailyUsage] hanya berisi pemakaian yang sudah tercatat di
  /// repository (tanpa statistik sesi hari ini). [remainingBytes] berasal dari
  /// Planner bila tersedia, atau dari kuota paket dikurangi pemakaian efektif.
  factory UsagePrediction.compute({
    required Map<DateTime, int> storedDailyUsage,
    required int remainingBytes,
    required DateTime today,
    required DateTime packageEndDate,
    int windowDays = defaultWindowDays,
    int minRecordedDays = defaultMinRecordedDays,
  }) {
    final todayOnly = dateOnly(today);
    final endOnly = dateOnly(packageEndDate);
    final rawDaysLeft = endOnly.difference(todayOnly).inDays;
    final daysLeft = rawDaysLeft < 0 ? 0 : rawDaysLeft;

    var totalBytes = 0;
    var recordedDays = 0;

    for (var i = 0; i < windowDays; i++) {
      final day = todayOnly.subtract(Duration(days: i));
      final bytes = storedDailyUsage[day];

      if (bytes != null) {
        recordedDays++;
        totalBytes += bytes;
      }
    }

    final average = recordedDays == 0 ? 0 : totalBytes ~/ recordedDays;

    UsagePrediction result({
      required PredictionStatus status,
      int? daysUntilEmpty,
      DateTime? emptyDate,
    }) => UsagePrediction(
      status: status,
      windowDays: windowDays,
      minRecordedDays: minRecordedDays,
      recordedDays: recordedDays,
      averageDailyBytes: average,
      remainingBytes: remainingBytes,
      daysLeftInPackage: daysLeft,
      daysUntilEmpty: daysUntilEmpty,
      emptyDate: emptyDate,
      packageEndDate: endOnly,
    );

    if (daysLeft <= 0) {
      return result(status: PredictionStatus.packageExpired);
    }

    if (recordedDays < minRecordedDays || average <= 0) {
      return result(status: PredictionStatus.insufficientHistory);
    }

    if (remainingBytes <= 0) {
      return result(status: PredictionStatus.quotaEmpty);
    }

    final daysUntil = (remainingBytes / average).ceil();
    final safeDaysUntil = daysUntil < 1 ? 1 : daysUntil;

    return result(
      status: PredictionStatus.active,
      daysUntilEmpty: safeDaysUntil,
      emptyDate: todayOnly.add(Duration(days: safeDaysUntil)),
    );
  }
}
