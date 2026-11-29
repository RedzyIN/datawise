import 'package:datawise/features/schedule/usage_schedule_provider.dart';
import 'package:datawise/models/models.dart';
import 'package:datawise/repositories/in_memory/in_memory_repositories.dart';
import 'package:datawise/services/local_notification_service.dart';
import 'package:datawise/services/usage_schedule_service.dart';
import 'package:flutter_test/flutter_test.dart';

class _FakeNotifier implements LocalNotificationService {
  final List<int> scheduled = [];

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
  }) async => true;

  @override
  Future<bool> showAlert({
    required int id,
    required String title,
    required String body,
    String? payload,
  }) async => true;

  @override
  Future<bool> scheduleReminder({
    required int id,
    required String title,
    required String body,
    required DateTime scheduledAt,
    required String timezoneId,
    required bool repeatWeekly,
  }) async {
    scheduled.add(id);
    return true;
  }

  @override
  Future<void> cancelReminder(int id) async {}
}

void main() {
  late InMemoryUsageScheduleRepository repository;
  late InMemorySettingsRepository settings;
  late _FakeNotifier notifier;
  late UsageScheduleProvider provider;

  setUp(() {
    repository = InMemoryUsageScheduleRepository();
    settings = InMemorySettingsRepository();
    notifier = _FakeNotifier();

    provider = UsageScheduleProvider(
      UsageScheduleService(
        repository,
        notifier,
        now: () => DateTime.utc(2026, 11, 29, 1),
      ),
      settings,
    );
  });

  tearDown(() => provider.dispose());

  test('tanpa akun tidak memuat jadwal', () async {
    await provider.loadForUser(null);

    expect(provider.schedules, isEmpty);
    expect(provider.isSignedIn, isFalse);
    expect(notifier.scheduled, isEmpty);
  });

  test('membuat, mengubah status, dan menghapus jadwal', () async {
    await provider.loadForUser('u1');

    final created = await provider.save(
      label: 'Cek pagi',
      hour: 7,
      minute: 30,
      daysMask: UsageSchedule.allDaysMask,
      enabled: true,
    );

    expect(created, isTrue);
    expect(provider.schedules, hasLength(1));
    expect(provider.schedules.single.timeLabel, '07:30');
    expect(notifier.scheduled, isNotEmpty);

    final schedule = provider.schedules.single;

    await provider.setEnabled(schedule, false);

    expect(provider.schedules.single.enabled, isFalse);

    final removed = await provider.remove(provider.schedules.single);

    expect(removed, isTrue);
    expect(provider.schedules, isEmpty);
    expect(await repository.getByUser('u1'), isEmpty);
  });

  test('validasi gagal memberikan pesan tanpa menyimpan', () async {
    await provider.loadForUser('u1');

    final saved = await provider.save(
      label: '',
      hour: 7,
      minute: 0,
      daysMask: UsageSchedule.allDaysMask,
      enabled: true,
    );

    expect(saved, isFalse);
    expect(provider.errorMessage, 'Nama jadwal wajib diisi.');
    expect(provider.schedules, isEmpty);
  });

  test('jadwal akun A tidak terbawa ke akun B', () async {
    await provider.loadForUser('u1');

    await provider.save(
      label: 'Milik A',
      hour: 9,
      minute: 0,
      daysMask: UsageSchedule.allDaysMask,
      enabled: true,
    );

    expect(provider.schedules, hasLength(1));

    await provider.loadForUser('u2');

    expect(provider.schedules, isEmpty);

    await provider.loadForUser('u1');

    expect(provider.schedules, hasLength(1));
    expect(provider.schedules.single.label, 'Milik A');
  });

  test('zona waktu akun dibaca dari pengaturan', () async {
    await settings.upsert(
      UserSetting(
        userId: 'u1',
        themeMode: 'LIGHT',
        paletteKey: 'TEAL',
        notificationsEnabled: true,
        timezoneId: 'Asia/Jakarta',
        updatedAt: DateTime.utc(2026, 11, 20),
      ),
    );

    await provider.loadForUser('u1');

    expect(provider.timezoneId, 'Asia/Jakarta');
  });
}
