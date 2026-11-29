import 'package:datawise/core/constants.dart';
import 'package:datawise/features/prediction/usage_prediction.dart';
import 'package:datawise/models/models.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  final today = DateTime(2026, 11, 29);
  const gb = kBytesPerGB;

  Map<DateTime, int> usage(List<int> bytesPerDay) => {
    for (var i = 0; i < bytesPerDay.length; i++)
      dateOnly(today.subtract(Duration(days: i))): bytesPerDay[i],
  };

  UsagePrediction compute({
    Map<DateTime, int>? daily,
    int remaining = 5 * gb,
    int windowDays = UsagePrediction.defaultWindowDays,
    DateTime? endDate,
  }) => UsagePrediction.compute(
    storedDailyUsage: daily ?? usage([gb, gb, gb]),
    remainingBytes: remaining,
    today: today,
    packageEndDate: endDate ?? today.add(const Duration(days: 20)),
    windowDays: windowDays,
  );

  test('tiga hari catatan menghasilkan prediksi tanggal kuota habis', () {
    final p = compute();

    expect(p.status, PredictionStatus.active);
    expect(p.recordedDays, 3);
    expect(p.averageDailyBytes, gb);
    expect(p.daysUntilEmpty, 5);
    expect(p.emptyDate, DateTime(2026, 12, 4));
    expect(p.daysLeftInPackage, 20);
    expect(p.isTight, isTrue);
  });

  test('prediksi aman bila perkiraan habis melewati masa aktif', () {
    final p = compute(
      remaining: 20 * gb,
      endDate: today.add(const Duration(days: 3)),
    );

    expect(p.status, PredictionStatus.active);
    expect(p.daysUntilEmpty, 20);
    expect(p.isTight, isFalse);
  });

  test('histori kurang dari tiga hari menandai belum aktif', () {
    final p = compute(daily: usage([gb, gb]));

    expect(p.status, PredictionStatus.insufficientHistory);
    expect(p.recordedDays, 2);
    expect(p.daysUntilEmpty, isNull);
    expect(p.emptyDate, isNull);
  });

  test('jendela 14 hari memakai catatan yang lebih lama', () {
    final daily = {
      dateOnly(today): gb,
      dateOnly(today.subtract(const Duration(days: 1))): gb,
      dateOnly(today.subtract(const Duration(days: 2))): gb,
      dateOnly(today.subtract(const Duration(days: 9))): 2 * gb,
    };

    final seven = compute(daily: daily);
    final fourteen = compute(daily: daily, windowDays: 14);

    expect(seven.recordedDays, 3);
    expect(seven.averageDailyBytes, gb);
    expect(fourteen.recordedDays, 4);
    expect(fourteen.averageDailyBytes, (5 * gb) ~/ 4);
  });

  test('sisa kuota nol menandai kuota habis', () {
    final p = compute(remaining: 0);

    expect(p.status, PredictionStatus.quotaEmpty);
    expect(p.daysUntilEmpty, isNull);
  });

  test('masa aktif berakhir tidak menghitung prediksi', () {
    final p = compute(endDate: today.subtract(const Duration(days: 1)));

    expect(p.status, PredictionStatus.packageExpired);
    expect(p.daysLeftInPackage, 0);
    expect(p.daysUntilEmpty, isNull);
  });

  test('catatan bernilai nol belum membentuk pola pemakaian', () {
    final p = compute(daily: usage([0, 0, 0]));

    expect(p.status, PredictionStatus.insufficientHistory);
    expect(p.averageDailyBytes, 0);
    expect(p.hasUsagePattern, isFalse);
  });
}
