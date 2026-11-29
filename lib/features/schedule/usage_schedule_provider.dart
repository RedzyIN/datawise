import 'package:flutter/foundation.dart';

import '../../models/models.dart';
import '../../repositories/settings_repository.dart';
import '../../services/usage_schedule_service.dart';

/// State halaman Jadwal Penggunaan.
///
/// UI hanya membaca state ini; penyimpanan dan penjadwalan notifikasi terjadi
/// di UsageScheduleService.
class UsageScheduleProvider extends ChangeNotifier {
  UsageScheduleProvider(this._service, this._settingsRepository);

  final UsageScheduleService _service;
  final SettingsRepository _settingsRepository;

  String? _userId;
  String? _timezoneId;
  List<UsageSchedule> _schedules = const [];
  bool _isLoading = false;
  String? _errorMessage;
  int _requestId = 0;
  bool _disposed = false;

  String? get userId => _userId;
  bool get isSignedIn => _userId != null;
  String? get timezoneId => _timezoneId;
  List<UsageSchedule> get schedules => _schedules;
  bool get isLoading => _isLoading;
  String? get errorMessage => _errorMessage;

  bool get hasSchedules => _schedules.isNotEmpty;

  /// Memuat jadwal milik akun aktif. Pergantian akun mengosongkan daftar lebih
  /// dulu agar jadwal satu akun tidak pernah tampil untuk akun lain.
  Future<void> loadForUser(String? uid) async {
    if (_userId == uid) return;

    _userId = uid;
    final requestId = ++_requestId;

    _schedules = const [];
    _errorMessage = null;

    if (uid == null) {
      _isLoading = false;
      _notify();
      return;
    }

    _isLoading = true;
    _notify();

    _timezoneId = await _readTimezone(uid);

    try {
      final loaded = await _service.load(uid);

      if (_disposed || requestId != _requestId || _userId != uid) return;

      _schedules = loaded;
      _isLoading = false;
      _notify();

      // Jadwal yang tersimpan didaftarkan ulang ke notifikasi lokal. Ini juga
      // menangani perubahan zona waktu dan pergantian hari.
      await _service.applyReminders(uid, timezoneId: _timezoneId);
    } catch (error, stack) {
      debugPrint('[DATAWISE schedule] gagal memuat jadwal: $error');
      debugPrintStack(stackTrace: stack, label: '[DATAWISE schedule]');

      if (_disposed || requestId != _requestId) return;

      _isLoading = false;
      _errorMessage = 'Jadwal pengingat gagal dimuat.';
      _notify();
    }
  }

  /// Membuat jadwal baru atau memperbarui jadwal yang sudah ada.
  Future<bool> save({
    UsageSchedule? existing,
    required String label,
    required int hour,
    required int minute,
    required int daysMask,
    required bool enabled,
  }) async {
    final uid = _userId;
    if (uid == null) return false;

    _errorMessage = null;

    try {
      await _service.save(
        existing: existing,
        userId: uid,
        label: label,
        hour: hour,
        minute: minute,
        daysMask: daysMask,
        enabled: enabled,
        timezoneId: _timezoneId,
      );

      await _reload(uid);
      return true;
    } on AppException catch (error) {
      _errorMessage = error.message;
      _notify();
      return false;
    } catch (error, stack) {
      debugPrint('[DATAWISE schedule] gagal menyimpan jadwal: $error');
      debugPrintStack(stackTrace: stack, label: '[DATAWISE schedule]');

      _errorMessage = 'Jadwal pengingat gagal disimpan.';
      _notify();
      return false;
    }
  }

  Future<void> setEnabled(UsageSchedule schedule, bool enabled) async {
    final uid = _userId;
    if (uid == null || schedule.id == null) return;

    try {
      await _service.save(
        existing: schedule,
        userId: uid,
        label: schedule.label,
        hour: schedule.hour,
        minute: schedule.minute,
        daysMask: schedule.daysMask,
        enabled: enabled,
        timezoneId: _timezoneId,
      );

      await _reload(uid);
    } catch (error, stack) {
      debugPrint('[DATAWISE schedule] gagal mengubah status jadwal: $error');
      debugPrintStack(stackTrace: stack, label: '[DATAWISE schedule]');

      _errorMessage = 'Status jadwal gagal diubah.';
      _notify();
    }
  }

  Future<bool> remove(UsageSchedule schedule) async {
    final uid = _userId;
    final id = schedule.id;

    if (uid == null || id == null) return false;

    _errorMessage = null;

    try {
      await _service.delete(id, uid, timezoneId: _timezoneId);
      await _reload(uid);
      return true;
    } catch (error, stack) {
      debugPrint('[DATAWISE schedule] gagal menghapus jadwal: $error');
      debugPrintStack(stackTrace: stack, label: '[DATAWISE schedule]');

      _errorMessage = 'Jadwal pengingat gagal dihapus.';
      _notify();
      return false;
    }
  }

  Future<void> _reload(String uid) async {
    final loaded = await _service.load(uid);

    if (_disposed || _userId != uid) return;

    _schedules = loaded;
    _notify();
  }

  Future<String?> _readTimezone(String uid) async {
    try {
      final setting = await _settingsRepository.getByUserId(uid);
      return setting?.timezoneId;
    } catch (error, stack) {
      debugPrint('[DATAWISE schedule] gagal membaca zona waktu: $error');
      debugPrintStack(stackTrace: stack, label: '[DATAWISE schedule]');
      return null;
    }
  }

  void _notify() {
    if (!_disposed) notifyListeners();
  }

  @override
  void dispose() {
    _disposed = true;
    super.dispose();
  }
}
