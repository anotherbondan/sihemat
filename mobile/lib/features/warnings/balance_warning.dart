import '../../ui/interaction.dart';
import 'package:flutter/material.dart';
import '../ledger/ledger_repository.dart';

const balanceWarningGradient = LinearGradient(
  colors: [Color(0xFF732032), Color(0xFF97384C)],
);
const balanceWarningSurface = Color(0xFFFCEDEF);
const balanceWarningInk = Color(0xFF79243A);

/// Displays the backend's current-balance risk. Never compares money or depends
/// on device notification permission, delivery availability or AI output.
class BalanceWarning extends StatelessWidget {
  const BalanceWarning({
    super.key,
    required this.recordedBalance,
    required this.safeBalance,
    required this.open,
  });
  final String recordedBalance, safeBalance;
  final VoidCallback? open;

  @override
  Widget build(BuildContext context) => Semantics(
    container: true,
    liveRegion: true,
    child: Material(
      color: balanceWarningSurface,
      borderRadius: BorderRadius.circular(16),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Icon(
                  Icons.warning_amber_rounded,
                  color: balanceWarningInk,
                  size: 22,
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    'Saldo di bawah batas aman',
                    style: Theme.of(context).textTheme.titleMedium?.copyWith(
                      fontWeight: FontWeight.w600,
                      color: balanceWarningInk,
                      height: 1.4,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 10),
            Text(
              'Saldo tercatat ${formatIdr(recordedBalance)}. Batas aman ${formatIdr(safeBalance)}.',
              style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                fontFeatures: stableDigits,
                color: balanceWarningInk,
                height: 1.5,
              ),
            ),
            const SizedBox(height: 6),
            Align(
              alignment: Alignment.centerLeft,
              child: TextButton(
                onPressed: open,
                style: TextButton.styleFrom(foregroundColor: balanceWarningInk),
                child: const Text('Lihat peringatan'),
              ),
            ),
          ],
        ),
      ),
    ),
  );
}
