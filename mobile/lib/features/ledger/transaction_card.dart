import '../../ui/interaction.dart';
import '../../ui/panels.dart';
import 'package:flutter/material.dart';
import 'display_time.dart';
import 'ledger_repository.dart';
import 'transaction_symbol.dart';

class TransactionCard extends StatelessWidget {
  const TransactionCard({
    super.key,
    required this.item,
    required this.timezone,
    required this.expanded,
    required this.loading,
    this.details,
    this.links,
    this.open,
    this.edit,
    this.delete,
    this.compact = false,
  });
  final Map<String, dynamic> item;
  final String timezone;
  final bool expanded, loading;
  final Map<String, dynamic>? details;
  final List<Map<String, dynamic>>? links;
  final VoidCallback? open, edit, delete;
  final bool compact;

  Widget compactHeader(BuildContext context) {
    final theme = Theme.of(context);
    final income = item['kind'] == 'income';
    final note = displayValue(item['note'] as String?, fallback: '');
    final title = displayValue(
      note,
      fallback: displayValue(
        item['category'] as String?,
        fallback: income ? 'Pemasukan' : 'Pengeluaran',
      ),
    );
    final amount =
        '${income ? '+' : '−'}${formatIdr(item['amount'] as String).replaceFirst(RegExp(r',00$'), '')}';
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 15),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          TransactionSymbol(item: item),
          const SizedBox(width: 12),
          Expanded(
            child: LayoutBuilder(
              builder: (context, constraints) {
                final label = Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      style: theme.textTheme.bodyLarge?.copyWith(
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                    const SizedBox(height: 5),
                    Text(
                      '${displayValue(item['category'] as String?, fallback: 'Tanpa kategori')} · ${formatLedgerTime(item['occurred_at'] as String?, timezone, time: true)}',
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: theme.colorScheme.onSurfaceVariant,
                      ),
                    ),
                  ],
                );
                final value = Text(
                  amount,
                  style: theme.textTheme.bodyMedium?.copyWith(
                    fontFeatures: stableDigits,
                    fontWeight: FontWeight.w600,
                    color: income
                        ? const Color(0xFF30654E)
                        : theme.colorScheme.onSurface,
                  ),
                );
                if (constraints.maxWidth < 280 ||
                    MediaQuery.textScalerOf(context).scale(14) > 19 ||
                    amount.length > 20) {
                  return Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [label, const SizedBox(height: 8), value],
                  );
                }
                return Row(
                  crossAxisAlignment: CrossAxisAlignment.center,
                  children: [
                    Expanded(child: label),
                    const SizedBox(width: 12),
                    value,
                    const SizedBox(width: 6),
                    Icon(
                      expanded ? Icons.expand_less : Icons.expand_more,
                      size: 16,
                    ),
                  ],
                );
              },
            ),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final income = item['kind'] == 'income';
    final direction = income ? 'Pemasukan' : 'Pengeluaran';
    final note = displayValue(item['note'] as String?, fallback: '');
    final category = displayValue(
      item['category'] as String?,
      fallback: 'Tanpa kategori',
    );
    final amount = formatIdr(item['amount'] as String);
    final content = Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        InkWell(
          key: ValueKey('transaction-header-${item['id']}'),
          onTap: open,
          child: compact
              ? compactHeader(context)
              : Padding(
                  padding: const EdgeInsets.fromLTRB(16, 12, 8, 16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Row(
                        children: [
                          TransactionSymbol(item: item),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Text(
                              note.trim().isEmpty ? direction : note,
                              maxLines: 2,
                              overflow: TextOverflow.ellipsis,
                              style: theme.textTheme.titleMedium?.copyWith(
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ),
                          PopupMenuButton<String>(
                            key: ValueKey('transaction-menu-${item['id']}'),
                            tooltip: 'Tindakan transaksi',
                            enabled: edit != null || delete != null,
                            onSelected: (action) => action == 'edit'
                                ? edit?.call()
                                : delete?.call(),
                            itemBuilder: (_) => [
                              PopupMenuItem(
                                value: 'edit',
                                enabled: edit != null,
                                child: const ListTile(
                                  contentPadding: EdgeInsets.zero,
                                  leading: Icon(Icons.edit_outlined),
                                  title: Text('Edit'),
                                ),
                              ),
                              PopupMenuItem(
                                value: 'delete',
                                enabled: delete != null,
                                child: ListTile(
                                  contentPadding: EdgeInsets.zero,
                                  leading: Icon(
                                    Icons.delete_outline,
                                    color: colors.error,
                                  ),
                                  title: Text(
                                    'Hapus',
                                    style: TextStyle(color: colors.error),
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ],
                      ),
                      LayoutBuilder(
                        builder: (context, constraints) {
                          final label = Row(
                            children: [
                              Icon(
                                income
                                    ? Icons.south_west_rounded
                                    : Icons.north_east_rounded,
                                size: 16,
                                color: colors.onSurfaceVariant,
                              ),
                              const SizedBox(width: 6),
                              Flexible(
                                child: Text(
                                  direction,
                                  style: theme.textTheme.bodySmall?.copyWith(
                                    color: colors.onSurfaceVariant,
                                  ),
                                ),
                              ),
                            ],
                          );
                          final money = Text(
                            amount,
                            style: theme.textTheme.titleLarge?.copyWith(
                              fontFeatures: stableDigits,
                              fontSize: 20,
                              fontWeight: FontWeight.w600,
                            ),
                          );
                          if (constraints.maxWidth < 300 ||
                              MediaQuery.textScalerOf(context).scale(16) > 21) {
                            return Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                label,
                                const SizedBox(height: 8),
                                money,
                              ],
                            );
                          }
                          return Row(
                            children: [
                              Expanded(child: label),
                              const SizedBox(width: 12),
                              Flexible(child: money),
                            ],
                          );
                        },
                      ),
                      const SizedBox(height: 10),
                      Text(
                        category,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: theme.textTheme.bodySmall?.copyWith(
                          color: colors.onSurfaceVariant,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        formatLedgerTime(
                          item['occurred_at'] as String?,
                          timezone,
                          time: true,
                        ),
                        style: theme.textTheme.bodySmall?.copyWith(
                          color: colors.onSurfaceVariant,
                        ),
                      ),
                      const SizedBox(height: 10),
                      Row(
                        children: [
                          Flexible(
                            child: Text(
                              expanded ? 'Tutup detail' : 'Lihat detail',
                              style: theme.textTheme.labelMedium?.copyWith(
                                color: colors.primary,
                              ),
                            ),
                          ),
                          const SizedBox(width: 4),
                          Icon(
                            expanded ? Icons.expand_less : Icons.expand_more,
                            size: 18,
                            color: colors.primary,
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
        ),
        if (expanded)
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                const Divider(height: 1),
                const SizedBox(height: 16),
                if (loading)
                  const UiSkeleton(
                    label: 'Memuat detail transaksi',
                    compact: true,
                  )
                else if (details == null)
                  const Text(
                    'Detail belum tersedia. Muat ulang untuk mencoba lagi.',
                  )
                else ...[
                  if (compact) ...[
                    Text('Jenis: $direction'),
                    Wrap(
                      spacing: 12,
                      children: [
                        TextButton.icon(
                          onPressed: edit,
                          icon: const Icon(Icons.edit_outlined, size: 18),
                          label: const Text('Edit'),
                        ),
                        TextButton.icon(
                          onPressed: delete,
                          icon: const Icon(Icons.delete_outline, size: 18),
                          label: const Text('Hapus'),
                        ),
                      ],
                    ),
                  ],
                  if (note.isNotEmpty) Text('Catatan: $note'),
                  Text('Kategori: $category'),
                  Text(
                    'Sumber: ${displayValue(details!['income_source'] as String?, fallback: 'Belum diketahui')}',
                  ),
                  Text(
                    'Penandaan: ${const {'mandatory': 'Wajib', 'flexible': 'Fleksibel', 'unspecified': 'Tidak ditentukan'}[details!['essentiality']] ?? 'Belum ditentukan'}',
                  ),
                  const SizedBox(height: 12),
                  Text('Keterkaitan jadwal', style: theme.textTheme.titleSmall),
                  if (links?.isEmpty == true)
                    const Text('Tidak ada realisasi tertaut.'),
                  for (final link in links ?? <Map<String, dynamic>>[])
                    Text(
                      '${link['occurrence_on']} · ${formatIdr(link['amount'] as String)}\nJadwal: ${link['schedule_id']}',
                      style: DefaultTextStyle.of(
                        context,
                      ).style.copyWith(fontFeatures: stableDigits),
                    ),
                ],
              ],
            ),
          ),
      ],
    );
    if (compact) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [content, const Divider(height: 1)],
      );
    }
    return UiSurface(
      margin: const EdgeInsets.only(bottom: 12),
      clipBehavior: Clip.antiAlias,
      child: content,
    );
  }
}
