import '../../ui/interaction.dart';
import 'dart:math' as math;
import 'package:flutter/material.dart';
import '../ledger/display_time.dart';
import 'projection_chart.dart';
import '../../ui/theme.dart';

String projectionPeriod(String start, String end) {
  if (start.substring(0, 7) == end.substring(0, 7)) {
    return '${int.parse(start.substring(8))}–${formatLedgerDay(end)}';
  }
  return '${formatLedgerDay(start)} – ${formatLedgerDay(end)}';
}

String shortProjectionDay(String value) =>
    formatLedgerDay(value).replaceFirst(RegExp(r' \d{4}$'), '');
String readableAssumption(String value) =>
    const {
      'Data contoh untuk pratinjau tampilan, bukan proyeksi akun.':
          'Ini data contoh untuk pratinjau, bukan proyeksi akun Anda.',
      'Granularitas net harian; bukan jaminan saldo intraday.':
          'Angka dihitung bersih per hari, bukan jaminan saldo di tengah hari.',
      'Hanya jadwal terkonfirmasi; realisasi mengurangi sisa rencana.':
          'Hanya jadwal terkonfirmasi. Yang sudah terealisasi mengurangi sisa rencana.',
      'Jika data belum lengkap, angka future bersyarat.':
          'Jika data belum lengkap, angka ke depan bersifat bersyarat.',
    }[value] ??
    value;

