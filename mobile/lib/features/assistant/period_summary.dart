import '../../ui/interaction.dart';
import 'package:flutter/material.dart';
import '../ledger/display_time.dart';
import '../ledger/ledger_repository.dart';
import 'structured_reply.dart';

/// Formats the stored snapshot only; never recomputes financial values.
class PeriodSummary extends StatelessWidget {
  const PeriodSummary({
    super.key,
    required this.data,
    required this.messageId,
    this.reply,
  });
  final Map<String, dynamic> data;
  final String messageId;
  final StructuredReply? reply;

  @override
  Widget build(BuildContext context) {
    final view =
        reply ??
        StructuredReply.tryParse({
          'schema_version': '1',
          'kind': 'summary',
          'title': 'Ringkasan keuangan periode ini',
          'subtitle':
              '${formatLedgerDay(data['period_start'] as String)}–${formatLedgerDay(data['period_end'] as String)}',
          'status': data['partial_coverage'] == true
              ? 'needs_review'
              : 'recorded',
          'columns': ['Jumlah'],
          'rows': [
            for (final entry in {
              'Saldo tercatat': 'recorded_balance',
              'Pemasukan periode ini': 'income',
              'Pengeluaran periode ini': 'expense',
            }.entries)
              {
                'label': entry.key,
                'values': [formatIdr(data[entry.value] as String)],
              },
          ],
          'explanation': data['partial_coverage'] == true
              ? 'Data hanya tersedia sejak saldo awal, bukan seluruh periode.'
              : '',
          'next_step': '',
          'assumptions': <String>[],
          'basis':
              'Acuan ${formatLedgerTime(data['as_of'] as String, data['timezone'] as String, time: true)} (${data['timezone']}).',
          'notice': 'Data terkonfirmasi saat pertanyaan dikirim.',
        });
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        StructuredAssistantReply(reply: view!, messageId: messageId),
        ExpansionTile(
          key: PageStorageKey('categories-$messageId'),
          tilePadding: EdgeInsets.zero,
          title: const Text('Rincian kategori'),
          children: [
            if ((data['categories'] as List).isEmpty)
              const Text('Belum ada transaksi dalam periode ini.'),
            for (final category in data['categories'] as List)
              Padding(
                padding: const EdgeInsets.only(bottom: 12),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      displayValue(
                        category['category'] as String?,
                        fallback: 'Tanpa kategori',
                      ),
                      style: Theme.of(context).textTheme.titleSmall,
                    ),
                    Text(
                      'Pemasukan: ${formatIdr(category['income'] as String)}',
                      style: DefaultTextStyle.of(
                        context,
                      ).style.copyWith(fontFeatures: stableDigits),
                    ),
                    Text(
                      'Pengeluaran: ${formatIdr(category['expense'] as String)}',
                      style: DefaultTextStyle.of(
                        context,
                      ).style.copyWith(fontFeatures: stableDigits),
                    ),
                  ],
                ),
              ),
          ],
        ),
      ],
    );
  }
}
