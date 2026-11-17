import '../../ui/interaction.dart';
import 'package:flutter/material.dart';
import '../../ui/panels.dart';
import '../../ui/theme.dart';
import 'display_time.dart';
import 'ledger_repository.dart';

const reportExpenseText = Color(0xFF615B56);
const reportExpenseBar = Color(0xFFC27C8D);
String reportMoney(String value) =>
    formatIdr(value).replaceFirst(RegExp(r',00$'), '');
String _signed(String value) =>
    '${value.startsWith('-') || value == '0.00' ? '' : '+'}${reportMoney(value)}';
String _monthTitle(String on) =>
    formatLedgerDay(on).replaceFirst(RegExp(r'^1 '), '');
TextStyle? _heading(BuildContext context) => Theme.of(
  context,
).textTheme.bodyMedium?.copyWith(fontSize: 14, fontWeight: FontWeight.w600);

class TransactionReportScreen extends StatefulWidget {
  const TransactionReportScreen({
    super.key,
    required this.repository,
    this.scrollController,
  });
  final LedgerRepository repository;
  final ScrollController? scrollController;
  @override
  State<TransactionReportScreen> createState() =>
      _TransactionReportScreenState();
}

class _TransactionReportScreenState extends State<TransactionReportScreen> {
  Map<String, dynamic>? report;
  String? month, error;
  bool loading = true;
  int request = 0;
  @override
  void initState() {
    super.initState();
    load();
  }

