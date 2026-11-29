// PEMILIK: Anggota D (Nero). Pekan 3 (PRD 12.3) - Usage Analytics (kondisional).
//
// Halaman ini hanya MENAMPILKAN data. Tren diambil dari catatan pemakaian yang
// sudah tersimpan di repository (usage_records) lewat DashboardProvider.
// Bila riwayat belum cukup, fitur ditandai "Belum aktif" dan sumber datanya
// dijelaskan, sesuai hasil yang diminta PRD 12.3.
//
// Seluruh warna diambil dari AppPageColors sehingga halaman mengikuti tema
// aplikasi: Light Theme memakai palet terang, Dark Theme memakai palet gelap.
import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/constants.dart';
import '../../core/theme.dart';
import '../../models/models.dart';
import '../dashboard/dashboard_provider.dart';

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
const _bulanSingkat = [
  'Jan',
  'Feb',
  'Mar',
  'Apr',
  'Mei',
  'Jun',
  'Jul',
  'Agu',
  'Sep',
  'Okt',
  'Nov',
  'Des',
];
const _hari = ['Sen', 'Sel', 'Rab', 'Kam', 'Jum', 'Sab', 'Min'];

String _gb(num bytes) =>
    '${(bytes / kBytesPerGB).toStringAsFixed(2).replaceAll('.', ',')} GB';

String _gbShort(num bytes) {
  final v = bytes / kBytesPerGB;
  final s = v == v.roundToDouble()
      ? v.toStringAsFixed(0)
      : v.toStringAsFixed(1);
  return '${s.replaceAll('.', ',')} GB';
}

String _longDate(DateTime d) => '${d.day} ${_bulan[d.month - 1]}';

String _shortDate(DateTime d) => '${d.day} ${_bulanSingkat[d.month - 1]}';

class _TrendPoint {
  const _TrendPoint(this.day, this.bytes);

  final DateTime day;
  final int bytes;
}

/// Halaman Usage Analytics untuk paket aktif.
///
/// [userId] dipakai hanya untuk memuat ulang data lewat provider; semua angka
/// berasal dari repository yang sudah dimuat Dashboard.
class UsageAnalyticsPage extends StatefulWidget {
  const UsageAnalyticsPage({super.key, required this.userId});

  final String userId;

  @override
  State<UsageAnalyticsPage> createState() => _UsageAnalyticsPageState();
}

class _UsageAnalyticsPageState extends State<UsageAnalyticsPage> {
  int _rangeDays = 7;

  Future<void> _refresh() =>
      context.read<DashboardProvider>().refresh(widget.userId);

