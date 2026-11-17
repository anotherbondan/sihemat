import '../../ui/interaction.dart';
import 'package:flutter/material.dart';
import '../ledger/display_time.dart';
import 'projection_chart.dart';
import 'projection_details.dart';

class ProjectionSummary extends StatelessWidget {
  const ProjectionSummary({super.key, required this.data, this.baseline});
  final Map<String, dynamic> data;
  final Map<String, dynamic>? baseline;

  @override
  Widget build(BuildContext context) {
    final p = data;
    final theme = Theme.of(context);
    Widget fact(String label, String value, String? detail) => Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(label, style: theme.textTheme.bodySmall),
        const SizedBox(height: 6),
        Text(
          value,
          style: theme.textTheme.titleMedium?.copyWith(
            fontFeatures: stableDigits,
            fontWeight: FontWeight.w600,
          ),
        ),
        if (detail != null) ...[
          const SizedBox(height: 4),
          Text(detail, style: theme.textTheme.bodySmall),
        ],
      ],
    );
    final minimum = fact(
      'Saldo terendah',
      chartMoney(p['minimum_balance'] as String),
      p['minimum_on'] == null
          ? null
          : formatLedgerDay(p['minimum_on'] as String),
    );
    final threshold = fact(
      'Batas aman Anda',
      p['safe_balance'] == null
          ? 'Belum diatur'
          : chartMoney(p['safe_balance'] as String),
      p['status'] != 'complete' || p['forecast_below_safe'] == null
          ? 'Belum dapat dinilai'
          : p['first_below_safe'] == null
          ? 'Tidak ada hari di bawah batas'
          : 'Mulai ${formatLedgerDay(p['first_below_safe'] as String)}',
    );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        ProjectionStatus(data: p),
        if (baseline != null)
          Text('Dengan simulasi', style: theme.textTheme.labelLarge),
        ProjectionChart(
          key: ValueKey('${p['as_of']}-${p['ends_on']}-${baseline != null}'),
          compact: true,
          timeline: (p['timeline'] as List).cast<Map<String, dynamic>>(),
          safeBalance: p['safe_balance'] as String?,
          comparison: baseline == null
              ? const []
              : (baseline!['timeline'] as List).cast<Map<String, dynamic>>(),
        ),
        const SizedBox(height: 20),
        const Divider(height: 1),
        Padding(
          padding: const EdgeInsets.symmetric(vertical: 18),
          child: LayoutBuilder(
            builder: (context, c) =>
                c.maxWidth < 270 ||
                    MediaQuery.textScalerOf(context).scale(14) > 20
                ? Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [minimum, const SizedBox(height: 18), threshold],
                  )
                : Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Expanded(child: minimum),
                      const SizedBox(width: 16),
                      Expanded(child: threshold),
                    ],
                  ),
          ),
        ),
        const Divider(height: 1),
      ],
    );
  }
}
