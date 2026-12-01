import 'package:flutter/material.dart';
import '../../ui/theme.dart';
import 'display_time.dart';
import 'transaction_report_screen.dart' show reportMoney;

/// Presentation only: totals, categories and the selected-month items all come
/// from one backend report at the parent's confirmed financial revision.
class MonthlyTransactionsView extends StatelessWidget {
  const MonthlyTransactionsView({
    super.key,
    required this.report,
    required this.selectMonth,
    required this.transaction,
    required this.allTransactions,
    required this.fullReport,
    this.enabled = true,
  });
  final Map<String, dynamic> report;
  final ValueChanged<String> selectMonth;
  final Widget Function(Map<String, dynamic>) transaction;
  final VoidCallback allTransactions, fullReport;
  final bool enabled;

  String shift(String value, int step) {
    final date = DateTime.parse(value);
    final next = DateTime(date.year, date.month + step);
    return '${next.year.toString().padLeft(4, '0')}-${next.month.toString().padLeft(2, '0')}-01';
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final summary = report['summary'] as Map<String, dynamic>;
    final month = summary['period_start'] as String;
    final zone = summary['timezone'] as String;
    final rows = (report['items'] as List).cast<Map<String, dynamic>>();
    final categories = (summary['categories'] as List)
        .cast<Map<String, dynamic>>()
        .where((c) => c['expense'] != '0.00')
        .toList();
    final net = report['net_cashflow'] as String;
    final signedNet =
        '${net.startsWith('-') || net == '0.00' ? '' : '+'}${reportMoney(net)}';
    Widget total(
      String label,
      String value, {
      Color? color,
      bool strong = false,
      bool dense = false,
      Key? key,
    }) => Padding(
      padding: const EdgeInsets.symmetric(vertical: 15),
      child: LayoutBuilder(
        builder: (context, constraints) {
          final title = Text(
            label,
            style: theme.textTheme.bodyMedium?.copyWith(
              color: strong
                  ? theme.colorScheme.onSurface
                  : theme.colorScheme.onSurfaceVariant,
              fontWeight: strong ? FontWeight.w600 : FontWeight.w400,
            ),
          );
          final amount = Text(
            value,
            key: key,
            style:
                (dense ? theme.textTheme.bodyLarge : theme.textTheme.titleLarge)
                    ?.copyWith(
                      color: color,
                      fontWeight: strong ? FontWeight.w600 : FontWeight.w500,
                    ),
          );
          if (constraints.maxWidth < 290 ||
              MediaQuery.textScalerOf(context).scale(14) > 19 ||
              value.length > 20) {
            return Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [title, const SizedBox(height: 6), amount],
            );
          }
          return Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Flexible(child: title),
              const SizedBox(width: 16),
              amount,
            ],
          );
        },
      ),
    );
    return Column(
      key: const Key('monthly-transactions-page'),
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text('Periode catatan', style: theme.textTheme.bodySmall),
        const SizedBox(height: 6),
        Row(
          children: [
            IconButton(
              tooltip: 'Bulan sebelumnya',
              onPressed: enabled && month != report['earliest_month']
                  ? () => selectMonth(shift(month, -1))
                  : null,
              icon: const Icon(Icons.chevron_left),
            ),
            Expanded(
              child: Text(
                formatLedgerDay(month).replaceFirst(RegExp(r'^1 '), ''),
                textAlign: TextAlign.center,
                style: theme.textTheme.titleMedium,
              ),
            ),
            IconButton(
              tooltip: month == report['latest_month']
                  ? 'Sudah bulan terbaru'
                  : 'Bulan berikutnya',
              onPressed: enabled && month != report['latest_month']
                  ? () => selectMonth(shift(month, 1))
                  : null,
              icon: const Icon(Icons.chevron_right),
            ),
          ],
        ),
        const SizedBox(height: 22),
        Text(
          'Arus kas tercatat',
          style: theme.textTheme.headlineSmall?.copyWith(
            fontWeight: FontWeight.w600,
          ),
        ),
        const SizedBox(height: 8),
        Text(
          '${formatLedgerDay(month)} – ${formatLedgerDay(summary['period_end'] as String)}',
          style: theme.textTheme.bodySmall,
        ),
        if (report['is_example'] == true)
          const Align(
            alignment: Alignment.centerLeft,
            child: Chip(label: Text('Contoh data')),
          ),
        const SizedBox(height: 18),
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 4),
          decoration: BoxDecoration(
            color: hebatSoft,
            borderRadius: BorderRadius.circular(20),
            border: Border.all(color: hebatBorder),
          ),
          child: Column(
            children: [
              total(
                'Pemasukan',
                reportMoney(summary['income'] as String),
                color: const Color(0xFF21634B),
              ),
              const Divider(height: 1),
              total(
                'Pengeluaran',
                reportMoney(summary['expense'] as String),
                color: hebatPrimary,
              ),
              const Divider(height: 1),
              total(
                'Selisih arus kas',
                signedNet,
                color: hebatPrimary,
                strong: true,
                key: const Key('monthly-net-cashflow'),
              ),
            ],
          ),
        ),
        const SizedBox(height: 12),
        if (summary['partial_coverage'] == true)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 12),
            child: Text(
              'Catatan belum mencakup sebulan penuh. Data mulai ${formatLedgerTime(summary['coverage_start'] as String, zone)}.',
              style: theme.textTheme.bodySmall,
            ),
          ),
        if (!ledgerZoneSupported(zone))
          Text('Waktu ditampilkan dalam UTC. Zona akun: $zone.'),
        ExpansionTile(
          key: PageStorageKey('monthly-categories-$month'),
          title: const Text('Rincian kategori pengeluaran'),
          tilePadding: EdgeInsets.zero,
          expandedCrossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (categories.isEmpty)
              const Padding(
                padding: EdgeInsets.only(bottom: 12),
                child: Text('Belum ada pengeluaran tercatat.'),
              ),
            for (final category in categories)
              total(
                category['category'] as String? ?? 'Tanpa kategori',
                reportMoney(category['expense'] as String),
                dense: true,
              ),
          ],
        ),
        const SizedBox(height: 18),
        Wrap(
          alignment: WrapAlignment.spaceBetween,
          crossAxisAlignment: WrapCrossAlignment.center,
          spacing: 12,
          children: [
            Text(
              'Catatan transaksi',
              style: theme.textTheme.titleMedium?.copyWith(
                fontWeight: FontWeight.w600,
              ),
            ),
            TextButton(
              onPressed: enabled ? allTransactions : null,
              child: const Text('Semua transaksi'),
            ),
          ],
        ),
        if (rows.isEmpty)
          const Padding(
            padding: EdgeInsets.symmetric(vertical: 24),
            child: Text('Belum ada transaksi pada bulan ini.'),
          ),
        for (final item in rows) transaction(item),
        if (report['has_more'] == true)
          const Padding(
            padding: EdgeInsets.only(top: 12),
            child: Text(
              'Menampilkan 20 transaksi terbaru bulan ini. Buka Semua transaksi untuk catatan lainnya.',
            ),
          ),
        const SizedBox(height: 20),
        Text(
          'Diperbarui ${formatLedgerTime(summary['as_of'] as String, zone, time: true)}',
          style: theme.textTheme.bodySmall,
        ),
        TextButton.icon(
          onPressed: enabled ? fullReport : null,
          icon: const Icon(Icons.bar_chart_outlined),
          label: const Text('Laporan transaksi'),
        ),
      ],
    );
  }
}
