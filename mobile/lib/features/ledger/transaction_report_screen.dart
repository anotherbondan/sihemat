import 'package:flutter/material.dart';
import '../../ui/panels.dart';
import '../../ui/theme.dart';
import 'display_time.dart';
import 'ledger_repository.dart';

class TransactionReportScreen extends StatefulWidget {
  const TransactionReportScreen({super.key, required this.repository});
  final LedgerRepository repository;

  @override
  State<TransactionReportScreen> createState() =>
      _TransactionReportScreenState();
}

class _TransactionReportScreenState extends State<TransactionReportScreen> {
  Map<String, dynamic>? report;
  String? month, error;
  bool loading = true;

  @override
  void initState() {
    super.initState();
    load();
  }

  Future<void> load([String? selected]) async {
    setState(() {
      loading = true;
      report = null;
      error = null;
      month = selected;
    });
    try {
      final result = await widget.repository.read(
        selected == null
            ? 'transaction-report'
            : 'transaction-report?month=$selected',
      );
      if (mounted) setState(() => report = result);
    } catch (_) {
      if (mounted) {
        setState(() => error = 'Laporan belum tersedia. Coba muat ulang.');
      }
    } finally {
      if (mounted) setState(() => loading = false);
    }
  }

  String shift(String day, int step) {
    final date = DateTime.parse(day);
    final next = DateTime(date.year, date.month + step);
    return '${next.year.toString().padLeft(4, '0')}-${next.month.toString().padLeft(2, '0')}-01';
  }

