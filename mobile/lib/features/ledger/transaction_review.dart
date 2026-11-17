import '../../ui/interaction.dart';
import 'package:flutter/material.dart';
import 'display_time.dart';
import 'ledger_repository.dart';

/// Display-only review shared by manual entries and advisory AI drafts.
/// Callers retain confirmation, revision and idempotency ownership.
class TransactionReview extends StatelessWidget {
  const TransactionReview({
    super.key,
    required this.amount,
    required this.kind,
    required this.description,
    required this.occurredAt,
    required this.timezone,
    required this.category,
    required this.additional,
    this.occurredOn,
    this.origin = 'Transaksi manual',
    this.notice,
    this.edit,
    this.original,
    this.originalLabel = 'Pesan asli',
    this.essentiality,
    this.incomeSource,
    this.updating = false,
  });
  final String? amount,
      kind,
      occurredAt,
      occurredOn,
      category,
      notice,
      original;
  final String description, timezone, origin;
  final String originalLabel;
  final String? essentiality, incomeSource;
  final bool updating;
  final List<Widget> additional;
  final VoidCallback? edit;

  Widget row(
    BuildContext context,
    String label,
    String value, {
    String? hint,
  }) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 14),
    child: LayoutBuilder(
      builder: (context, c) {
        final name = Text(label, style: Theme.of(context).textTheme.bodySmall);
        final detail = Column(
          crossAxisAlignment: CrossAxisAlignment.end,
          children: [
            Text(value, textAlign: TextAlign.end),
            if (hint != null) ...[
              const SizedBox(height: 5),
              Text(
                hint,
                textAlign: TextAlign.end,
                style: Theme.of(context).textTheme.bodySmall,
              ),
            ],
          ],
        );
        if (c.maxWidth < 260 ||
            MediaQuery.textScalerOf(context).scale(14) > 20) {
          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [name, const SizedBox(height: 8), detail],
          );
        }
        return Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(flex: 2, child: name),
            const SizedBox(width: 12),
            Expanded(flex: 3, child: detail),
          ],
        );
      },
    ),
  );

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final local = occurredAt == null
        ? null
        : ledgerLocalTime(occurredAt!, timezone);
    final date = local == null
        ? formatLedgerDay(occurredOn)
        : formatLedgerTime(occurredAt, timezone);
    final time = local == null
        ? 'Belum dipilih'
        : '${local.hour.toString().padLeft(2, '0')}.${local.minute.toString().padLeft(2, '0')} ${ledgerDisplayZone(timezone)}';
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Wrap(
          alignment: WrapAlignment.spaceBetween,
          spacing: 12,
          runSpacing: 8,
          children: [
            Text(
              origin,
              style: theme.textTheme.labelMedium?.copyWith(
                color: theme.colorScheme.primary,
              ),
            ),
            Text(
              updating ? 'Perubahan belum disimpan' : 'Belum disimpan',
              style: theme.textTheme.labelMedium,
            ),
          ],
        ),
        const SizedBox(height: 28),
        Text(
          kind == 'income'
              ? '↙ Pemasukan'
              : kind == 'expense'
              ? '↗ Pengeluaran'
              : 'Jenis belum dipilih',
          textAlign: TextAlign.center,
          style: theme.textTheme.bodySmall,
        ),
        const SizedBox(height: 8),
        Text(
          amount == null
              ? 'Nominal belum diisi'
              : formatIdr(amount!).replaceFirst(RegExp(r',00$'), ''),
          key: const Key('review-amount'),
          textAlign: TextAlign.center,
          style: theme.textTheme.headlineLarge?.copyWith(
            fontFeatures: stableDigits,
            fontWeight: FontWeight.w600,
          ),
        ),
        const SizedBox(height: 8),
        Text(
          displayValue(description, fallback: 'Tanpa catatan'),
          textAlign: TextAlign.center,
          style: theme.textTheme.titleMedium,
        ),
        const SizedBox(height: 28),
        const Divider(height: 1),
        const SizedBox(height: 8),
        Wrap(
          alignment: WrapAlignment.spaceBetween,
          crossAxisAlignment: WrapCrossAlignment.center,
          spacing: 12,
          children: [
            Text('Detail transaksi', style: theme.textTheme.titleSmall),
            TextButton(onPressed: edit, child: const Text('Ubah detail')),
          ],
        ),
        row(context, 'Tanggal', date),
        const Divider(height: 1),
        row(context, 'Waktu efektif', time, hint: 'Periksa waktu pencatatan'),
        const Divider(height: 1),
        row(
          context,
          'Kategori',
          displayValue(category, fallback: 'Tanpa kategori'),
        ),
        const Divider(height: 1),
        row(
          context,
          'Penandaan',
          const {
                'mandatory': 'Wajib',
                'flexible': 'Fleksibel',
                'unspecified': 'Tidak ditentukan',
              }[essentiality] ??
              'Belum ditentukan',
        ),
        const Divider(height: 1),
        if (incomeSource != null && incomeSource!.isNotEmpty) ...[
          row(context, 'Sumber', displayValue(incomeSource)),
          const Divider(height: 1),
        ],
        if (notice != null)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 16),
            child: Semantics(
              liveRegion: true,
              child: Text(
                notice!,
                style: TextStyle(color: theme.colorScheme.error),
              ),
            ),
          ),
        ExpansionTile(
          tilePadding: EdgeInsets.zero,
          title: const Text('Detail tambahan'),
          expandedCrossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            ...additional,
            const SizedBox(height: 12),
            const Text(
              'Kategori, sumber, dan penandaan di atas menjadi terkonfirmasi setelah Anda menyimpan.',
            ),
            const SizedBox(height: 12),
          ],
        ),
        if (original != null)
          ExpansionTile(
            tilePadding: EdgeInsets.zero,
            title: Text(originalLabel),
            expandedCrossAxisAlignment: CrossAxisAlignment.stretch,
            children: [Text(original!), const SizedBox(height: 12)],
          ),
        const SizedBox(height: 20),
        Text(
          updating
              ? 'Perubahan belum memengaruhi saldo Anda.'
              : 'Transaksi belum memengaruhi saldo Anda.',
          textAlign: TextAlign.center,
          style: theme.textTheme.bodySmall,
        ),
        const SizedBox(height: 12),
      ],
    );
  }
}
