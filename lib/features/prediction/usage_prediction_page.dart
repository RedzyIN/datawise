// PEMILIK: Anggota D (Nero). Pekan 4 (PRD 12.4) - Usage Prediction (FUT-01).
//
// Fitur lanjutan yang dipilih pada pekan 4 adalah Usage Prediction; Home Screen
// Widget ditandai ditunda karena menunggu data service yang stabil.
//
// Halaman ini hanya MENAMPILKAN prediksi dari komponen murni UsagePrediction:
// rata-rata pemakaian harian dari catatan tersimpan (usage_records) dan sisa
// kuota paket. Bila histori belum cukup, fitur ditandai "Belum aktif".
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/constants.dart';
import '../../core/theme.dart';
import '../../models/models.dart';
import '../dashboard/dashboard_provider.dart';
import 'usage_prediction.dart';

/// Skala yang sama dengan Dashboard agar ukuran teks dan kartu konsisten.
const double _k = 1.2;
double _u(double v) => v * _k;

const _bulan = [
  'Januari',
  'Februari',
  'Maret',
  'April',
  'Mei',
  'Juni',
  'Juli',
  'Agustus',
  'September',
  'Oktober',
  'November',
  'Desember',
];

String _gb(num bytes) =>
    '${(bytes / kBytesPerGB).toStringAsFixed(2).replaceAll('.', ',')} GB';

String _longDate(DateTime d) => '${d.day} ${_bulan[d.month - 1]}';

String _fullDate(DateTime d) => '${_longDate(d)} ${d.year}';

/// Halaman prediksi kuota untuk paket aktif.
///
/// [userId] dipakai hanya untuk memuat ulang data lewat provider; semua angka
/// berasal dari repository yang sudah dimuat Dashboard.
class UsagePredictionPage extends StatefulWidget {
  const UsagePredictionPage({super.key, required this.userId});

  final String userId;

  @override
  State<UsagePredictionPage> createState() => _UsagePredictionPageState();
}

class _UsagePredictionPageState extends State<UsagePredictionPage> {
  int _windowDays = UsagePrediction.defaultWindowDays;

  Future<void> _refresh() =>
      context.read<DashboardProvider>().refresh(widget.userId);

