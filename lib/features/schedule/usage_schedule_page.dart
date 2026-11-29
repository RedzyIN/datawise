// PEMILIK: Anggota C (Kiki). Pekan 4 (PRD 12.3, FUT-06) - Usage Schedule.
//
// Halaman jadwal pengingat pemakaian. Pengguna dapat menambah, mengubah,
// menonaktifkan, dan menghapus jadwal. Pengingat hanya berupa notifikasi lokal;
// halaman ini tidak pernah memutus mobile data maupun Wi-Fi.
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/theme.dart';
import '../../models/models.dart';
import '../auth/auth_provider.dart';
import 'usage_schedule_provider.dart';

const _dayLabels = ['Sen', 'Sel', 'Rab', 'Kam', 'Jum', 'Sab', 'Min'];

class UsageSchedulePage extends StatefulWidget {
  const UsageSchedulePage({super.key});

  @override
  State<UsageSchedulePage> createState() => _UsageSchedulePageState();
}

class _UsageSchedulePageState extends State<UsageSchedulePage> {
  String? _uid;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();

    final uid = context.watch<AuthProvider>().currentUser?.uid;
    if (uid == _uid) return;

    _uid = uid;
    if (uid == null) return;

    Future.microtask(() async {
      if (!mounted) return;
      await context.read<UsageScheduleProvider>().loadForUser(uid);
    });
  }

  Future<void> _openEditor({UsageSchedule? existing}) async {
    final provider = context.read<UsageScheduleProvider>();
    final pal = AppPageColors.of(context);

    final labelController = TextEditingController(text: existing?.label ?? '');
    var hour = existing?.hour ?? 8;
    var minute = existing?.minute ?? 0;
    var days = existing == null
        ? {for (var day = 1; day <= 7; day++) day}
        : existing.weekdays.toSet();
    var enabled = existing?.enabled ?? true;

    final saved = await showDialog<bool>(
      context: context,
      builder: (dialogContext) {
        return StatefulBuilder(
          builder: (context, setDialogState) {
            final time =
                '${hour.toString().padLeft(2, '0')}:'
                '${minute.toString().padLeft(2, '0')}';

            return AlertDialog(
              title: Text(existing == null ? 'Tambah Jadwal' : 'Ubah Jadwal'),
              content: SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    TextField(
                      controller: labelController,
                      decoration: const InputDecoration(
                        labelText: 'Nama jadwal',
                        hintText: 'Contoh: Cek kuota pagi',
                      ),
                    ),
                    const SizedBox(height: 16),
                    Row(
                      children: [
                        Expanded(child: Text('Jam pengingat: $time')),
                        TextButton.icon(
                          onPressed: () async {
                            final picked = await showTimePicker(
                              context: context,
                              initialTime: TimeOfDay(
                                hour: hour,
                                minute: minute,
                              ),
                            );

                            if (picked == null) return;

                            setDialogState(() {
                              hour = picked.hour;
                              minute = picked.minute;
                            });
                          },
                          icon: const Icon(Icons.access_time_rounded, size: 18),
                          label: const Text('Ubah jam'),
                        ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    Text(
                      'Hari pengingat',
                      style: TextStyle(color: pal.muted, fontSize: 12),
                    ),
                    const SizedBox(height: 6),
                    Wrap(
                      spacing: 6,
                      runSpacing: 6,
                      children: [
                        for (var day = 1; day <= 7; day++)
                          FilterChip(
                            label: Text(_dayLabels[day - 1]),
                            selected: days.contains(day),
                            onSelected: (selected) {
                              setDialogState(() {
                                if (selected) {
                                  days.add(day);
                                } else {
                                  days.remove(day);
                                }
                              });
                            },
                          ),
                      ],
                    ),
                    if (days.isEmpty)
                      Padding(
                        padding: const EdgeInsets.only(top: 8),
                        child: Text(
                          'Pilih minimal satu hari.',
                          style: TextStyle(color: pal.danger, fontSize: 12),
                        ),
                      ),
                    const SizedBox(height: 8),
                    SwitchListTile(
                      contentPadding: EdgeInsets.zero,
                      title: const Text('Pengingat aktif'),
                      value: enabled,
                      onChanged: (value) {
                        setDialogState(() => enabled = value);
                      },
                    ),
                  ],
                ),
              ),
              actions: [
                TextButton(
                  onPressed: () => Navigator.pop(dialogContext, false),
                  child: const Text('Batal'),
                ),
                ElevatedButton(
                  onPressed: days.isEmpty
                      ? null
                      : () async {
                          final ok = await provider.save(
                            existing: existing,
                            label: labelController.text,
                            hour: hour,
                            minute: minute,
                            daysMask: days.fold<int>(
                              0,
                              (mask, day) => mask | (1 << (day - 1)),
                            ),
                            enabled: enabled,
                          );

                          if (!dialogContext.mounted) return;
                          Navigator.pop(dialogContext, ok);
                        },
                  child: const Text('Simpan'),
                ),
              ],
            );
          },
        );
      },
    );

    labelController.dispose();

    if (!mounted) return;

    final error = provider.errorMessage;
    if (saved == true) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            existing == null
                ? 'Jadwal pengingat ditambahkan.'
                : 'Jadwal pengingat diperbarui.',
          ),
        ),
      );
    } else if (error != null) {
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(error)));
    }
  }

  Future<void> _confirmDelete(UsageSchedule schedule) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Hapus jadwal?'),
        content: Text('Jadwal "${schedule.label}" akan dihapus.'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: const Text('Batal'),
          ),
          ElevatedButton(
            onPressed: () => Navigator.pop(dialogContext, true),
            child: const Text('Hapus'),
          ),
        ],
      ),
    );

    if (confirmed != true || !mounted) return;

    final provider = context.read<UsageScheduleProvider>();
    final ok = await provider.remove(schedule);

    if (!mounted) return;

    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          ok
              ? 'Jadwal pengingat dihapus.'
              : provider.errorMessage ?? 'Jadwal gagal dihapus.',
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final pal = AppPageColors.of(context);
    final schedule = context.watch<UsageScheduleProvider>();
    final signedIn = context.watch<AuthProvider>().currentUser != null;

    return Scaffold(
      backgroundColor: pal.background,
      appBar: AppBar(
        title: const Text('Jadwal Penggunaan'),
        backgroundColor: pal.surface,
        foregroundColor: pal.ink,
        elevation: 0,
      ),
      floatingActionButton: signedIn
          ? FloatingActionButton.extended(
              onPressed: () => _openEditor(),
              backgroundColor: pal.primary,
              foregroundColor: pal.onPrimary,
              icon: const Icon(Icons.add_alarm_rounded),
              label: const Text('Tambah Jadwal'),
            )
          : null,
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 96),
        children: [
          Text(
            'Atur pengingat untuk memeriksa pemakaian kuota pada jam tertentu. '
            'Pengingat hanya berupa notifikasi lokal dan tidak memutus koneksi '
            'internet.',
            style: TextStyle(color: pal.muted, fontSize: 12, height: 1.4),
          ),
          const SizedBox(height: 12),
          if (!signedIn)
            _Message(
              text: 'Masuk ke akun untuk mengatur jadwal pengingat.',
              pal: pal,
            )
          else if (schedule.isLoading)
            Padding(
              padding: const EdgeInsets.only(top: 40),
              child: Center(
                child: CircularProgressIndicator(color: pal.primary),
              ),
            )
          else if (schedule.errorMessage != null && !schedule.hasSchedules)
            _Message(text: schedule.errorMessage!, pal: pal)
          else if (!schedule.hasSchedules)
            _Message(
              text:
                  'Belum ada jadwal. Tambahkan jadwal agar DATAWISE mengingatkan '
                  'pemeriksaan kuota secara berkala.',
              pal: pal,
            )
          else
            ...schedule.schedules.map(
              (item) => _ScheduleCard(
                pal: pal,
                schedule: item,
                onEdit: () => _openEditor(existing: item),
                onDelete: () => _confirmDelete(item),
                onToggle: (value) => schedule.setEnabled(item, value),
              ),
            ),
        ],
      ),
    );
  }
}

