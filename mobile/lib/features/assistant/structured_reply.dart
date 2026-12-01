import 'package:flutter/material.dart';

/// Display strings produced by the backend, never parsed financial prose or
/// client-side calculations. Malformed/unknown versions use the legacy reply.
class StructuredReply {
  const StructuredReply._({
    required this.kind,
    required this.title,
    required this.subtitle,
    required this.status,
    required this.columns,
    required this.rows,
    required this.explanation,
    required this.nextStep,
    required this.assumptions,
    required this.basis,
    required this.notice,
  });
  final String kind,
      title,
      subtitle,
      status,
      explanation,
      nextStep,
      basis,
      notice;
  final List<String> columns, assumptions;
  final List<({String label, List<String> values})> rows;

  static StructuredReply? tryParse(Object? value) {
    if (value is! Map<String, dynamic> || value['schema_version'] != '1') {
      return null;
    }
    const textFields = [
      'kind',
      'title',
      'subtitle',
      'status',
      'explanation',
      'next_step',
      'basis',
      'notice',
    ];
    if (textFields.any(
      (k) => value[k] is! String || (value[k] as String).length > 4000,
    )) {
      return null;
    }
    if (!const [
          'summary',
          'categories',
          'projection',
          'simulation',
        ].contains(value['kind']) ||
        !const [
          'recorded',
          'complete',
          'needs_review',
        ].contains(value['status']) ||
        (value['title'] as String).trim().isEmpty) {
      return null;
    }
    List<String>? strings(Object? input, int maximum) =>
        input is List &&
            input.length <= maximum &&
            input.every((v) => v is String && v.length <= 4000)
        ? input.cast<String>()
        : null;
    final columns = strings(value['columns'], 2);
    final assumptions = strings(value['assumptions'], 12);
    final rawRows = value['rows'];
    if (columns == null ||
        columns.isEmpty ||
        assumptions == null ||
        rawRows is! List ||
        rawRows.length > 24 ||
        (value['kind'] == 'simulation'
            ? columns.length != 2
            : columns.length != 1)) {
      return null;
    }
    final rows = <({String label, List<String> values})>[];
    for (final row in rawRows) {
      if (row is! Map<String, dynamic> || row['label'] is! String) return null;
      final values = strings(row['values'], columns.length);
      if (values == null || values.length != columns.length) return null;
      rows.add((label: row['label'] as String, values: values));
    }
    return StructuredReply._(
      kind: value['kind'] as String,
      title: value['title'] as String,
      subtitle: value['subtitle'] as String,
      status: value['status'] as String,
      columns: columns,
      rows: rows,
      explanation: value['explanation'] as String,
      nextStep: value['next_step'] as String,
      assumptions: assumptions,
      basis: value['basis'] as String,
      notice: value['notice'] as String,
    );
  }
}

