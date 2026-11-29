// State halaman Detail Riwayat.
//
// Halaman tidak lagi membaca UsageRepository/QuotaCategoryRepository langsung;
// seluruh pembacaan data terjadi di provider ini (UI -> Provider -> Repository).
import 'package:flutter/foundation.dart';

import '../../models/models.dart';
import '../../repositories/quota_category_repository.dart';
import '../../repositories/usage_repository.dart';

/// Ringkasan pemakaian satu paket untuk halaman Detail Riwayat.
class HistoryDetailData {
  const HistoryDetailData({
    required this.categoryNames,
    required this.categoryTotals,
    required this.recordTotals,
    required this.usageDetails,
    required this.totalUsedBytes,
    required this.unclassifiedBytes,
  });

  final Map<String, String> categoryNames;
  final Map<String, int> categoryTotals;
  final Map<String, int> recordTotals;
  final List<UsageRecord> usageDetails;
  final int totalUsedBytes;
  final int unclassifiedBytes;
}

class HistoryDetailProvider extends ChangeNotifier {
  HistoryDetailProvider(this._usageRepository, this._categoryRepository);

  final UsageRepository _usageRepository;
  final QuotaCategoryRepository _categoryRepository;

  HistoryDetailData? _data;
  bool _isLoading = false;
  String? _errorMessage;
  String? _packageId;
  int _requestId = 0;
  bool _disposed = false;

  HistoryDetailData? get data => _data;
  bool get isLoading => _isLoading;
  String? get errorMessage => _errorMessage;

  /// Memuat ringkasan paket [packageId].
  ///
  /// DEVICE_TOTAL tidak dihitung karena dapat tumpang tindih dengan APP_USAGE;
  /// ringkasan memakai alokasi kategori.
  Future<void> load(String? packageId) async {
    if (packageId == null || packageId.isEmpty) {
      _packageId = null;
      _data = null;
      _isLoading = false;
      _errorMessage = 'ID paket tidak ditemukan.';
      _notify();
      return;
    }

    final request = ++_requestId;

    if (_packageId != packageId) {
      // Paket berganti: data paket sebelumnya tidak boleh tampil sekilas.
      _data = null;
    }

    _packageId = packageId;
    _isLoading = true;
    _errorMessage = null;
    _notify();

    try {
      final records = await _usageRepository.getRecords(packageId);
      final allocations = await _usageRepository.getAllocationsByPackage(
        packageId,
      );
      final categories = await _categoryRepository.getByPackage(packageId);

      if (_disposed || request != _requestId) return;

      final categoryNames = <String, String>{
        for (final category in categories)
          if (category.id != null) category.id!: category.categoryName,
      };

      final categoryTotals = <String, int>{};
      final recordTotals = <String, int>{};
      var unclassifiedBytes = 0;

      for (final allocation in allocations) {
        final categoryId = allocation.quotaCategoryId;

        if (categoryId == null) {
          unclassifiedBytes += allocation.allocatedBytes;
        } else {
          categoryTotals.update(
            categoryId,
            (value) => value + allocation.allocatedBytes,
            ifAbsent: () => allocation.allocatedBytes,
          );
        }

        recordTotals.update(
          allocation.usageRecordId,
          (value) => value + allocation.allocatedBytes,
          ifAbsent: () => allocation.allocatedBytes,
        );
      }

      final usageDetails = records.where((record) {
        return record.id != null &&
            recordTotals.containsKey(record.id) &&
            record.recordScope != UsageRecordScope.deviceTotal;
      }).toList();

      usageDetails.sort((a, b) => b.recordedAt.compareTo(a.recordedAt));

      final totalUsedBytes = allocations.fold<int>(
        0,
        (total, allocation) => total + allocation.allocatedBytes,
      );

      _data = HistoryDetailData(
        categoryNames: categoryNames,
        categoryTotals: categoryTotals,
        recordTotals: recordTotals,
        usageDetails: usageDetails,
        totalUsedBytes: totalUsedBytes,
        unclassifiedBytes: unclassifiedBytes,
      );
      _isLoading = false;
      _notify();
    } catch (error, stack) {
      debugPrint('[DATAWISE history] gagal memuat detail: $error');
      debugPrintStack(stackTrace: stack, label: '[DATAWISE history]');

      if (_disposed || request != _requestId) return;

      _data = null;
      _isLoading = false;
      _errorMessage = 'Riwayat pemakaian gagal dimuat.';
      _notify();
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