  @override
  Widget build(BuildContext context) {
    final pal = AppPageColors.of(context);
    final d = context.watch<DashboardProvider>();
    final today = DateTime.now();
    final todayOnly = dateOnly(today);
    final package = d.package;

    final prediction = UsagePrediction.compute(
      storedDailyUsage: d.storedDailyUsage,
      remainingBytes: d.remainingBytes,
      today: today,
      packageEndDate: package?.endDate ?? todayOnly,
      windowDays: _windowDays,
    );

    final todaySessionBytes = d.storedDailyUsage.containsKey(todayOnly)
        ? null
        : d.dailyUsage[todayOnly];

    return Scaffold(
      body: Container(
        decoration: BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [pal.background, pal.backgroundEnd],
          ),
        ),
        child: SafeArea(
          child: Column(
            children: [
              _Header(onBack: () => Navigator.pop(context)),
              Expanded(
                child: RefreshIndicator(
                  color: pal.primary,
                  onRefresh: _refresh,
                  child: ListView(
                    physics: const AlwaysScrollableScrollPhysics(),
                    padding: EdgeInsets.fromLTRB(_u(12), _u(6), _u(12), _u(16)),
                    children: [
                      Text(
                        'Prediksi Kuota',
                        style: TextStyle(
                          color: pal.ink,
                          fontSize: _u(15),
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                      SizedBox(height: _u(3)),
                      Text(
                        'Perkiraan kapan kuota habis dari pola pemakaian '
                        'tersimpan. Angka adalah estimasi perangkat, bukan '
                        'catatan resmi operator.',
                        style: TextStyle(
                          color: pal.muted,
                          fontSize: _u(8.5),
                          height: 1.35,
                        ),
                      ),
                      SizedBox(height: _u(9)),
                      Row(
                        children: [
                          _RangeChip(
                            label: '7 hari',
                            selected: _windowDays == 7,
                            onTap: () => setState(() => _windowDays = 7),
                          ),
                          SizedBox(width: _u(6)),
                          _RangeChip(
                            label: '14 hari',
                            selected: _windowDays == 14,
                            onTap: () => setState(() => _windowDays = 14),
                          ),
                          const Spacer(),
                          Text(
                            '${prediction.recordedDays} hari tercatat',
                            style: TextStyle(color: pal.muted, fontSize: _u(8)),
                          ),
                        ],
                      ),
                      SizedBox(height: _u(8)),
                      _StatusBanner(
                        prediction: prediction,
                        todaySessionBytes: todaySessionBytes,
                      ),
                      SizedBox(height: _u(9)),
                      _ForecastCard(prediction: prediction),
                      SizedBox(height: _u(9)),
                      Row(
                        children: [
                          Expanded(
                            child: _SummaryCard(
                              label: 'Rerata / hari',
                              value: _gb(prediction.averageDailyBytes),
                            ),
                          ),
                          SizedBox(width: _u(7)),
                          Expanded(
                            child: _SummaryCard(
                              label: 'Sisa kuota',
                              value: _gb(prediction.remainingBytes),
                            ),
                          ),
                        ],
                      ),
                      SizedBox(height: _u(9)),
                      _SourceCard(
                        prediction: prediction,
                        hasPermission: d.hasPermission,
                        lastUpdatedAt: d.lastUpdatedAt,
                      ),
                      SizedBox(height: _u(8)),
                      Text(
                        'Prediksi dihitung dari sisa kuota dibagi rerata '
                        'pemakaian harian catatan tersimpan. Semakin banyak '
                        'hari tercatat, semakin stabil perkiraannya.',
                        style: TextStyle(
                          color: pal.muted,
                          fontSize: _u(7.5),
                          height: 1.35,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _Header extends StatelessWidget {
  const _Header({required this.onBack});

  final VoidCallback onBack;

  @override
  Widget build(BuildContext context) {
    final pal = AppPageColors.of(context);

    return Padding(
      padding: EdgeInsets.fromLTRB(_u(12), _u(8), _u(12), _u(2)),
      child: Row(
        children: [
          InkResponse(
            onTap: onBack,
            radius: _u(20),
            child: Padding(
              padding: EdgeInsets.all(_u(6)),
              child: Icon(
                Icons.arrow_back_rounded,
                color: pal.ink,
                size: _u(18),
              ),
            ),
          ),
          SizedBox(width: _u(3)),
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'DATAWISE',
                style: TextStyle(
                  color: pal.ink,
                  fontWeight: FontWeight.w800,
                  fontSize: _u(11),
                  letterSpacing: .4,
                ),
              ),
              Text(
                'Prediksi Kuota',
                style: TextStyle(color: pal.muted, fontSize: _u(8)),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _RangeChip extends StatelessWidget {
  const _RangeChip({
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final pal = AppPageColors.of(context);

    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: EdgeInsets.symmetric(horizontal: _u(10), vertical: _u(5)),
        decoration: BoxDecoration(
          color: selected ? pal.primaryDeep : pal.surface,
          borderRadius: BorderRadius.circular(20),
          border: Border.all(color: selected ? pal.primaryDeep : pal.line),
        ),
        child: Text(
          label,
          style: TextStyle(
            color: selected ? pal.onPrimary : pal.primary,
            fontSize: _u(8),
            fontWeight: FontWeight.w700,
          ),
        ),
      ),
    );
  }
}

class _StatusBanner extends StatelessWidget {
  const _StatusBanner({
    required this.prediction,
    required this.todaySessionBytes,
  });

  final UsagePrediction prediction;
  final int? todaySessionBytes;

  @override
  Widget build(BuildContext context) {
    final pal = AppPageColors.of(context);
    final sessionNote = todaySessionBytes == null
        ? ''
        : ' Statistik perangkat hari ini (${_gb(todaySessionBytes!)}) belum '
              'tersimpan sebagai riwayat, jadi belum dipakai prediksi.';

    final String title;
    final String message;
    final IconData icon;
    final Color background;
    final Color border;
    final Color foreground;

    switch (prediction.status) {
      case PredictionStatus.active:
        title = 'Prediksi aktif';
        message =
            'Prediksi memakai ${prediction.recordedDays} hari catatan '
            'pemakaian tersimpan dari repository.$sessionNote';
        icon = Icons.insights_rounded;
        background = pal.mint;
        border = pal.line;
        foreground = pal.primary;
      case PredictionStatus.quotaEmpty:
        title = 'Kuota habis';
        message =
            'Sisa kuota 0 GB sehingga tanggal habis tidak perlu diprediksi. '
            'Perbarui paket untuk melihat prediksi baru.$sessionNote';
        icon = Icons.data_usage_rounded;
        background = pal.dangerBg;
        border = pal.danger;
        foreground = pal.danger;
      case PredictionStatus.packageExpired:
        title = 'Masa aktif berakhir';
        message =
            'Masa aktif paket sudah berakhir, sehingga prediksi tidak '
            'dihitung. Perbarui paket agar prediksi dapat ditampilkan.';
        icon = Icons.event_busy_rounded;
        background = pal.noticeBg;
        border = pal.noticeBorder;
        foreground = pal.warning;
      case PredictionStatus.insufficientHistory:
        title = 'Belum aktif';
        message =
            'Prediksi membutuhkan minimal ${prediction.minRecordedDays} hari '
            'catatan pemakaian tersimpan (saat ini '
            '${prediction.recordedDays} hari dari ${prediction.windowDays} '
            'hari). Catat pemakaian manual atau dari perangkat untuk mulai '
            'melihat prediksi.$sessionNote';
        icon = Icons.hourglass_empty_rounded;
        background = pal.noticeBg;
        border = pal.noticeBorder;
        foreground = pal.warning;
    }

    return Container(
      width: double.infinity,
      padding: EdgeInsets.all(_u(9)),
      decoration: BoxDecoration(
        color: background,
        borderRadius: BorderRadius.circular(_u(9)),
        border: Border.all(color: border),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, size: _u(14), color: foreground),
          SizedBox(width: _u(7)),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: TextStyle(
                    color: foreground,
                    fontSize: _u(8.5),
                    fontWeight: FontWeight.w800,
                  ),
                ),
                SizedBox(height: _u(2)),
                Text(
                  message,
                  style: TextStyle(
                    color: pal.ink,
                    fontSize: _u(8),
                    height: 1.35,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _ForecastCard extends StatelessWidget {
  const _ForecastCard({required this.prediction});

  final UsagePrediction prediction;

  @override
  Widget build(BuildContext context) {
    final pal = AppPageColors.of(context);
    final active = prediction.isActive;
    final tight = prediction.isTight;

    final String headline;
    final String detail;
    final String badge;
    final Color badgeBg;
    final Color badgeFg;

    if (active) {
      headline = tight
          ? '± ${prediction.daysUntilEmpty} hari lagi'
          : 'Aman sampai masa aktif';
      detail = tight
          ? 'Perkiraan kuota habis ${_fullDate(prediction.emptyDate!)}.'
          : 'Perkiraan habis ${_longDate(prediction.emptyDate!)} masih '
                'setelah paket berakhir ${_longDate(prediction.packageEndDate)}.';
      badge = tight ? 'Berisiko' : 'Aman';
      badgeBg = tight ? pal.noticeBg : pal.mint;
      badgeFg = tight ? pal.warning : pal.primary;
    } else {
      headline = prediction.status == PredictionStatus.quotaEmpty
          ? 'Kuota habis'
          : prediction.status == PredictionStatus.packageExpired
          ? 'Masa aktif berakhir'
          : 'Belum aktif';
      detail = prediction.status == PredictionStatus.insufficientHistory
          ? 'Butuh minimal ${prediction.minRecordedDays} hari catatan '
                'tersimpan untuk menghitung perkiraan.'
          : 'Perkiraan tanggal habis belum dapat dihitung.';
      badge = headline;
      badgeBg = prediction.status == PredictionStatus.quotaEmpty
          ? pal.dangerBg
          : pal.noticeBg;
      badgeFg = prediction.status == PredictionStatus.quotaEmpty
          ? pal.danger
          : pal.warning;
    }

    return Container(
      width: double.infinity,
      padding: EdgeInsets.all(_u(12)),
      decoration: BoxDecoration(
        color: pal.surface,
        borderRadius: BorderRadius.circular(_u(13)),
        border: Border.all(color: pal.line),
        boxShadow: pal.isDark
            ? null
            : const [
                BoxShadow(
                  color: Color(0x0F00695C),
                  blurRadius: 14,
                  offset: Offset(0, 4),
                ),
              ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  'Perkiraan Kuota Habis',
                  style: TextStyle(
                    color: pal.muted,
                    fontSize: _u(8.5),
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
              Container(
                padding: EdgeInsets.symmetric(
                  horizontal: _u(7),
                  vertical: _u(3),
                ),
                decoration: BoxDecoration(
                  color: badgeBg,
                  borderRadius: BorderRadius.circular(20),
                ),
                child: Text(
                  badge,
                  style: TextStyle(
                    color: badgeFg,
                    fontSize: _u(7.5),
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
            ],
          ),
          SizedBox(height: _u(7)),
          Text(
            headline,
            style: TextStyle(
              color: pal.ink,
              fontSize: _u(20),
              height: 1.15,
              fontWeight: FontWeight.w800,
            ),
          ),
          SizedBox(height: _u(4)),
          Text(
            detail,
            style: TextStyle(color: pal.muted, fontSize: _u(8), height: 1.35),
          ),
        ],
      ),
    );
  }
}

class _SummaryCard extends StatelessWidget {
  const _SummaryCard({required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    final pal = AppPageColors.of(context);

    return Container(
      padding: EdgeInsets.all(_u(9)),
      decoration: BoxDecoration(
        color: pal.surface,
        borderRadius: BorderRadius.circular(_u(12)),
        border: Border.all(color: pal.line),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            label,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(color: pal.muted, fontSize: _u(7.5)),
          ),
          SizedBox(height: _u(4)),
          Text(
            value,
            style: TextStyle(
              color: pal.ink,
              fontSize: _u(11),
              fontWeight: FontWeight.w800,
            ),
          ),
        ],
      ),
    );
  }
}

class _SourceCard extends StatelessWidget {
  const _SourceCard({
    required this.prediction,
    required this.hasPermission,
    required this.lastUpdatedAt,
  });

  final UsagePrediction prediction;
  final bool hasPermission;
  final DateTime? lastUpdatedAt;

  String get _updatedText {
    final t = lastUpdatedAt;
    if (t == null) return 'Belum pernah diperbarui';
    final hh = t.hour.toString().padLeft(2, '0');
    final mm = t.minute.toString().padLeft(2, '0');
    return '${_longDate(t)} $hh:$mm';
  }

  @override
  Widget build(BuildContext context) {
    final pal = AppPageColors.of(context);

    return Container(
      width: double.infinity,
      padding: EdgeInsets.all(_u(11)),
      decoration: BoxDecoration(
        color: pal.surface,
        borderRadius: BorderRadius.circular(_u(13)),
        border: Border.all(color: pal.line),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Dasar Prediksi',
            style: TextStyle(
              color: pal.ink,
              fontSize: _u(10),
              fontWeight: FontWeight.w700,
            ),
          ),
          SizedBox(height: _u(6)),
          _InfoRow(
            label: 'Hari tercatat',
            value:
                '${prediction.recordedDays} dari ${prediction.windowDays} hari',
          ),
          _InfoRow(
            label: 'Rerata harian',
            value: _gb(prediction.averageDailyBytes),
          ),
          _InfoRow(
            label: 'Sisa masa aktif',
            value: '${prediction.daysLeftInPackage} hari',
          ),
          const _InfoRow(
            label: 'Sumber data',
            value: 'usage_records (repository)',
          ),
          _InfoRow(
            label: 'Izin akses penggunaan',
            value: hasPermission ? 'Aktif' : 'Belum diberikan',
          ),
          _InfoRow(label: 'Terakhir diperbarui', value: _updatedText),
        ],
      ),
    );
  }
}

class _InfoRow extends StatelessWidget {
  const _InfoRow({required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    final pal = AppPageColors.of(context);

    return Padding(
      padding: EdgeInsets.symmetric(vertical: _u(2.5)),
      child: Row(
        children: [
          Expanded(
            child: Text(
              label,
              style: TextStyle(color: pal.muted, fontSize: _u(8)),
            ),
          ),
          Text(
            value,
            style: TextStyle(
              color: pal.ink,
              fontSize: _u(8),
              fontWeight: FontWeight.w700,
            ),
          ),
        ],
      ),
    );
  }
}
