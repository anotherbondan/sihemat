import '../../ui/panels.dart';
import '../../ui/theme.dart';
import 'package:flutter/material.dart';
import 'display_time.dart';
import 'ledger_repository.dart';
import '../warnings/balance_warning.dart';

const setupFieldLabels = {
  'opening_balance': 'Saldo awal',
  'opening_at': 'Waktu acuan saldo awal',
  'safe_balance': 'Batas aman',
  'income_schedules': 'Jadwal pemasukan',
  'expense_schedules': 'Jadwal pengeluaran',
  'warning_preferences': 'Preferensi peringatan',
};

List<String> missingSetupFields(Map<String, dynamic> setup) =>
    (setup['missing_setup_fields'] as List? ??
            (setup['onboarding_complete'] == true
                ? []
                : [
                    'income_schedules',
                    'expense_schedules',
                    'warning_preferences',
                  ]))
        .cast<String>();

class DashboardView extends StatelessWidget {
  const DashboardView({
    super.key,
    required this.snapshot,
    required this.setup,
    required this.add,
    required this.anchor,
    required this.schedules,
    required this.warnings,
    this.statusAvailable = true,
  });
  final Map<String, dynamic> snapshot, setup;
  final VoidCallback? add, anchor, schedules, warnings;
  final bool statusAvailable;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final timezone = setup['timezone'] as String? ?? 'UTC';
    String periodDate(String? value) => value != null && value.length == 10
        ? formatLedgerDay(value)
        : formatLedgerTime(value, timezone);
    final missing = missingSetupFields(setup);
    final safe = snapshot['safe_balance'] as String?;
    final below = statusAvailable && safe != null
        ? snapshot['current_below_safe']
        : null;
    final balanceGradient = below == true
        ? balanceWarningGradient
        : hebatHeaderGradient;
    final balance = formatIdr(snapshot['recorded_balance'] as String);
    final riskText = safe == null
        ? 'Batas aman belum diatur'
        : below == true
        ? 'Saldo di bawah batas aman'
        : below == false
        ? 'Saldo tidak di bawah batas aman'
        : 'Status batas aman belum tersedia';
    const riskColor = Colors.white;
    final summary = [
      _FlowAmount(
        label: 'Pemasukan',
        amount: snapshot['income'] as String,
        icon: Icons.south_west_rounded,
      ),
      _FlowAmount(
        label: 'Pengeluaran',
        amount: snapshot['expense'] as String,
        icon: Icons.north_east_rounded,
      ),
    ];

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Container(
          key: const Key('balance-status-surface'),
          decoration: BoxDecoration(gradient: balanceGradient),
          padding: const EdgeInsets.fromLTRB(24, 16, 24, 24),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Saldo tercatat',
                style: theme.textTheme.titleMedium?.copyWith(
                  color: Colors.white.withValues(alpha: 0.8),
                ),
              ),
              const SizedBox(height: 8),
              Semantics(
                label: 'Saldo tercatat: $balance',
                excludeSemantics: true,
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Text(
                    balance,
                    maxLines: 1,
                    key: const Key('recorded-balance'),
                    style: theme.textTheme.headlineLarge?.copyWith(
                      color: Colors.white,
                      fontSize: 38,
                      fontWeight: FontWeight.w700,
                      letterSpacing: -1.4,
                    ),
                  ),
                ),
              ),
              const SizedBox(height: 8),
              Text(
                'Diperbarui ${formatLedgerTime(snapshot['as_of'] as String?, timezone, time: true)}',
                style: theme.textTheme.bodySmall?.copyWith(
                  color: Colors.white.withValues(alpha: 0.8),
                ),
              ),
              if (!ledgerZoneSupported(timezone))
                Text(
                  'Waktu ditampilkan dalam UTC. Zona akun: $timezone.',
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: Colors.white,
                  ),
                ),
              const SizedBox(height: 20),
              if (below == true)
                BalanceWarning(
                  key: const Key('balance-warning-banner'),
                  recordedBalance: snapshot['recorded_balance'] as String,
                  safeBalance: safe!,
                  open: warnings,
                )
              else ...[
                Row(
                  crossAxisAlignment: CrossAxisAlignment.center,
                  children: [
                    Icon(
                      below == false
                          ? Icons.verified_user_outlined
                          : Icons.info_outline,
                      size: 20,
                      color: riskColor,
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(riskText, style: TextStyle(color: riskColor)),
                    ),
                    if (safe == null)
                      TextButton(
                        onPressed: anchor,
                        style: TextButton.styleFrom(
                          foregroundColor: Colors.white,
                        ),
                        child: const Text('Atur'),
                      ),
                  ],
                ),
                if (safe != null)
                  Padding(
                    padding: const EdgeInsets.only(top: 4, left: 28),
                    child: Text(
                      'Batas aman ${formatIdr(safe)}',
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: Colors.white.withValues(alpha: 0.8),
                      ),
                    ),
                  ),
              ],
            ],
          ),
        ),
        DecoratedBox(
          decoration: BoxDecoration(gradient: balanceGradient),
          child: Container(
            padding: const EdgeInsets.fromLTRB(20, 24, 20, 28),
            decoration: const BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(
                  'Ringkasan arus kas',
                  style: theme.textTheme.titleMedium?.copyWith(
                    fontWeight: FontWeight.w600,
                  ),
                ),
                const SizedBox(height: 6),
                Text(
                  '${periodDate(snapshot['period_start'] as String?)} hingga '
                  '${periodDate(snapshot['period_end'] as String?)} '
                  '(${ledgerDisplayZone(timezone)})',
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: colors.onSurfaceVariant,
                  ),
                ),
                const SizedBox(height: 20),
                LayoutBuilder(
                  builder: (context, constraints) {
                    final stack =
                        constraints.maxWidth < 300 ||
                        MediaQuery.textScalerOf(context).scale(16) > 21;
                    return stack
                        ? Column(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              summary[0],
                              const SizedBox(height: 20),
                              summary[1],
                            ],
                          )
                        : Row(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Expanded(child: summary[0]),
                              const SizedBox(width: 16),
                              Expanded(child: summary[1]),
                            ],
                          );
                  },
                ),
                const SizedBox(height: 28),
                UiButton.icon(
                  onPressed: add,
                  icon: const Icon(Icons.add),
                  label: const Text('Tambah transaksi'),
                ),
                const SizedBox(height: 24),
                Text(
                  'Kelola keuangan',
                  style: theme.textTheme.titleMedium?.copyWith(
                    fontWeight: FontWeight.w600,
                  ),
                ),
                const SizedBox(height: 12),
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Expanded(
                      child: _QuickAction(
                        icon: Icons.event_note_outlined,
                        label: 'Jadwal',
                        onTap: schedules,
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: _QuickAction(
                        icon: Icons.shield_outlined,
                        label: 'Batas aman',
                        onTap: anchor,
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: _QuickAction(
                        icon: Icons.notifications_outlined,
                        label: 'Peringatan',
                        onTap: warnings,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 20),
                if (missing.isNotEmpty) ...[
                  _WidgetCard(
                    padding: EdgeInsets.zero,
                    child: ExpansionTile(
                      key: const PageStorageKey('setup-details'),
                      tilePadding: const EdgeInsets.symmetric(
                        horizontal: 16,
                        vertical: 4,
                      ),
                      childrenPadding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
                      shape: const Border(),
                      collapsedShape: const Border(),
                      title: Text(
                        'Data arus kas belum lengkap',
                        style: theme.textTheme.titleSmall?.copyWith(
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      subtitle: const Text('Lengkapi data awalmu'),
                      children: [
                        for (final field in missing)
                          ListTile(
                            contentPadding: EdgeInsets.zero,
                            title: Text(
                              setupFieldLabels[field] ??
                                  'Data lain perlu ditinjau',
                            ),
                            trailing: const Icon(Icons.chevron_right, size: 20),
                            onTap:
                                field == 'income_schedules' ||
                                    field == 'expense_schedules'
                                ? schedules
                                : field == 'warning_preferences'
                                ? warnings
                                : anchor,
                          ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 12),
                ],
                _WidgetCard(
                  padding: EdgeInsets.zero,
                  child: ExpansionTile(
                    key: const PageStorageKey('period-details'),
                    tilePadding: const EdgeInsets.symmetric(
                      horizontal: 16,
                      vertical: 4,
                    ),
                    childrenPadding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
                    shape: const Border(),
                    collapsedShape: const Border(),
                    title: const Text('Rincian periode'),
                    children: [
                      _Detail(
                        label: 'Saldo awal periode',
                        value: formatIdr(
                          snapshot['period_opening_balance'] as String,
                        ),
                      ),
                      _Detail(
                        label: 'Saldo akhir periode',
                        value: formatIdr(
                          snapshot['period_closing_balance'] as String,
                        ),
                      ),
                      if (snapshot['partial_coverage'] == true)
                        Padding(
                          padding: const EdgeInsets.symmetric(vertical: 12),
                          child: Text(
                            'Cakupan dimulai ${formatLedgerTime(snapshot['coverage_start'] as String?, timezone)}. '
                            'Riwayat sebelumnya belum tercatat.',
                          ),
                        ),
                      for (final category
                          in snapshot['categories'] as List) ...[
                        const Divider(height: 24),
                        Align(
                          alignment: Alignment.centerLeft,
                          child: Text(
                            category['category'] as String? ?? 'Tanpa kategori',
                            style: theme.textTheme.titleSmall,
                          ),
                        ),
                        _Detail(
                          label: 'Pemasukan',
                          value: formatIdr(category['income'] as String),
                        ),
                        _Detail(
                          label: 'Pengeluaran',
                          value: formatIdr(category['expense'] as String),
                        ),
                      ],
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }
}

class _FlowAmount extends StatelessWidget {
  const _FlowAmount({
    required this.label,
    required this.amount,
    required this.icon,
  });
  final String label, amount;
  final IconData icon;
  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final income = icon == Icons.south_west_rounded;
    final foreground = income ? const Color(0xFF21634B) : hebatPrimary;
    return UiSurface(
      color: income ? const Color(0xFFF0F7F3) : hebatSoft,
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            padding: const EdgeInsets.all(8),
            decoration: BoxDecoration(
              color: income ? const Color(0xFFDFEEE5) : hebatAccent,
              shape: BoxShape.circle,
            ),
            child: Icon(icon, size: 20, color: foreground),
          ),
          const SizedBox(height: 14),
          Text(
            label,
            style: theme.textTheme.bodyMedium?.copyWith(color: foreground),
          ),
          const SizedBox(height: 8),
          FittedBox(
            fit: BoxFit.scaleDown,
            alignment: Alignment.centerLeft,
            child: Text(
              formatIdr(amount),
              maxLines: 1,
              style: theme.textTheme.titleLarge?.copyWith(
                fontSize: 19,
                fontWeight: FontWeight.w700,
                color: foreground,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _Detail extends StatelessWidget {
  const _Detail({required this.label, required this.value});
  final String label, value;
  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 8),
    child: Align(
      alignment: Alignment.centerLeft,
      child: Text('$label: $value'),
    ),
  );
}

class _WidgetCard extends StatelessWidget {
  const _WidgetCard({
    required this.child,
    this.padding = const EdgeInsets.all(20),
  });
  final Widget child;
  final EdgeInsetsGeometry padding;
  @override
  Widget build(BuildContext context) => UiSurface(
    margin: EdgeInsets.zero,
    child: Padding(padding: padding, child: child),
  );
}

class _QuickAction extends StatelessWidget {
  const _QuickAction({
    required this.icon,
    required this.label,
    required this.onTap,
  });
  final IconData icon;
  final String label;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) => Material(
    color: hebatSoft,
    borderRadius: BorderRadius.circular(16),
    child: InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(16),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 16),
        child: Column(
          children: [
            Icon(icon, color: hebatPrimary, size: 24),
            const SizedBox(height: 10),
            Text(
              label,
              textAlign: TextAlign.center,
              style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w500),
            ),
          ],
        ),
      ),
    ),
  );
}