  @override
  Widget build(BuildContext context) {
    final pal = AppPageColors.of(context);
    final d = context.watch<DashboardProvider>();
    final today = dateOnly(DateTime.now());

    final points = List<_TrendPoint>.generate(_rangeDays, (i) {
      final day = today.subtract(Duration(days: _rangeDays - 1 - i));
      return _TrendPoint(day, d.storedDailyUsage[day] ?? 0);
    });

    final storedDays = points
        .where((point) => d.storedDailyUsage.containsKey(point.day))
        .length;
    final active = storedDays >= 2;
    final totalBytes = points.fold<int>(0, (sum, p) => sum + p.bytes);
    final maxBytes = points.fold<int>(
      0,
      (max, p) => p.bytes > max ? p.bytes : max,
    );
    final averageBytes = storedDays == 0 ? 0 : totalBytes ~/ storedDays;

    final todaySessionBytes = d.storedDailyUsage.containsKey(today)
        ? null
        : d.dailyUsage[today];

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
                        'Tren Pemakaian',
                        style: TextStyle(
                          color: pal.ink,
                          fontSize: _u(15),
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                      SizedBox(height: _u(3)),
                      Text(
                        'Analitik harian dari catatan pemakaian tersimpan. '
                        'Angka adalah estimasi perangkat, bukan catatan resmi operator.',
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
                            selected: _rangeDays == 7,
                            onTap: () => setState(() => _rangeDays = 7),
                          ),
                          SizedBox(width: _u(6)),
                          _RangeChip(
                            label: '30 hari',
                            selected: _rangeDays == 30,
                            onTap: () => setState(() => _rangeDays = 30),
                          ),
                          const Spacer(),
                          Text(
                            '$storedDays hari tercatat',
                            style: TextStyle(color: pal.muted, fontSize: _u(8)),
                          ),
                        ],
                      ),
                      SizedBox(height: _u(8)),
                      _StatusBanner(
                        active: active,
                        storedDays: storedDays,
                        rangeDays: _rangeDays,
                        todaySessionBytes: todaySessionBytes,
                      ),
                      SizedBox(height: _u(9)),
                      _TrendChartCard(
                        points: points,
                        storedDays: storedDays,
                        targetBytes: d.plan?.dailyTargetBytes,
                        hasSessionReading: todaySessionBytes != null,
                      ),
                      SizedBox(height: _u(9)),
                      Row(
                        children: [
                          Expanded(
                            child: _SummaryCard(
                              label: 'Total $_rangeDays hari',
                              value: _gb(totalBytes),
                            ),
                          ),
                          SizedBox(width: _u(7)),
                          Expanded(
                            child: _SummaryCard(
                              label: 'Rerata / hari',
                              value: _gb(averageBytes),
                            ),
                          ),
                          SizedBox(width: _u(7)),
                          Expanded(
                            child: _SummaryCard(
                              label: 'Tertinggi',
                              value: _gb(maxBytes),
                            ),
                          ),
                        ],
                      ),
                      SizedBox(height: _u(9)),
                      _SourceCard(
                        storedDays: storedDays,
                        rangeDays: _rangeDays,
                        hasPermission: d.hasPermission,
                        lastUpdatedAt: d.lastUpdatedAt,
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
                'Analitik Pemakaian',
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
    required this.active,
    required this.storedDays,
    required this.rangeDays,
    required this.todaySessionBytes,
  });

  final bool active;
  final int storedDays;
  final int rangeDays;
  final int? todaySessionBytes;

  @override
  Widget build(BuildContext context) {
    final pal = AppPageColors.of(context);
    final sessionNote = todaySessionBytes == null
        ? ''
        : ' Statistik perangkat hari ini (${_gb(todaySessionBytes!)}) belum '
              'tersimpan sebagai riwayat, jadi belum masuk grafik.';
    final message = active
        ? 'Grafik memakai $storedDays hari catatan pemakaian tersimpan dari '
              'repository.$sessionNote'
        : 'Analitik tren membutuhkan minimal 2 hari catatan pemakaian '
              'tersimpan (saat ini $storedDays hari dari $rangeDays hari). '
              'Catat pemakaian manual atau dari perangkat untuk mulai melihat '
              'tren.$sessionNote';

    return Container(
      width: double.infinity,
      padding: EdgeInsets.all(_u(9)),
      decoration: BoxDecoration(
        color: active ? pal.mint : pal.noticeBg,
        borderRadius: BorderRadius.circular(_u(9)),
        border: Border.all(color: active ? pal.line : pal.noticeBorder),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(
            active ? Icons.insights_rounded : Icons.hourglass_empty_rounded,
            size: _u(14),
            color: active ? pal.primary : pal.warning,
          ),
          SizedBox(width: _u(7)),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  active ? 'Data nyata' : 'Belum aktif',
                  style: TextStyle(
                    color: active ? pal.primary : pal.warningInk,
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

class _TrendChartCard extends StatelessWidget {
  const _TrendChartCard({
    required this.points,
    required this.storedDays,
    required this.targetBytes,
    required this.hasSessionReading,
  });

  final List<_TrendPoint> points;
  final int storedDays;
  final double? targetBytes;
  final bool hasSessionReading;

  @override
  Widget build(BuildContext context) {
    final pal = AppPageColors.of(context);
    final targetGb = targetBytes != null && targetBytes! > 0
        ? targetBytes! / kBytesPerGB
        : null;
    final maxGb = points.fold<double>(
      0,
      (max, p) => p.bytes / kBytesPerGB > max ? p.bytes / kBytesPerGB : max,
    );
    final topGb = targetGb != null && targetGb > maxGb ? targetGb : maxGb;
    final maxY = topGb <= 0 ? 1.0 : topGb * 1.2;
    final labelStep = (points.length / 6).ceil();

    return Container(
      width: double.infinity,
      padding: EdgeInsets.fromLTRB(_u(11), _u(11), _u(11), _u(9)),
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
                  'Pemakaian Harian',
                  style: TextStyle(
                    color: pal.ink,
                    fontSize: _u(10),
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
              if (targetGb != null)
                Text(
                  '- - - Target ${_gbShort(targetBytes!)}',
                  style: TextStyle(color: pal.muted, fontSize: _u(7)),
                ),
            ],
          ),
          SizedBox(height: _u(2)),
          Text(
            'Sumber: catatan pemakaian tersimpan',
            style: TextStyle(color: pal.muted, fontSize: _u(7.5)),
          ),
          SizedBox(height: _u(10)),
          if (storedDays == 0)
            SizedBox(
              height: _u(130),
              child: Center(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(
                      Icons.show_chart_rounded,
                      size: _u(30),
                      color: pal.muted,
                    ),
                    SizedBox(height: _u(6)),
                    Text(
                      hasSessionReading
                          ? 'Belum ada catatan tersimpan untuk digambar.'
                          : 'Belum ada pemakaian yang dapat digambar.',
                      textAlign: TextAlign.center,
                      style: TextStyle(color: pal.muted, fontSize: _u(8)),
                    ),
                  ],
                ),
              ),
            )
          else
            SizedBox(
              height: _u(150),
              child: LineChart(
                LineChartData(
                  minX: 0,
                  maxX: (points.length - 1).toDouble(),
                  minY: 0,
                  maxY: maxY,
                  gridData: FlGridData(
                    show: true,
                    drawVerticalLine: false,
                    horizontalInterval: maxY / 2,
                    getDrawingHorizontalLine: (_) =>
                        FlLine(color: pal.line, strokeWidth: 1),
                  ),
                  borderData: FlBorderData(show: false),
                  titlesData: FlTitlesData(
                    topTitles: const AxisTitles(
                      sideTitles: SideTitles(showTitles: false),
                    ),
                    rightTitles: const AxisTitles(
                      sideTitles: SideTitles(showTitles: false),
                    ),
                    leftTitles: AxisTitles(
                      sideTitles: SideTitles(
                        showTitles: true,
                        reservedSize: _u(34),
                        interval: maxY / 2,
                        getTitlesWidget: (value, meta) => Text(
                          _gbShort((value * kBytesPerGB).round()),
                          style: TextStyle(color: pal.muted, fontSize: _u(6.5)),
                        ),
                      ),
                    ),
                    bottomTitles: AxisTitles(
                      sideTitles: SideTitles(
                        showTitles: true,
                        reservedSize: _u(18),
                        interval: 1,
                        getTitlesWidget: (value, meta) {
                          final i = value.round();
                          if (i < 0 || i >= points.length) {
                            return const SizedBox.shrink();
                          }
                          if (i % labelStep != 0 && i != points.length - 1) {
                            return const SizedBox.shrink();
                          }
                          final day = points[i].day;
                          return Padding(
                            padding: EdgeInsets.only(top: _u(4)),
                            child: Text(
                              points.length > 7
                                  ? _shortDate(day)
                                  : _hari[day.weekday - 1],
                              style: TextStyle(
                                color: i == points.length - 1
                                    ? pal.ink
                                    : pal.muted,
                                fontSize: _u(6.5),
                                fontWeight: i == points.length - 1
                                    ? FontWeight.w800
                                    : FontWeight.normal,
                              ),
                            ),
                          );
                        },
                      ),
                    ),
                  ),
                  lineTouchData: LineTouchData(
                    touchTooltipData: LineTouchTooltipData(
                      getTooltipColor: (_) => pal.ink,
                      getTooltipItems: (spots) => [
                        for (final spot in spots)
                          LineTooltipItem(
                            '${_longDate(points[spot.x.round()].day)}\n'
                            '${_gb(points[spot.x.round()].bytes)}',
                            TextStyle(
                              color: pal.surface,
                              fontSize: 11,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                      ],
                    ),
                  ),
                  lineBarsData: [
                    LineChartBarData(
                      spots: [
                        for (var i = 0; i < points.length; i++)
                          FlSpot(i.toDouble(), points[i].bytes / kBytesPerGB),
                      ],
                      isCurved: false,
                      barWidth: 2.4,
                      color: pal.primary,
                      dotData: FlDotData(
                        show: true,
                        getDotPainter: (spot, percent, bar, index) =>
                            FlDotCirclePainter(
                              radius: 2.4,
                              color: pal.primaryDeep,
                              strokeWidth: 1.4,
                              strokeColor: pal.surface,
                            ),
                      ),
                      belowBarData: BarAreaData(
                        show: true,
                        gradient: LinearGradient(
                          begin: Alignment.topCenter,
                          end: Alignment.bottomCenter,
                          colors: [
                            pal.barBright.withValues(alpha: .35),
                            pal.mint.withValues(alpha: .05),
                          ],
                        ),
                      ),
                    ),
                  ],
                  extraLinesData: targetGb == null
                      ? const ExtraLinesData()
                      : ExtraLinesData(
                          horizontalLines: [
                            HorizontalLine(
                              y: targetGb,
                              color: pal.muted,
                              strokeWidth: 1,
                              dashArray: const [5, 4],
                              label: HorizontalLineLabel(
                                show: true,
                                alignment: Alignment.topRight,
                                padding: EdgeInsets.only(right: _u(2)),
                                style: TextStyle(
                                  color: pal.muted,
                                  fontSize: _u(6.5),
                                ),
                                labelResolver: (_) => 'Target',
                              ),
                            ),
                          ],
                        ),
                ),
              ),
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
    required this.storedDays,
    required this.rangeDays,
    required this.hasPermission,
    required this.lastUpdatedAt,
  });

  final int storedDays;
  final int rangeDays;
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
            'Sumber Data',
            style: TextStyle(
              color: pal.ink,
              fontSize: _u(10),
              fontWeight: FontWeight.w700,
            ),
          ),
          SizedBox(height: _u(6)),
          _InfoRow(
            label: 'Catatan pada periode',
            value: '$storedDays dari $rangeDays hari',
          ),
          const _InfoRow(label: 'Sumber', value: 'usage_records (repository)'),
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