class ProjectionStatus extends StatelessWidget {
  const ProjectionStatus({super.key, required this.data});
  final Map<String, dynamic> data;
  @override
  Widget build(BuildContext context) {
    final complete = data['status'] == 'complete';
    final risk = data['forecast_below_safe'];
    return Container(
      margin: const EdgeInsets.only(top: 12, bottom: 16),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: complete && risk == true ? const Color(0xFFFCEAEC) : hebatSoft,
        borderRadius: BorderRadius.circular(14),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(
            complete && risk == false
                ? Icons.check_circle_outline
                : Icons.info_outline,
            color: hebatPrimary,
            size: 22,
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  complete ? 'Jadwal terkonfirmasi' : 'Data perlu ditinjau',
                  style: const TextStyle(fontWeight: FontWeight.w600),
                ),
                const SizedBox(height: 3),
                Text(
                  projectionPeriod(
                    data['starts_on'] as String,
                    data['ends_on'] as String,
                  ),
                ),
                const SizedBox(height: 3),
                Text(
                  !complete || risk == null
                      ? 'Status batas aman belum dapat disimpulkan'
                      : risk == true
                      ? 'Ada hari di bawah batas aman'
                      : 'Tidak ada hari di bawah batas aman',
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class ProjectionDetails extends StatefulWidget {
  const ProjectionDetails({
    super.key,
    required this.data,
    required this.onReview,
    this.fullWidth = false,
  });
  final Map<String, dynamic> data;
  final bool fullWidth;
  final ValueChanged<Map<String, dynamic>>? onReview;
  @override
  State<ProjectionDetails> createState() => _ProjectionDetailsState();
}

class _ProjectionDetailsState extends State<ProjectionDetails> {
  int visible = 30;
  Widget fact(String name, String value) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 10),
    child: LayoutBuilder(
      builder: (context, c) {
        final valueStyle = Theme.of(context).textTheme.bodyMedium!.copyWith(
          fontWeight: FontWeight.w600,
          fontFeatures: stableDigits,
        );
        final measure = TextPainter(
          text: TextSpan(text: value, style: valueStyle),
          textDirection: Directionality.of(context),
          textScaler: MediaQuery.textScalerOf(context),
        )..layout();
        final valueWidth = math.min(c.maxWidth * 0.7, measure.width + 2);
        final label = Text(
          name,
          style: const TextStyle(color: Color(0xFF786B70)),
        );
        final amount = Text(value, textAlign: TextAlign.end, style: valueStyle);
        return Semantics(
          label: '$name: $value',
          child: ExcludeSemantics(
            child: MediaQuery.textScalerOf(context).scale(14) > 21
                ? Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      label,
                      const SizedBox(height: 4),
                      Text(value, style: valueStyle),
                    ],
                  )
                : Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Expanded(child: label),
                      const SizedBox(width: 12),
                      SizedBox(width: valueWidth, child: amount),
                    ],
                  ),
          ),
        );
      },
    ),
  );
  @override
  Widget build(BuildContext context) {
    final p = widget.data;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: insetPageChildren(
        [
          ExpansionTile(
            key: const PageStorageKey('projection-details'),
            tilePadding: EdgeInsets.zero,
            childrenPadding: const EdgeInsets.only(bottom: 16),
            shape: const Border(top: BorderSide(color: hebatBorder)),
            collapsedShape: const Border(top: BorderSide(color: hebatBorder)),
            title: const Text(
              'Dasar perhitungan',
              style: TextStyle(fontSize: 16, fontWeight: FontWeight.w600),
            ),
            expandedCrossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const SizedBox(height: 8),
              for (final issue in p['issues'] as List? ?? const [])
                Padding(
                  padding: const EdgeInsets.only(bottom: 8),
                  child: Text(
                    const {
                          'income_coverage_missing':
                              'Kelengkapan pemasukan belum mencakup periode ini.',
                          'expense_coverage_missing':
                              'Kelengkapan pengeluaran belum mencakup periode ini.',
                          'unresolved_due_occurrences':
                              'Ada jadwal jatuh tempo yang perlu ditinjau.',
                        }[issue] ??
                        issue
                            .toString()
                            .replaceFirst(
                              'income_unknown:',
                              'Pemasukan belum diketahui: ',
                            )
                            .replaceFirst(
                              'expense_unknown:',
                              'Pengeluaran belum diketahui: ',
                            ),
                  ),
                ),
              fact('Saldo acuan', chartMoney(p['recorded_balance'] as String)),
              fact('Saldo akhir', chartMoney(p['ending_balance'] as String)),
              fact(
                'Saldo terendah',
                chartMoney(p['minimum_balance'] as String),
              ),
              fact(
                'Hari pertama di bawah batas',
                p['forecast_below_safe'] == null
                    ? 'Belum dapat disimpulkan'
                    : p['first_below_safe'] == null
                    ? 'Tidak ada'
                    : formatLedgerDay(p['first_below_safe'] as String),
              ),
              fact(
                'Diperbarui',
                formatLedgerTime(
                  p['as_of'] as String?,
                  p['timezone'] as String? ?? 'UTC',
                  time: true,
                ),
              ),
              const SizedBox(height: 22),
              const Text(
                'Asumsi',
                style: TextStyle(fontWeight: FontWeight.w600),
              ),
              const SizedBox(height: 8),
              for (final a in p['assumptions'] as List)
                Padding(
                  padding: const EdgeInsets.only(bottom: 10),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text('•  '),
                      Expanded(
                        child: Text(
                          readableAssumption(a as String),
                          style: const TextStyle(
                            color: Color(0xFF58494E),
                            height: 1.5,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              if ((p['unresolved'] as List).isNotEmpty) ...[
                const Text(
                  'Jadwal hari ini atau yang sudah lewat belum masuk grafik. Tinjau realisasi atau ubah jatuh temponya agar perkiraan tidak menyesatkan.',
                ),
                for (final raw in p['unresolved'] as List)
                  ListTile(
                    contentPadding: EdgeInsets.zero,
                    title: Text(
                      displayValue(
                        raw['source'] as String?,
                        fallback: 'Jadwal belum selesai',
                      ),
                    ),
                    subtitle: Text(
                      '${formatLedgerDay(raw['due_on'] as String)} · sisa ${chartMoney(raw['remaining'] as String)}',
                      style: DefaultTextStyle.of(
                        context,
                      ).style.copyWith(fontFeatures: stableDigits),
                    ),
                    trailing: TextButton(
                      onPressed: widget.onReview == null
                          ? null
                          : () => widget.onReview!(raw as Map<String, dynamic>),
                      child: const Text('Tinjau occurrence jatuh tempo'),
                    ),
                  ),
              ],
              const SizedBox(height: 16),
              const Text(
                'Sisa rencana jadwal',
                style: TextStyle(fontWeight: FontWeight.w600),
              ),
              const SizedBox(height: 8),
              for (final raw in p['occurrences'] as List)
                Container(
                  padding: const EdgeInsets.symmetric(vertical: 12),
                  decoration: const BoxDecoration(
                    border: Border(top: BorderSide(color: hebatBorder)),
                  ),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              displayValue(
                                raw['source'] as String?,
                                fallback: 'Jadwal',
                              ),
                            ),
                            Text(
                              shortProjectionDay(raw['due_on'] as String),
                              style: const TextStyle(
                                color: Color(0xFF786B70),
                                fontSize: 12,
                              ),
                            ),
                            if (raw['uncertainty'] != null)
                              Text(
                                displayValue(raw['uncertainty'] as String?),
                                style: const TextStyle(fontSize: 12),
                              ),
                          ],
                        ),
                      ),
                      const SizedBox(width: 12),
                      Flexible(
                        fit: FlexFit.tight,
                        child: Text(
                          '${raw['kind'] == 'income' ? '+' : '−'}${chartMoney(raw['remaining'] as String)}',
                          textAlign: TextAlign.end,
                          style: const TextStyle(
                            fontFeatures: stableDigits,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
            ],
          ),
          const SizedBox(height: 16),
          ExpansionTile(
            key: const PageStorageKey('projection-daily-table'),
            title: const Text(
              'Rincian tanggal',
              style: TextStyle(fontSize: 16, fontWeight: FontWeight.w600),
            ),
            tilePadding: widget.fullWidth
                ? const EdgeInsets.symmetric(horizontal: 24)
                : EdgeInsets.zero,
            shape: const Border(),
            collapsedShape: const Border(),
            expandedCrossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Padding(
                padding: EdgeInsets.symmetric(
                  horizontal: widget.fullWidth ? 24 : 0,
                ),
                child: const Text(
                  'Dalam rupiah',
                  style: TextStyle(fontSize: 12, color: Color(0xFF786B70)),
                ),
              ),

              const SizedBox(height: 10),
              _DailyTable(
                inset: widget.fullWidth ? 24 : 0,
                days: (p['timeline'] as List)
                    .take(visible)
                    .cast<Map<String, dynamic>>()
                    .toList(),
              ),
              if ((p['timeline'] as List).length > visible)
                TextButton(
                  onPressed: () => setState(() => visible += 30),
                  child: const Text('30 tanggal berikutnya'),
                ),
            ],
          ),
        ],
        horizontal: widget.fullWidth ? 24 : 0,
        fullWidth: (child) =>
            child.key == const PageStorageKey('projection-daily-table'),
      ),
    );
  }
}

