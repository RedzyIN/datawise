import '../models/models.dart';

abstract class UsageScheduleRepository {
  /// Seluruh jadwal milik satu akun, terurut berdasarkan jam lalu menit.
  Future<List<UsageSchedule>> getByUser(String userId);

  /// Menyimpan jadwal baru atau memperbarui jadwal yang sudah ada.
  Future<void> upsert(UsageSchedule schedule);

  /// Menghapus satu jadwal milik [userId] saja.
  Future<void> delete(String id, String userId);
}