  Future<void> load([String? selected]) async {
    final generation = ++request;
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
      if (mounted && generation == request) setState(() => report = result);
    } catch (_) {
      if (mounted && generation == request) {
        setState(() => error = 'Laporan belum tersedia. Coba muat ulang.');
      }
    } finally {
      if (mounted && generation == request) setState(() => loading = false);
    }
  }

  String shift(String day, int step) {
    final date = DateTime.parse(day);
    final next = DateTime(date.year, date.month + step);
    return '${next.year.toString().padLeft(4, '0')}-${next.month.toString().padLeft(2, '0')}-01';
  }

  void info() {
    FocusManager.instance.primaryFocus?.unfocus();
    showDialog<void>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Tentang saldo akhir'),
        content: const Text(
          'Saldo dihitung dari saldo awal dan transaksi yang sudah dicatat sampai akhir periode. Tidak termasuk rencana mendatang.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Mengerti'),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final data = report;
    final summary = data?['summary'] as Map<String, dynamic>?;
    final selected = summary?['period_start'] as String?;
    final zone = summary?['timezone'] as String? ?? 'UTC';
    return ListView(
      key: const Key('transaction-report-page'),
      controller: widget.scrollController,
      padding: const EdgeInsets.fromLTRB(0, 12, 0, 24),
      children: insetPageChildren([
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
              _MonthArrow(
                label: 'Bulan sebelumnya',
                enabled: selected != data!['earliest_month'],
                onPressed: () => load(shift(selected!, -1)),
                icon: Icons.chevron_left,
              ),
              Expanded(
                child: Text(
                  _monthTitle(selected!),
                  textAlign: TextAlign.center,
                  style: Theme.of(context).textTheme.titleMedium,
                ),
              ),
              _MonthArrow(
                label: selected == data['latest_month']
                    ? 'Sudah bulan terbaru'
                    : 'Bulan berikutnya',
                enabled: selected != data['latest_month'],
                onPressed: () => load(shift(selected, 1)),
                icon: Icons.chevron_right,
              ),
            ],
          ),
          const SizedBox(height: 12),
          Container(
            padding: const EdgeInsets.all(20),
            decoration: BoxDecoration(
              gradient: hebatHeaderGradient,
              borderRadius: BorderRadius.circular(20),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    const Expanded(
                      child: Text(
                        'Saldo akhir periode',
                        style: TextStyle(
                          color: Color(0xFFF5E8EB),
                          fontSize: 14,
                        ),
                      ),
                    ),
                    if (data['is_example'] == true)
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 8,
                          vertical: 4,
                        ),
                        decoration: BoxDecoration(
                          color: Colors.white,
                          borderRadius: BorderRadius.circular(6),
                        ),
                        child: const Text(
                          'Contoh data',
                          style: TextStyle(
                            color: hebatPrimary,
                            fontSize: 12,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                  ],
                ),
                const SizedBox(height: 10),
                Text(
                  reportMoney(summary['period_closing_balance'] as String),
                  key: const Key('report-closing-balance'),
                  style: Theme.of(context).textTheme.headlineLarge?.copyWith(
                    fontFeatures: stableDigits,
                    color: Colors.white,
                    fontWeight: FontWeight.w600,
                    fontSize: 32,
                  ),
                ),
                const SizedBox(height: 8),
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        '${formatLedgerDay(selected)} – ${formatLedgerDay(summary['period_end'] as String)}',
                        style: const TextStyle(
                          color: Color(0xFFF5E8EB),
                          fontSize: 12,
                        ),
                      ),
                    ),
                    IconButton(
                      tooltip: 'Tentang saldo akhir',
                      onPressed: info,
                      icon: const Icon(
                        Icons.info_outline,
                        color: Colors.white,
                        size: 18,
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
          const SizedBox(height: 20),
          Text('Ringkasan ${_monthTitle(selected)}', style: _heading(context)),
          const SizedBox(height: 12),
          Wrap(
            spacing: 28,
            runSpacing: 12,
            children: [
              _Total(
                label: 'Pemasukan',
                value: summary['income'] as String,
                color: hebatPrimary,
              ),
              _Total(
                label: 'Pengeluaran',
                value: summary['expense'] as String,
                color: reportExpenseText,
              ),
            ],
          ),
          const SizedBox(height: 14),
          Text(
            'Selisih ${_signed(data['net_cashflow'] as String)}',
            key: const Key('report-net-cashflow'),
            style: Theme.of(context).textTheme.titleLarge?.copyWith(
              fontSize: 24,
              fontWeight: FontWeight.w600,
              color: hebatPrimary,
            ),
          ),
          const SizedBox(height: 4),
          Text(switch (data['cashflow_status']) {
            'surplus' => 'Surplus arus kas',
            'deficit' => 'Defisit arus kas',
            _ => 'Pemasukan dan pengeluaran seimbang',
          }, style: Theme.of(context).textTheme.bodySmall),
          if (summary['partial_coverage'] == true) ...[
            const SizedBox(height: 12),
            Text(
              'Catatan belum mencakup sebulan penuh. Data mulai ${formatLedgerTime(summary['coverage_start'] as String, zone)}.',
              style: Theme.of(context).textTheme.bodySmall,
            ),
          ],
          const SizedBox(height: 24),
          Text('Tren arus kas · 6 bulan', style: _heading(context)),
          const SizedBox(height: 12),
          const Wrap(
            spacing: 20,
            runSpacing: 8,
            children: [
              _Legend(color: hebatPrimary, label: '↑ Pemasukan'),
              _Legend(color: reportExpenseBar, label: '↓ Pengeluaran'),
            ],
          ),
          const SizedBox(height: 12),
          ReportCashflowChart(
            months: (data['months'] as List).cast<Map<String, dynamic>>(),
            selectedMonth: selected,
            onSelected: load,
          ),
          const SizedBox(height: 10),
          Text(
            _monthTitle(selected),
            style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 14),
          ),
          const SizedBox(height: 4),
          Wrap(
            spacing: 16,
            runSpacing: 4,
            children: [
              Text(
                '↑ ${reportMoney(summary['income'] as String)}',
                style: const TextStyle(
                  fontFeatures: stableDigits,
                  color: hebatPrimary,
                  fontSize: 14,
                ),
              ),
              Text(
                '↓ ${reportMoney(summary['expense'] as String)}',
                style: const TextStyle(
                  fontFeatures: stableDigits,
                  color: reportExpenseText,
                  fontSize: 14,
                ),
              ),
            ],
          ),
          if ((data['months'] as List).any((m) => m['income'] == null))
            const Padding(
              padding: EdgeInsets.only(top: 8),
              child: Text(
                '— Belum ada catatan sebelum saldo awal.',
                style: TextStyle(fontSize: 12),
              ),
            ),
          const SizedBox(height: 24),
          Text('Transaksi ${_monthTitle(selected)}', style: _heading(context)),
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
      ], fullWidth: (child) => child is ReportCashflowChart),
    );
  }
}

class _MonthArrow extends StatelessWidget {
  const _MonthArrow({
    required this.label,
    required this.enabled,
    required this.onPressed,
    required this.icon,
  });
  final String label;
  final bool enabled;
  final VoidCallback onPressed;
  final IconData icon;
  @override
  Widget build(BuildContext context) => IconButton(
    tooltip: label,
    onPressed: enabled ? onPressed : null,
    constraints: const BoxConstraints(minWidth: 48, minHeight: 48),
    style: IconButton.styleFrom(
      backgroundColor: hebatSoft,
      disabledBackgroundColor: const Color(0xFFEAE6E3),
      foregroundColor: hebatPrimary,
      disabledForegroundColor: reportExpenseText,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
    ),
    icon: Icon(icon),
  );
}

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
      Flexible(
        child: Text(label, style: Theme.of(context).textTheme.bodySmall),
      ),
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
      const SizedBox(height: 4),
      Text(
        reportMoney(value),
        style: Theme.of(context).textTheme.titleMedium?.copyWith(
          fontFeatures: stableDigits,
          color: color,
          fontWeight: FontWeight.w600,
        ),
      ),
    ],
  );
}