  @override
  Widget build(BuildContext context) {
    final data = report;
    final summary = data?['summary'] as Map<String, dynamic>?;
    final selected = summary?['period_start'] as String?;
    final zone = summary?['timezone'] as String? ?? 'UTC';
    return ListView(
      key: const Key('transaction-report-page'),
      padding: const EdgeInsets.fromLTRB(24, 20, 24, 24),
      children: [
        if (loading) const UiSkeleton(),
        if (error != null) ...[
          Text(error!),
          TextButton.icon(
            onPressed: () => load(month),
            icon: const Icon(Icons.refresh),
            label: const Text('Coba lagi'),
          ),
        ],
        if (summary != null) ...[
          Row(
            children: [
              IconButton(
                tooltip: 'Bulan sebelumnya',
                onPressed: selected == data!['earliest_month']
                    ? null
                    : () => load(shift(selected!, -1)),
                icon: const Icon(Icons.chevron_left),
              ),
              Expanded(
                child: Text(
                  _monthTitle(selected!),
                  textAlign: TextAlign.center,
                  style: Theme.of(context).textTheme.titleMedium,
                ),
              ),
              IconButton(
                tooltip: 'Bulan berikutnya',
                onPressed: selected == data['latest_month']
                    ? null
                    : () => load(shift(selected, 1)),
                icon: const Icon(Icons.chevron_right),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Container(
            padding: const EdgeInsets.all(24),
            decoration: BoxDecoration(
              gradient: hebatHeaderGradient,
              borderRadius: BorderRadius.circular(20),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Row(
                  children: [
                    Icon(
                      Icons.account_balance_wallet_outlined,
                      color: Colors.white,
                      size: 20,
                    ),
                    SizedBox(width: 8),
                    Text(
                      'Saldo akhir periode',
                      style: TextStyle(color: Colors.white),
                    ),
                  ],
                ),
                const SizedBox(height: 14),
                Text(
                  formatIdr(summary['period_closing_balance'] as String),
                  key: const Key('report-closing-balance'),
                  style: Theme.of(context).textTheme.headlineSmall?.copyWith(
                    color: Colors.white,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                const SizedBox(height: 12),
                Text(
                  '${formatLedgerDay(selected)} – ${formatLedgerDay(summary['period_end'] as String)}',
                  style: const TextStyle(color: Color(0xFFF5E8EB)),
                ),
                const SizedBox(height: 6),
                const Text(
                  'Berdasarkan transaksi yang sudah dicatat',
                  style: TextStyle(color: Color(0xFFF5E8EB), fontSize: 12),
                ),
              ],
            ),
          ),
          const SizedBox(height: 24),
          UiPanel(
            title: 'Arus kas bulanan',
            children: [
              const Wrap(
                spacing: 16,
                runSpacing: 6,
                children: [
                  _Legend(color: hebatPrimary, label: 'Pemasukan'),
                  _Legend(color: Color(0xFFC27C8D), label: 'Pengeluaran'),
                ],
              ),
              ReportCashflowChart(
                months: (data['months'] as List).cast<Map<String, dynamic>>(),
                onSelected: load,
              ),
              const Text(
                'Sentuh bulan untuk melihat laporannya.',
                style: TextStyle(fontSize: 12),
              ),
              if ((data['months'] as List).any((m) => m['income'] == null))
                const Text(
                  '— Belum ada catatan sebelum saldo awal.',
                  style: TextStyle(fontSize: 12),
                ),
            ],
          ),
          Wrap(
            spacing: 24,
            runSpacing: 16,
            children: [
              _Total(
                label: 'Pemasukan',
                value: summary['income'] as String,
                color: hebatPrimary,
              ),
              _Total(
                label: 'Pengeluaran',
                value: summary['expense'] as String,
                color: const Color(0xFFA04E64),
              ),
            ],
          ),
          if (summary['partial_coverage'] == true) ...[
            const SizedBox(height: 16),
            Text(
              'Catatan belum mencakup sebulan penuh. Data mulai ${formatLedgerTime(summary['coverage_start'] as String, zone)}.',
            ),
          ],
          const SizedBox(height: 28),
          Text(
            'Transaksi bulan ini',
            style: Theme.of(
              context,
            ).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w600),
          ),
          const SizedBox(height: 8),
          if ((data['items'] as List).isEmpty)
            const Padding(
              padding: EdgeInsets.symmetric(vertical: 20),
              child: Text('Belum ada transaksi pada bulan ini.'),
            ),
          for (final item in data['items'] as List)
            _ReportTransaction(
              item: item as Map<String, dynamic>,
              timezone: zone,
            ),
          if (data['has_more'] == true)
            const Text(
              'Menampilkan 20 transaksi terbaru bulan ini. Transaksi lainnya tersedia di daftar Transaksi.',
            ),
          const SizedBox(height: 16),
          Text(
            'Diperbarui ${formatLedgerTime(summary['as_of'] as String, zone, time: true)} · $zone',
            style: Theme.of(context).textTheme.bodySmall,
          ),
          TextButton.icon(
            onPressed: () => load(selected),
            icon: const Icon(Icons.refresh),
            label: const Text('Muat ulang laporan'),
          ),
        ],
      ],
    );
  }
}

String _monthTitle(String on) =>
    formatLedgerDay(on).replaceFirst(RegExp(r'^1 '), '');

class _Legend extends StatelessWidget {
  const _Legend({required this.color, required this.label});
  final Color color;
  final String label;
  @override
  Widget build(BuildContext context) => Row(
    mainAxisSize: MainAxisSize.min,
    children: [
      Container(
        width: 8,
        height: 8,
        decoration: BoxDecoration(color: color, shape: BoxShape.circle),
      ),
      const SizedBox(width: 6),
      Text(label, style: Theme.of(context).textTheme.bodySmall),
    ],
  );
}

class _Total extends StatelessWidget {
  const _Total({required this.label, required this.value, required this.color});
  final String label, value;
  final Color color;
  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Text(label, style: Theme.of(context).textTheme.bodySmall),
      const SizedBox(height: 6),
      Text(
        formatIdr(value),
        style: Theme.of(context).textTheme.titleMedium?.copyWith(
          color: color,
          fontWeight: FontWeight.w600,
        ),
      ),
    ],
  );
}

/// Exact server totals are normalized only for pixel heights, never summed here.
class ReportCashflowChart extends StatelessWidget {
  const ReportCashflowChart({
    super.key,
    required this.months,
    required this.onSelected,
  });
  final List<Map<String, dynamic>> months;
  final ValueChanged<String> onSelected;
  @override
  Widget build(BuildContext context) {
    BigInt cents(dynamic value) => value == null
        ? BigInt.zero
        : BigInt.parse((value as String).replaceFirst('.', ''));
    var max = BigInt.one;
    for (final month in months) {
      for (final key in ['income', 'expense']) {
        final value = cents(month[key]);
        if (value > max) max = value;
      }
    }
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        for (final month in months)
          Expanded(
            child: Semantics(
              label:
                  '${_monthTitle(month['month'] as String)}. ${month['income'] == null ? 'Belum ada catatan' : 'Pemasukan ${formatIdr(month['income'] as String)}, pengeluaran ${formatIdr(month['expense'] as String)}'}',
              child: InkWell(
                onTap: month['income'] == null
                    ? null
                    : () => onSelected(month['month'] as String),
                borderRadius: BorderRadius.circular(8),
                child: Padding(
                  padding: const EdgeInsets.symmetric(vertical: 12),
                  child: Column(
                    children: [
                      SizedBox(
                        height: 72,
                        child: Align(
                          alignment: Alignment.bottomCenter,
                          child: Container(
                            width: 9,
                            height:
                                cents(month['income']).toDouble() /
                                max.toDouble() *
                                70,
                            decoration: const BoxDecoration(
                              color: hebatPrimary,
                              borderRadius: BorderRadius.vertical(
                                top: Radius.circular(5),
                              ),
                            ),
                          ),
                        ),
                      ),
                      Container(height: 1, color: hebatBorder),
                      SizedBox(
                        height: 72,
                        child: Align(
                          alignment: Alignment.topCenter,
                          child: Container(
                            width: 9,
                            height:
                                cents(month['expense']).toDouble() /
                                max.toDouble() *
                                70,
                            decoration: const BoxDecoration(
                              color: Color(0xFFC27C8D),
                              borderRadius: BorderRadius.vertical(
                                bottom: Radius.circular(5),
                              ),
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(height: 8),
                      Text(
                        month['income'] == null
                            ? '—'
                            : _monthTitle(
                                month['month'] as String,
                              ).split(' ').first,
                        style: Theme.of(context).textTheme.labelSmall,
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
      ],
    );
  }
}

class _ReportTransaction extends StatelessWidget {
  const _ReportTransaction({required this.item, required this.timezone});
  final Map<String, dynamic> item;
  final String timezone;
  @override
  Widget build(BuildContext context) {
    final income = item['kind'] == 'income';
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 12),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            padding: const EdgeInsets.all(10),
            decoration: BoxDecoration(
              color: income ? hebatPrimary : hebatAccent,
              borderRadius: BorderRadius.circular(12),
            ),
            child: Icon(
              income ? Icons.south_west_rounded : Icons.north_east_rounded,
              color: income ? Colors.white : hebatPrimary,
              size: 20,
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  item['note'] as String? ??
                      item['category'] as String? ??
                      (income ? 'Pemasukan' : 'Pengeluaran'),
                  style: const TextStyle(fontWeight: FontWeight.w500),
                ),
                const SizedBox(height: 4),
                Text(
                  formatLedgerTime(item['occurred_at'] as String, timezone),
                  style: Theme.of(context).textTheme.bodySmall,
                ),
                const SizedBox(height: 6),
                Text(
                  '${income ? '+' : '−'}${formatIdr(item['amount'] as String)}',
                  style: TextStyle(
                    color: income ? hebatPrimary : const Color(0xFFA04E64),
                    fontWeight: FontWeight.w600,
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