class StructuredAssistantReply extends StatelessWidget {
  const StructuredAssistantReply({
    super.key,
    required this.reply,
    required this.messageId,
  });
  final StructuredReply reply;
  final String messageId;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final body = theme.textTheme.bodyLarge?.copyWith(height: 1.5);
    final muted = theme.textTheme.bodySmall?.copyWith(
      height: 1.5,
      color: theme.colorScheme.onSurfaceVariant,
    );
    Widget section(String title, String content) => Padding(
      padding: const EdgeInsets.only(top: 16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            title,
            style: theme.textTheme.titleSmall?.copyWith(
              fontWeight: FontWeight.w600,
            ),
          ),
          const SizedBox(height: 6),
          Text(content, style: body),
        ],
      ),
    );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          reply.title,
          style: theme.textTheme.titleLarge?.copyWith(
            fontWeight: FontWeight.w600,
            height: 1.3,
          ),
        ),
        if (reply.subtitle.isNotEmpty) ...[
          const SizedBox(height: 10),
          Text(reply.subtitle, style: body),
        ],
        if (reply.rows.isNotEmpty) ...[
          const SizedBox(height: 16),
          LayoutBuilder(
            builder: (context, constraints) {
              final stacked =
                  constraints.maxWidth <
                      (reply.columns.length == 1 ? 240 : 300) ||
                  MediaQuery.textScalerOf(context).scale(14) > 19 ||
                  reply.rows.any((row) => row.values.any((v) => v.length > 20));
              return Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 12,
                  vertical: 4,
                ),
                decoration: BoxDecoration(
                  color: theme.colorScheme.primaryContainer.withValues(
                    alpha: 0.35,
                  ),
                  borderRadius: BorderRadius.circular(14),
                ),
                child: stacked ? _stackedRows(context) : _table(context),
              );
            },
          ),
        ],
        if ((reply.kind == 'projection' || reply.kind == 'simulation') &&
            reply.rows.length > 4)
          ExpansionTile(
            title: const Text('Rincian per bulan'),
            tilePadding: EdgeInsets.zero,
            children: [
              for (final row in reply.rows.skip(4))
                ListTile(
                  title: Text(row.label),
                  subtitle: Text(
                    [
                      for (var i = 0; i < row.values.length; i++)
                        '${reply.columns[i]}: ${row.values[i]}',
                    ].join('\n'),
                  ),
                ),
            ],
          ),
        const SizedBox(height: 14),
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Icon(
              Icons.info_outline,
              size: 16,
              color: theme.colorScheme.onSurfaceVariant,
            ),
            const SizedBox(width: 6),
            Expanded(
              child: Text(switch (reply.status) {
                'complete' => 'Perkiraan bersyarat',
                'needs_review' => 'Data belum lengkap',
                _ => 'Data tercatat',
              }, style: muted),
            ),
          ],
        ),
        if (reply.explanation.isNotEmpty)
          section('Apa artinya?', reply.explanation),
        if (reply.nextStep.isNotEmpty)
          section('Langkah yang bisa dipertimbangkan', reply.nextStep),
        const SizedBox(height: 16),
        ExpansionTile(
          key: PageStorageKey('assistant-basis-$messageId'),
          title: const Text('Dasar perhitungan'),
          tilePadding: EdgeInsets.zero,
          childrenPadding: const EdgeInsets.only(bottom: 12),
          expandedCrossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(reply.basis, style: muted),
            for (final assumption in reply.assumptions)
              Padding(
                padding: const EdgeInsets.only(top: 8),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text('•  '),
                    Expanded(child: Text(assumption, style: body)),
                  ],
                ),
              ),
          ],
        ),
        const SizedBox(height: 10),
        Text(reply.notice, style: muted),
      ],
    );
  }

  Widget _table(BuildContext context) {
    final theme = Theme.of(context);
    Widget cell(String text, int column, {bool heading = false}) => Padding(
      padding: EdgeInsets.fromLTRB(column == 0 ? 0 : 8, 10, 0, 10),
      child: Text(
        text,
        textAlign: column == 0 ? TextAlign.left : TextAlign.right,
        style: heading
            ? theme.textTheme.bodySmall
            : theme.textTheme.bodyMedium?.copyWith(
                fontWeight: column > 0 ? FontWeight.w600 : FontWeight.w400,
                height: 1.5,
              ),
      ),
    );
    return Table(
      columnWidths: {0: const FlexColumnWidth(1.15)},
      defaultVerticalAlignment: TableCellVerticalAlignment.middle,
      border: TableBorder(
        horizontalInside: BorderSide(color: theme.dividerColor),
      ),
      children: [
        TableRow(
          children: [
            cell(
              reply.kind == 'summary' || reply.kind == 'categories'
                  ? 'Ringkasan'
                  : 'Perkiraan',
              0,
              heading: true,
            ),
            for (var i = 0; i < reply.columns.length; i++)
              cell(reply.columns[i], i + 1, heading: true),
          ],
        ),
        for (final row in reply.rows.take(
          reply.kind == 'projection' || reply.kind == 'simulation'
              ? 4
              : reply.rows.length,
        ))
          TableRow(
            children: [
              cell(row.label, 0),
              for (var i = 0; i < row.values.length; i++)
                cell(row.values[i], i + 1),
            ],
          ),
      ],
    );
  }

  Widget _stackedRows(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      for (final row in reply.rows.take(
        reply.kind == 'projection' || reply.kind == 'simulation'
            ? 4
            : reply.rows.length,
      ))
        Padding(
          padding: const EdgeInsets.only(bottom: 14),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(row.label, style: Theme.of(context).textTheme.titleSmall),
              for (var i = 0; i < row.values.length; i++)
                Padding(
                  padding: const EdgeInsets.only(top: 4),
                  child: Text(
                    '${reply.columns.length > 1 ? '${reply.columns[i]}: ' : ''}${row.values[i]}',
                    style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                      height: 1.5,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
            ],
          ),
        ),
    ],
  );
}