/// Exact totals are normalized only for pixels, using one maximum for every bar.
class ReportCashflowChart extends StatelessWidget {
  const ReportCashflowChart({
    super.key,
    required this.months,
    required this.selectedMonth,
    required this.onSelected,
  });
  final List<Map<String, dynamic>> months;
  final String selectedMonth;
  final ValueChanged<String> onSelected;
  @override
  Widget build(BuildContext context) {
    BigInt cents(dynamic value) => value == null
        ? BigInt.zero
        : BigInt.parse((value as String).replaceFirst('.', ''));
    var maximum = BigInt.zero;
    var scale = '0.00';
    for (final month in months) {
      for (final key in ['income', 'expense']) {
        if (cents(month[key]) > maximum) {
          maximum = cents(month[key]);
          scale = month[key] as String;
        }
      }
    }
    double height(dynamic value) => maximum == BigInt.zero
        ? 0
        : cents(value).toDouble() / maximum.toDouble() * 64;
    Widget bar(Map<String, dynamic> month, String kind) => SizedBox(
      height: 68,
      child: Align(
        alignment: kind == 'income'
            ? Alignment.bottomCenter
            : Alignment.topCenter,
        child: Container(
          key: ValueKey('report-bar-${month['month']}-$kind'),
          width: 9,
          height: height(month[kind]),
          decoration: BoxDecoration(
            color: kind == 'income' ? hebatPrimary : reportExpenseBar,
            borderRadius: kind == 'income'
                ? const BorderRadius.vertical(top: Radius.circular(5))
                : const BorderRadius.vertical(bottom: Radius.circular(5)),
          ),
        ),
      ),
    );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 24),
          child: Text(
            'Skala tiap sisi: Rp0 – ${reportMoney(scale)}',
            style: const TextStyle(
              fontFeatures: stableDigits,
              fontSize: 12,
              color: reportExpenseText,
            ),
          ),
        ),
        const SizedBox(height: 8),
        LayoutBuilder(
          builder: (context, constraints) {
            final width = constraints.maxWidth - 48 < months.length * 44
                ? months.length * 44.0
                : constraints.maxWidth - 48;
            return HorizontalFade(
              child: SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                padding: const EdgeInsets.symmetric(horizontal: 24),
                child: SizedBox(
                  width: width,
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      for (final month in months)
                        Expanded(
                          child: Semantics(
                            selected: month['month'] == selectedMonth,
                            button: true,
                            label:
                                '${_monthTitle(month['month'] as String)}. ${month['income'] == null ? 'Belum ada catatan' : 'Pemasukan ${reportMoney(month['income'] as String)}, pengeluaran ${reportMoney(month['expense'] as String)}'}',
                            child: InkWell(
                              onTap:
                                  month['income'] == null ||
                                      month['month'] == selectedMonth
                                  ? null
                                  : () {
                                      AndroidFeedback.selection();
                                      onSelected(month['month'] as String);
                                    },
                              borderRadius: BorderRadius.circular(8),
                              child: Container(
                                key: ValueKey(
                                  'report-column-${month['month']}',
                                ),
                                padding: const EdgeInsets.symmetric(
                                  vertical: 8,
                                ),
                                decoration: BoxDecoration(
                                  border: month['month'] == selectedMonth
                                      ? const Border(
                                          bottom: BorderSide(
                                            color: hebatPrimary,
                                            width: 2,
                                          ),
                                        )
                                      : null,
                                ),
                                child: Column(
                                  children: [
                                    bar(month, 'income'),
                                    Container(height: 1, color: hebatBorder),
                                    bar(month, 'expense'),
                                    const SizedBox(height: 8),
                                    Text(
                                      _monthTitle(
                                        month['month'] as String,
                                      ).split(' ').first,
                                      style: TextStyle(
                                        fontSize: 12,
                                        color: month['month'] == selectedMonth
                                            ? hebatPrimary
                                            : reportExpenseText,
                                        fontWeight:
                                            month['month'] == selectedMonth
                                            ? FontWeight.w700
                                            : FontWeight.w400,
                                      ),
                                    ),
                                    if (month['income'] == null)
                                      const Text(
                                        '—',
                                        style: TextStyle(fontSize: 12),
                                      ),
                                  ],
                                ),
                              ),
                            ),
                          ),
                        ),
                    ],
                  ),
                ),
              ),
            );
          },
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
                  displayValue(
                    item['note'] as String?,
                    fallback: displayValue(
                      item['category'] as String?,
                      fallback: income ? 'Pemasukan' : 'Pengeluaran',
                    ),
                  ),
                  style: const TextStyle(fontWeight: FontWeight.w500),
                ),
                const SizedBox(height: 4),
                Text(
                  formatLedgerTime(item['occurred_at'] as String, timezone),
                  style: Theme.of(context).textTheme.bodySmall,
                ),
                const SizedBox(height: 6),
                Text(
                  '${income ? '+' : '−'}${reportMoney(item['amount'] as String)}',
                  style: TextStyle(
                    fontFeatures: stableDigits,
                    color: income ? hebatPrimary : reportExpenseText,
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
