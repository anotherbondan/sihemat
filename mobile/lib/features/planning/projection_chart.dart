import 'package:flutter/material.dart';
import 'package:flutter/foundation.dart';
import '../ledger/display_time.dart';
import '../ledger/ledger_repository.dart';

/// Plots server-computed daily balances. BigInt cents are converted to doubles
/// only as normalized pixel coordinates, never as financial results.
class ProjectionChart extends StatefulWidget {
  const ProjectionChart({super.key, required this.timeline});
  final List<Map<String, dynamic>> timeline;

  @override
  State<ProjectionChart> createState() => _ProjectionChartState();
}

class _ProjectionChartState extends State<ProjectionChart> {
  int? selected;

  @override
  void didUpdateWidget(ProjectionChart oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (!listEquals(oldWidget.timeline, widget.timeline)) selected = null;
  }

  @override
  Widget build(BuildContext context) {
    final days = widget.timeline;
    if (days.isEmpty) {
      return const Padding(
        padding: EdgeInsets.symmetric(vertical: 24),
        child: Text('Belum ada data harian untuk digambarkan.'),
      );
    }
    final index = (selected ?? days.length - 1).clamp(0, days.length - 1);
    final current = days[index];
    final values = days.map((d) => _cents(d['balance'] as String)).toList();
    var low = BigInt.zero, high = BigInt.zero;
    var lowLabel = '0.00', highLabel = '0.00';
    for (var i = 0; i < values.length; i++) {
      if (values[i] < low) {
        low = values[i];
        lowLabel = days[i]['balance'] as String;
      }
      if (values[i] > high) {
        high = values[i];
        highLabel = days[i]['balance'] as String;
      }
    }
    final colors = Theme.of(context).colorScheme;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const Text('Perkiraan saldo akhir harian'),
        const SizedBox(height: 12),
        Text(
          formatIdr(highLabel),
          style: Theme.of(context).textTheme.labelMedium,
        ),
        LayoutBuilder(
          builder: (context, constraints) {
            void select(double dx) {
              final fraction = ((dx - 8) / (constraints.maxWidth - 16)).clamp(
                0.0,
                1.0,
              );
              setState(() => selected = (fraction * (days.length - 1)).round());
            }

            return Semantics(
              label:
                  'Grafik perkiraan saldo, ${days.length} tanggal. Gunakan tombol tanggal untuk membaca nilai.',
              child: GestureDetector(
                key: const Key('projection-chart-plot'),
                behavior: HitTestBehavior.opaque,
                onTapDown: (event) => select(event.localPosition.dx),
                onHorizontalDragUpdate: (event) =>
                    select(event.localPosition.dx),
                child: SizedBox(
                  height: 200,
                  width: double.infinity,
                  child: CustomPaint(
                    painter: _BalancePainter(
                      values: values,
                      low: low,
                      high: high,
                      selected: index,
                      line: colors.primary,
                      grid: colors.outlineVariant,
                      background: colors.surface,
                    ),
                  ),
                ),
              ),
            );
          },
        ),
        Text(
          formatIdr(lowLabel),
          style: Theme.of(context).textTheme.labelMedium,
        ),
        const SizedBox(height: 8),
        Row(
          children: [
            Expanded(
              child: Text(
                formatLedgerDay(days.first['on'] as String),
                style: Theme.of(context).textTheme.bodySmall,
              ),
            ),
            Expanded(
              child: Text(
                formatLedgerDay(days.last['on'] as String),
                textAlign: TextAlign.end,
                style: Theme.of(context).textTheme.bodySmall,
              ),
            ),
          ],
        ),
        const SizedBox(height: 16),
        Semantics(
          liveRegion: true,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(formatLedgerDay(current['on'] as String)),
              Text(
                formatIdr(current['balance'] as String),
                key: const Key('projection-selected-balance'),
                style: Theme.of(
                  context,
                ).textTheme.titleLarge?.copyWith(fontWeight: FontWeight.w600),
              ),
            ],
          ),
        ),
        Row(
          children: [
            Expanded(
              child: Text(
                'Sentuh grafik untuk detail.',
                style: Theme.of(context).textTheme.bodySmall,
              ),
            ),
            IconButton(
              tooltip: 'Tanggal sebelumnya',
              onPressed: index == 0
                  ? null
                  : () => setState(() => selected = index - 1),
              icon: const Icon(Icons.chevron_left),
            ),
            IconButton(
              tooltip: 'Tanggal berikutnya',
              onPressed: index == days.length - 1
                  ? null
                  : () => setState(() => selected = index + 1),
              icon: const Icon(Icons.chevron_right),
            ),
          ],
        ),
        const Text('Garis putus-putus menandai saldo Rp0.'),
      ],
    );
  }
}

BigInt _cents(String value) => BigInt.parse(value.replaceFirst('.', ''));

class _BalancePainter extends CustomPainter {
  _BalancePainter({
    required this.values,
    required this.low,
    required this.high,
    required this.selected,
    required this.line,
    required this.grid,
    required this.background,
  });
  final List<BigInt> values;
  final BigInt low, high;
  final int selected;
  final Color line, grid, background;

  @override
  void paint(Canvas canvas, Size size) {
    const inset = 8.0;
    final width = size.width - inset * 2, height = size.height - inset * 2;
    final span = high == low ? BigInt.one : high - low;
    double y(BigInt value) => high == low
        ? size.height / 2
        : inset + (high - value).toDouble() / span.toDouble() * height;
    double x(int i) => values.length == 1
        ? size.width / 2
        : inset + i / (values.length - 1) * width;
    final gridPaint = Paint()
      ..color = grid
      ..strokeWidth = 1;
    for (final fraction in [0.0, 0.5, 1.0]) {
      final dy = inset + height * fraction;
      canvas.drawLine(
        Offset(inset, dy),
        Offset(size.width - inset, dy),
        gridPaint,
      );
    }
    // Include zero in the visual extent so deficits remain below the zero line.
    final zero = y(BigInt.zero);
    final zeroPaint = Paint()
      ..color = line.withValues(alpha: 0.6)
      ..strokeWidth = 1;
    for (var dx = inset; dx < size.width - inset; dx += 8) {
      canvas.drawLine(
        Offset(dx, zero),
        Offset((dx + 4).clamp(inset, size.width - inset), zero),
        zeroPaint,
      );
    }
    final path = Path()..moveTo(x(0), y(values.first));
    for (var i = 1; i < values.length; i++) {
      path.lineTo(x(i), y(values[i]));
    }
    final area = Path.from(path)
      ..lineTo(x(values.length - 1), zero)
      ..lineTo(x(0), zero)
      ..close();
    canvas.drawPath(
      area,
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [line.withValues(alpha: 0.14), line.withValues(alpha: 0.015)],
        ).createShader(Offset.zero & size),
    );
    canvas.drawPath(
      path,
      Paint()
        ..color = line
        ..strokeWidth = 2.5
        ..strokeJoin = StrokeJoin.round
        ..style = PaintingStyle.stroke,
    );
    final point = Offset(x(selected), y(values[selected]));
    canvas.drawLine(
      Offset(point.dx, inset),
      Offset(point.dx, size.height - inset),
      gridPaint,
    );
    canvas.drawCircle(point, 5, Paint()..color = background);
    canvas.drawCircle(point, 4, Paint()..color = line);
  }

  @override
  bool shouldRepaint(_BalancePainter old) =>
      old.values != values ||
      old.selected != selected ||
      old.line != line ||
      old.grid != grid ||
      old.background != background;
}