class _DailyTable extends StatelessWidget {
  const _DailyTable({required this.days, required this.inset});
  final double inset;
  final List<Map<String, dynamic>> days;
  @override
  Widget build(BuildContext context) {
    String number(String value, {bool dash = false}) => dash && value == '0.00'
        ? '–'
        : chartMoney(value).replaceFirst('Rp', '');
    final rows = <List<String>>[
      ['Tanggal', 'Masuk', 'Keluar', 'Saldo'],
      for (final d in days)
        [
          shortProjectionDay(d['on'] as String),
          number(d['income'] as String, dash: true),
          number(d['expense'] as String, dash: true),
          number(d['balance'] as String),
        ],
    ];
    final style = Theme.of(
      context,
    ).textTheme.bodySmall!.copyWith(fontSize: 12, fontFeatures: stableDigits);
    final widths = List<double>.generate(
      4,
      (i) => rows
          .map((r) {
            final t = TextPainter(
              text: TextSpan(
                text: r[i],
                style: style.copyWith(fontWeight: FontWeight.w600),
              ),
              textDirection: Directionality.of(context),
              textScaler: MediaQuery.textScalerOf(context),
            )..layout();
            return t.width + 10;
          })
          .reduce(math.max),
    );
    return LayoutBuilder(
      builder: (context, c) => HorizontalFade(
        child: SingleChildScrollView(
          key: const PageStorageKey('projection-daily-scroll'),
          scrollDirection: Axis.horizontal,
          padding: EdgeInsets.symmetric(horizontal: inset),
          child: SizedBox(
            width: math.max(
              c.maxWidth - inset * 2,
              widths.reduce((a, b) => a + b),
            ),
            child: Table(
              columnWidths: {
                for (var i = 0; i < 4; i++) i: FlexColumnWidth(widths[i]),
              },
              children: [
                for (var row = 0; row < rows.length; row++)
                  TableRow(
                    decoration: const BoxDecoration(
                      border: Border(bottom: BorderSide(color: hebatBorder)),
                    ),
                    children: [
                      for (var col = 0; col < 4; col++)
                        Padding(
                          padding: const EdgeInsets.symmetric(vertical: 11),
                          child: Text(
                            rows[row][col],
                            textAlign: col == 0
                                ? TextAlign.start
                                : TextAlign.end,
                            style: style.copyWith(
                              fontFeatures: stableDigits,
                              color: row == 0
                                  ? const Color(0xFF786B70)
                                  : hebatInk,
                              fontWeight:
                                  row == 0 || row == rows.length - 1 && col == 3
                                  ? FontWeight.w600
                                  : FontWeight.w400,
                            ),
                          ),
                        ),
                    ],
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
