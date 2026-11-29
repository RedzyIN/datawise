import 'package:datawise/models/models.dart';
import 'package:datawise/repositories/repositories.dart';
import 'package:datawise/services/alert_service.dart';
import 'package:datawise/services/data_limit_background_service.dart';
import 'package:datawise/services/data_limit_service.dart';
import 'package:datawise/services/local_notification_service.dart';
import 'package:flutter_test/flutter_test.dart';

class _FakeNotificationSink implements NotificationSink {
  final List<String> shownTitles = [];

  @override
  Future<void> init() async {}

  @override
  Future<bool> requestPermission() async => true;

  @override
  Future<bool> show(int id, String title, String body) async {
    shownTitles.add(title);
    return true;
  }
}

class _FakeLocalNotificationService implements LocalNotificationService {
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
  }) async {
    return true;
  }

  @override
  Future<bool> showAlert({
    required int id,
    required String title,
    required String body,
    String? payload,
  }) async {
    return true;
  }

  @override
  Future<bool> scheduleReminder({
    required int id,
    required String title,
    required String body,
    required DateTime scheduledAt,
    required String timezoneId,
    required bool repeatWeekly,
  }) async => true;

  @override
  Future<void> cancelReminder(int id) async {}
}

void main() {
  group('DataLimitBackgroundRunner', () {
    test('menjalankan Smart Alert melalui evaluasi background', () async {
      final now = DateTime.now();
      final today = DateTime(now.year, now.month, now.day);

      final packages = InMemoryPackageRepository();
      final categories = InMemoryQuotaCategoryRepository(packages);
      final usage = InMemoryUsageRepository(packages, categories);
      final alerts = InMemoryAlertRepository(packages);
      final settings = InMemorySettingsRepository();
      final dataLimits = InMemoryDataLimitRepository(packages);

      final notificationService = _FakeLocalNotificationService();
      final sink = _FakeNotificationSink();

      final packageId = await packages.add(
        DataPackage(
          userId: 'user-1',
          packageName: 'Paket Pengujian',
          operatorName: 'Operator',
          advertisedTotalQuotaBytes: 10 * 1024 * 1024 * 1024,
          startDate: today.subtract(const Duration(days: 7)),
          endDate: today.add(const Duration(days: 1)),
          status: PackageStatus.active,
          createdAt: today,
          updatedAt: today,
        ),
      );

      final dataLimitService = DataLimitService(
        dataLimits,
        usage,
        alerts,
        settings,
        notificationService,
      );

      final alertService = AlertServiceImpl(
        alerts,
        settings,
        categoryRepo: categories,
        usageRepo: usage,
        sink: sink,
        now: () => today,
      );

      final evaluated = await DataLimitBackgroundRunner.evaluate(
        packageRepo: packages,
        dataLimitService: dataLimitService,
        alertService: alertService,
        now: today,
      );

      expect(evaluated, 1);
      expect(sink.shownTitles, ['Paket berakhir besok']);

      final logs = await alerts.getByPackage(packageId);

      expect(logs.length, 1);
      expect(logs.single.alertType, 'EXPIRING1D');
    });
  });
}
