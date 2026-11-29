// Status izin notifikasi Android adalah sumber kebenaran, terpisah dari
// preferensi aplikasi.
import 'dart:io';

import 'package:datawise/features/settings/settings_provider.dart';
import 'package:datawise/repositories/repositories.dart';
import 'package:datawise/services/data_export_service.dart';
import 'package:datawise/services/local_notification_service.dart';
import 'package:datawise/services/usage_service.dart';
import 'package:flutter_test/flutter_test.dart';

class _FakeUsageService implements UsageService {
  @override
  Future<bool> hasPermission() async => false;

  @override
  Future<void> openUsageAccessSettings() async {}

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _FakeExportService implements DataExportService {
  @override
  Future<DataExportResult> exportAndShare(
    String userId, {
    DateTime? now,
  }) async {
    return DataExportResult(
      file: File('backup.json'),
      packageCount: 0,
      usageRecordCount: 0,
      totalRows: 0,
    );
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _FakeNotificationService implements LocalNotificationService {
  bool allowed = false;
  int requestCalls = 0;

  @override
  Future<bool> init() async => true;

  @override
  Future<bool> requestPermission() async {
    requestCalls++;
    allowed = true;
    return true;
  }

  @override
  Future<bool> notificationsAllowed() async => allowed;

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

void main() {
  test(
    'status izin notifikasi dibaca dari Android, bukan dari preferensi',
    () async {
      final notifications = _FakeNotificationService();
      final provider = SettingsProvider(
        InMemorySettingsRepository(),
        _FakeUsageService(),
        _FakeExportService(),
        notifications,
      );

      await provider.loadForUser('user-1');

      expect(provider.notificationsAllowed, isFalse);
      // Preferensi aplikasi tetap aktif walau izin Android belum diberikan.
      expect(provider.notificationsEnabled, isTrue);

      await provider.requestNotificationPermission();

      expect(notifications.requestCalls, 1);
      expect(provider.notificationsAllowed, isTrue);
    },
  );

  test('tanpa infrastruktur notifikasi, status aman dan tidak crash', () async {
    final provider = SettingsProvider(
      InMemorySettingsRepository(),
      _FakeUsageService(),
      _FakeExportService(),
    );

    await provider.loadForUser('user-1');
    await provider.requestNotificationPermission();

    expect(provider.notificationsAllowed, isFalse);
  });
}