class _ScheduleCard extends StatelessWidget {
  const _ScheduleCard({
    required this.pal,
    required this.schedule,
    required this.onEdit,
    required this.onDelete,
    required this.onToggle,
  });

  final AppPageColors pal;
  final UsageSchedule schedule;
  final VoidCallback onEdit;
  final VoidCallback onDelete;
  final ValueChanged<bool> onToggle;

  String get _daysText {
    if (schedule.isDaily) return 'Setiap hari';
    return schedule.weekdays.map((day) => _dayLabels[day - 1]).join(', ');
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.fromLTRB(14, 12, 8, 12),
      decoration: BoxDecoration(
        color: pal.surface,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: pal.line),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: InkWell(
                  onTap: onEdit,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        schedule.label,
                        style: TextStyle(
                          color: pal.ink,
                          fontSize: 15,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        '${schedule.timeLabel} • $_daysText',
                        style: TextStyle(color: pal.muted, fontSize: 12),
                      ),
                    ],
                  ),
                ),
              ),
              Switch(value: schedule.enabled, onChanged: onToggle),
            ],
          ),
          Row(
            children: [
              TextButton.icon(
                onPressed: onEdit,
                icon: const Icon(Icons.edit_outlined, size: 16),
                label: const Text('Ubah'),
              ),
              TextButton.icon(
                onPressed: onDelete,
                icon: Icon(Icons.delete_outline, size: 16, color: pal.danger),
                label: Text('Hapus', style: TextStyle(color: pal.danger)),
              ),
              const Spacer(),
              Padding(
                padding: const EdgeInsets.only(right: 6),
                child: Text(
                  schedule.enabled ? 'Aktif' : 'Nonaktif',
                  style: TextStyle(
                    color: schedule.enabled ? pal.success : pal.muted,
                    fontSize: 11,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _Message extends StatelessWidget {
  const _Message({required this.text, required this.pal});

  final String text;
  final AppPageColors pal;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: pal.surface,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: pal.line),
      ),
      child: Text(
        text,
        style: TextStyle(color: pal.ink, fontSize: 13, height: 1.4),
      ),
    );
  }
}
