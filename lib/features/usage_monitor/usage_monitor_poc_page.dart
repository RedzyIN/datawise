// Halaman bukti PoC Usage Monitor.
//
// UI hanya berbicara dengan UsageService lewat Provider; tidak ada akses
// MethodChannel langsung dari halaman (aturan arsitektur DATAWISE).
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/format_utils.dart';
import '../../models/models.dart';
import '../../services/usage_service.dart';

class UsageMonitorPocPage extends StatefulWidget {
  const UsageMonitorPocPage({super.key});

  @override
  State<UsageMonitorPocPage> createState() => _UsageMonitorPocPageState();
}

class _UsageMonitorPocPageState extends State<UsageMonitorPocPage> {
  bool? hasPermission;
  bool isLoading = false;
  UsageReading? usageResult;
  String message = 'Belum ada pengujian';

  UsageService get _usage => context.read<UsageService>();

  Future<void> checkPermission() async {
    setState(() {
      isLoading = true;
      message = 'Memeriksa izin...';
    });

    final granted = await _usage.hasPermission();

    if (!mounted) return;

    setState(() {
      hasPermission = granted;
      isLoading = false;
      message = granted
          ? 'Izin Usage Access aktif'
          : 'Izin Usage Access belum aktif';
    });
  }

  Future<void> openUsageSettings() async {
    await _usage.openUsageAccessSettings();

    if (!mounted) return;

    setState(() {
      message = 'Membuka pengaturan Usage Access';
    });
  }

  Future<void> readMobileUsage() async {
    final now = DateTime.now();
    final start = DateTime(now.year, now.month, now.day);

    setState(() {
      isLoading = true;
      usageResult = null;
      message = 'Membaca penggunaan data...';
    });

    final reading = await _usage.readMobileUsage(start, now);

    if (!mounted) return;

    setState(() {
      usageResult = reading;
      isLoading = false;
      message = reading.status == UsageReadStatus.ok
          ? 'Pembacaan selesai'
          : (reading.message ?? 'Pembacaan gagal');
    });
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final reading = usageResult;

    return Scaffold(
      appBar: AppBar(title: const Text('Usage Monitor PoC')),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Icon(Icons.data_usage, size: 65, color: theme.colorScheme.primary),
            const SizedBox(height: 12),

            const Text(
              'Pengujian Usage Monitor',
              textAlign: TextAlign.center,
              style: TextStyle(fontSize: 21, fontWeight: FontWeight.bold),
            ),

            const SizedBox(height: 20),

            Card(
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  children: [
                    const Text('Status Pengujian'),
                    const SizedBox(height: 8),
                    Text(message, textAlign: TextAlign.center),
                    if (isLoading)
                      const Padding(
                        padding: EdgeInsets.all(12),
                        child: CircularProgressIndicator(),
                      ),
                  ],
                ),
              ),
            ),

            const SizedBox(height: 15),

            ElevatedButton.icon(
              onPressed: isLoading ? null : checkPermission,
              icon: const Icon(Icons.security),
              label: const Text('Periksa Usage Access'),
            ),

            ElevatedButton.icon(
              onPressed: isLoading ? null : openUsageSettings,
              icon: const Icon(Icons.settings),
              label: const Text('Buka Pengaturan Izin'),
            ),

            ElevatedButton.icon(
              onPressed: isLoading ? null : readMobileUsage,
              icon: const Icon(Icons.network_check),
              label: const Text('Baca Penggunaan Data'),
            ),

            const SizedBox(height: 20),

            if (hasPermission != null)
              ListTile(
                leading: Icon(
                  hasPermission! ? Icons.check_circle : Icons.cancel_outlined,
                  color: hasPermission!
                      ? theme.colorScheme.primary
                      : theme.colorScheme.error,
                ),
                title: const Text('Usage Access'),
                subtitle: Text(hasPermission! ? 'Aktif' : 'Belum aktif'),
              ),

            if (reading != null) ...[
              const Divider(),
              const Text(
                'Hasil Pembacaan',
                style: TextStyle(fontWeight: FontWeight.bold, fontSize: 18),
              ),
              ListTile(
                title: const Text('Status'),
                subtitle: Text(reading.status.name),
              ),
              ListTile(
                title: const Text('Total Penggunaan'),
                subtitle: Text(formatBytes(reading.totalBytes)),
              ),
              ListTile(
                title: const Text('Total Byte'),
                subtitle: Text('${reading.totalBytes}'),
              ),
              ListTile(
                title: const Text('Rentang'),
                subtitle: Text('${reading.start} – ${reading.end}'),
              ),
              ListTile(
                title: const Text('Pesan'),
                subtitle: Text(reading.message ?? '-'),
              ),
            ],
          ],
        ),
      ),
    );
  }
}
