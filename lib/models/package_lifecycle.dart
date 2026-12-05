// Status siklus hidup paket DATAWISE.
//
// Satu sumber logika agar badge paket, daftar paket, riwayat, dan detail paket
// menampilkan status yang sama. Status diturunkan dari status database,
// tanggal paket, DAN pemakaian kuota, sehingga status "Kuota Habis" tidak
// bergantung pada tanggal berakhirnya paket.
import 'data_package.dart';
import 'enums.dart';

/// Urutan prioritas pemakaian: arsip → kedaluwarsa → belum mulai → kuota habis
/// → aktif → tidak aktif.
enum PackageLifecycle {
  archived,
  expired,
  notStarted,
  quotaExhausted,
  active,
  inactive,
}

extension PackageLifecycleLabel on PackageLifecycle {
  /// Label yang ditampilkan ke pengguna.
  String get label => switch (this) {
    PackageLifecycle.archived => 'Diarsipkan',
    PackageLifecycle.expired => 'Kedaluwarsa',
    PackageLifecycle.notStarted => 'Belum Aktif',
    PackageLifecycle.quotaExhausted => 'Kuota Habis',
    PackageLifecycle.active => 'Aktif',
    PackageLifecycle.inactive => 'Belum Aktif',
  };
}

DateTime _dateOnly(DateTime value) =>
    DateTime(value.year, value.month, value.day);

/// Menentukan status paket dari data yang tersimpan dan pemakaian kuota.
///
/// [usedBytes] adalah pemakaian efektif paket (termasuk baseline pemakaian
/// awal) yang dipakai juga oleh Dashboard, sehingga sisa kuota di badge dan
/// di kartu paket selalu sama.
PackageLifecycle resolvePackageLifecycle(
  DataPackage package, {
  required int usedBytes,
  DateTime? now,
}) {
  // Arsip manual pengguna selalu menang atas status lain.
  if (package.status == PackageStatus.archived) {
    return PackageLifecycle.archived;
  }

  // Kedaluwarsa menang atas "Kuota Habis" dan "Belum Aktif".
  if (package.isExpiredAt(now)) return PackageLifecycle.expired;

  final today = _dateOnly(now ?? DateTime.now());
  if (_dateOnly(package.startDate).isAfter(today)) {
    return PackageLifecycle.notStarted;
  }

  final totalBytes = package.advertisedTotalQuotaBytes;
  if (totalBytes > 0 && usedBytes >= totalBytes) {
    return PackageLifecycle.quotaExhausted;
  }

  return package.status == PackageStatus.active
      ? PackageLifecycle.active
      : PackageLifecycle.inactive;
}
