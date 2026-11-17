import '../../ui/interaction.dart';
import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import '../ledger/display_time.dart';
import '../ledger/ledger_repository.dart';
import '../../ui/theme.dart';

String chartMoney(String value) =>
    formatIdr(value).replaceFirst(RegExp(r',00$'), '');
BigInt _cents(String value) => BigInt.parse(value.replaceFirst('.', ''));
String _day(String value) =>
    formatLedgerDay(value).replaceFirst(RegExp(r' \d{4}$'), '');
String _compact(BigInt cents) {
  final n = cents.abs();
  for (final unit in [
    (100000000000000, 'T'),
    (100000000000, 'M'),
    (100000000, 'jt'),
    (100000, 'rb'),
  ]) {
    final divisor = BigInt.from(unit.$1);
    if (n >= divisor) {
      final fraction = ((n % divisor) * BigInt.from(100) ~/ divisor)
          .toString()
          .padLeft(2, '0')
          .replaceFirst(RegExp(r'0+$'), '');
      return '${cents.isNegative ? '-' : ''}Rp${n ~/ divisor}${fraction.isEmpty ? '' : ',$fraction'} ${unit.$2}';
    }
  }
  return chartMoney(
    '${cents.isNegative ? '-' : ''}${n ~/ BigInt.from(100)}.${(n % BigInt.from(100)).toString().padLeft(2, '0')}',
  );
}

/// Financial values and changes come from the server. BigInt normalization here
/// only determines chart pixels and display labels, never forecast results.
class ProjectionChart extends StatefulWidget {
  const ProjectionChart({
    super.key,
    required this.timeline,
    this.history = const [],
    this.minimumBalance,
    this.minimumOn,
    this.maximumOn,
    this.safeBalance,
    this.occurrences = const [],
    this.initialWindow,
    this.compact = false,
    this.comparison = const [],
  });
  final List<Map<String, dynamic>> timeline, history, occurrences;
  final String? minimumBalance, minimumOn, maximumOn, safeBalance;
  final int? initialWindow;
  final bool compact;
  final List<Map<String, dynamic>> comparison;
  @override
  State<ProjectionChart> createState() => _ProjectionChartState();
}

class _ProjectionChartState extends State<ProjectionChart> {
  final chartFocus = FocusNode();
  @override
  void dispose() {
    chartFocus.dispose();
    super.dispose();
  }

  int? selected, window;
  bool showAllEvents = false;
  @override
  void initState() {
    super.initState();
    window = widget.initialWindow;
  }

  bool interacted = false;
  @override
  void didUpdateWidget(ProjectionChart oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (!listEquals(oldWidget.timeline, widget.timeline) ||
        !listEquals(oldWidget.history, widget.history)) {
      selected = null;
      interacted = false;
    }
  }

  void info() {
    FocusManager.instance.primaryFocus?.unfocus();
    showModalBottomSheet<void>(
      context: context,
      showDragHandle: true,
      builder: (context) => SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(24, 0, 24, 24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Membaca proyeksi',
                style: Theme.of(context).textTheme.titleLarge,
              ),
              const SizedBox(height: 12),
              const Text(
                'Garis solid adalah history transaksi tercatat. Garis putus-putus adalah proyeksi bersyarat dari jadwal terkonfirmasi.',
              ),
              const SizedBox(height: 12),
              const Text(
                'Hari acuan memisahkan keduanya. Saldo pada hari tersebut hanya mencakup transaksi sampai waktu perhitungan, bukan sampai akhir hari.',
              ),
              const SizedBox(height: 12),
              const Text(
                '7, 14 dan 30 hari memperbesar tampilan di sekitar hari acuan. Lihat seluruh horizon menampilkan semua tanggal. Sumbu saldo menyesuaikan data yang terlihat; garis Rp0 atau batas aman muncul bila berada dalam rentang.',
              ),
            ],
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final all = [...widget.history, ...widget.timeline];
    if (all.isEmpty) {
      return const Padding(
        padding: EdgeInsets.symmetric(vertical: 24),
        child: Text('Belum ada data harian untuk digambarkan.'),
      );
    }
    final reference = widget.history.isEmpty
        ? DateTime.parse(
            all.first['on'] as String,
          ).subtract(const Duration(days: 1))
        : DateTime.parse(widget.history.last['on'] as String);
    final before = window == null ? 0 : (window! - 1) ~/ 2;
    final after = window == null
        ? 0
        : widget.history.isEmpty
        ? window!
        : window! ~/ 2;
    final days = window == null
        ? all
        : all.where((d) {
            final offset = DateTime.parse(
              d['on'] as String,
            ).difference(reference).inDays;
            return offset >= -before && offset <= after;
          }).toList();
    final index = (selected ?? days.length - 1).clamp(0, days.length - 1);
    final current = days[index];
    final comparisonByDate = {
      for (final d in widget.comparison) d['on'] as String: d,
    };
    final comparisonDays = days.map((d) => comparisonByDate[d['on']]).toList();
    final boundary = days.lastIndexWhere(
      (d) => DateTime.parse(
        d['on'] as String,
      ).isBefore(reference.add(const Duration(days: 1))),
    );
    final change = current['daily_change'] as String?;
    final colors = Theme.of(context).colorScheme;
    final events =
        widget.occurrences
            .where((o) => o['remaining'] != '0.00' && o['closed'] != true)
            .toList()
          ..sort(
            (a, b) => (a['due_on'] as String).compareTo(b['due_on'] as String),
          );
    String? eventOn(String? date) {
      if (date == null) return null;
      final matches = events.where((o) => o['due_on'] == date);
      return matches.isEmpty
          ? null
          : displayValue(
              matches.first['source'] as String?,
              fallback: 'Jadwal terkonfirmasi',
            );
    }

    void choose(int i) {
      final next = i.clamp(0, days.length - 1);
      if (selected != next) AndroidFeedback.selection();
      setState(() {
        selected = next;
        interacted = true;
      });
    }

    Widget eventTile(Map<String, dynamic> event) => Container(
      padding: const EdgeInsets.symmetric(vertical: 12),
      decoration: const BoxDecoration(
        border: Border(top: BorderSide(color: Color(0xFFEEE7EA))),
      ),
      child: LayoutBuilder(
        builder: (context, constraints) => Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    displayValue(
                      event['source'] as String?,
                      fallback: 'Jadwal terkonfirmasi',
                    ),
                    style: const TextStyle(fontWeight: FontWeight.w500),
                  ),
                  const SizedBox(height: 3),
                  Text(
                    _day(event['due_on'] as String),
                    style: Theme.of(context).textTheme.bodySmall,
                  ),
                  if (MediaQuery.textScalerOf(context).scale(14) > 20)
                    Text(
                      '${event['kind'] == 'income' ? '+' : '−'}${chartMoney(event['remaining'] as String)}',
                      style: DefaultTextStyle.of(
                        context,
                      ).style.copyWith(fontFeatures: stableDigits),
                    ),
                ],
              ),
            ),
            if (MediaQuery.textScalerOf(context).scale(14) <= 20)
              Flexible(
                fit: FlexFit.tight,
                child: Text(
                  '${event['kind'] == 'income' ? '+' : '−'}${chartMoney(event['remaining'] as String)}',
                  textAlign: TextAlign.end,
                  style: const TextStyle(
                    fontFeatures: stableDigits,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
          ],
        ),
      ),
    );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Semantics(
          liveRegion: true,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                '${index <= boundary ? 'History' : 'Proyeksi'} · ${_day(current['on'] as String)}',
              ),
              Text(
                chartMoney(current['balance'] as String),
                key: const Key('projection-selected-balance'),
                style: Theme.of(context).textTheme.headlineMedium?.copyWith(
                  fontFeatures: stableDigits,
                  fontWeight: FontWeight.w700,
                ),
              ),
              if (change != null)
                Text(
                  '${change.startsWith('-') ? '−' : '+'}${chartMoney(change.replaceFirst('-', ''))} ${current['on'] == widget.history.lastOrNull?['on'] ? 'sampai waktu acuan' : 'dari ${_day(DateTime.parse(current['on'] as String).subtract(const Duration(days: 1)).toIso8601String().substring(0, 10))}'}',
                  style: const TextStyle(
                    fontFeatures: stableDigits,
                    fontSize: 14,
                  ),
                ),
              if (widget.comparison.isNotEmpty &&
                  comparisonByDate[current['on']] != null)
                Text(
                  'Jadwal saat ini: ${chartMoney(comparisonByDate[current['on']]!['balance'] as String)}',
                  style: Theme.of(
                    context,
                  ).textTheme.bodySmall?.copyWith(fontFeatures: stableDigits),
                ),
            ],
          ),
        ),
        const SizedBox(height: 18),
        LayoutBuilder(
          builder: (context, constraints) {
            // Axis gutters are shared by drawing, ticks, crosshair and hit testing.
            const left = 8.0, right = 62.0;
            return Focus(
              focusNode: chartFocus,
              onKeyEvent: (node, event) {
                if (event is KeyDownEvent &&
                    (event.logicalKey == LogicalKeyboardKey.arrowLeft ||
                        event.logicalKey == LogicalKeyboardKey.arrowRight)) {
                  choose(
                    index +
                        (event.logicalKey == LogicalKeyboardKey.arrowLeft
                            ? -1
                            : 1),
                  );
                  return KeyEventResult.handled;
                }
                return KeyEventResult.ignored;
              },
              child: Semantics(
                key: const Key('projection-chart-semantics'),
                label: widget.comparison.isEmpty
                    ? 'Grafik saldo, solid history, putus-putus proyeksi'
                    : 'Grafik perbandingan, abu-abu jadwal saat ini, marun putus-putus skenario',
                value:
                    '${_day(current['on'] as String)}, ${chartMoney(current['balance'] as String)}',
                increasedValue: index < days.length - 1
                    ? '${_day(days[index + 1]['on'] as String)}, ${chartMoney(days[index + 1]['balance'] as String)}'
                    : null,
                decreasedValue: index > 0
                    ? '${_day(days[index - 1]['on'] as String)}, ${chartMoney(days[index - 1]['balance'] as String)}'
                    : null,
                onIncrease: index < days.length - 1
                    ? () => choose(index + 1)
                    : null,
                onDecrease: index > 0 ? () => choose(index - 1) : null,
                child: GestureDetector(
                  key: const Key('projection-chart-plot'),
                  behavior: HitTestBehavior.opaque,
                  onTapDown: (e) {
                    chartFocus.requestFocus();
                    choose(
                      (((e.localPosition.dx - left) /
                                      (constraints.maxWidth - left - right))
                                  .clamp(0.0, 1.0) *
                              (days.length - 1))
                          .round(),
                    );
                  },
                  onHorizontalDragUpdate: (e) => choose(
                    (((e.localPosition.dx - left) /
                                    (constraints.maxWidth - left - right))
                                .clamp(0.0, 1.0) *
                            (days.length - 1))
                        .round(),
                  ),
                  child: SizedBox(
                    height:
                        236 +
                        (MediaQuery.textScalerOf(context).scale(14) - 14) * 4,
                    width: double.infinity,
                    child: CustomPaint(
                      painter: _BalancePainter(
                        days: days,
                        selected: index,
                        boundary: boundary,
                        showTooltip: interacted,
                        color: hebatPrimary,
                        grid: const Color(0xFFD2C4C8),
                        ink: colors.onSurfaceVariant,
                        background: colors.surface,
                        safe: widget.safeBalance,
                        textDirection: Directionality.of(context),
                        textScaler: MediaQuery.textScalerOf(context),
                        annotations: {
                          for (final event in events.take(3))
                            event['due_on'] as String: displayValue(
                              event['source'] as String?,
                              fallback: 'Jadwal terkonfirmasi',
                            ),
                          if (eventOn(widget.minimumOn) case final String label)
                            widget.minimumOn!: label,
                          if (eventOn(widget.maximumOn) case final String label)
                            widget.maximumOn!: label,
                        },
                        comparison: comparisonDays,
                        stepped: widget.compact,
                      ),
                    ),
                  ),
                ),
              ),
            );
          },
        ),
        if (widget.compact)
          Wrap(
            spacing: 16,
            runSpacing: 8,
            children: [
              _ProjectionLegend(
                label: 'Jadwal saat ini',
                dashed: widget.comparison.isEmpty,
                color: widget.comparison.isEmpty
                    ? hebatPrimary
                    : colors.onSurfaceVariant,
              ),
              if (widget.comparison.isNotEmpty)
                const _ProjectionLegend(
                  label: 'Dengan simulasi',
                  dashed: true,
                  color: hebatPrimary,
                ),
            ],
          ),
        if (!widget.compact) ...[
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: Text(
                  widget.minimumBalance == null
                      ? 'Garis putus-putus adalah proyeksi bersyarat.'
                      : 'Saldo terendah ${_compact(_cents(widget.minimumBalance!))}${widget.minimumOn == null ? '' : ' pada ${_day(widget.minimumOn!)}'}. Garis putus-putus adalah proyeksi bersyarat.',
                  style: Theme.of(context).textTheme.bodySmall,
                ),
              ),
              IconButton(
                tooltip: 'Tentang grafik',
                onPressed: info,
                icon: const Icon(Icons.info_outline, size: 20),
                constraints: const BoxConstraints(minWidth: 44, minHeight: 44),
              ),
            ],
          ),
          const SizedBox(height: 16),
          Container(
            padding: const EdgeInsets.all(3),
            decoration: BoxDecoration(
              color: const Color(0xFFF4EFF1),
              borderRadius: BorderRadius.circular(14),
            ),
            child: Row(
              children: [
                for (final option in [7, 14, 30])
                  Expanded(
                    child: TextButton(
                      style: TextButton.styleFrom(
                        minimumSize: const Size(0, 44),
                        padding: const EdgeInsets.symmetric(horizontal: 4),
                        backgroundColor: window == option
                            ? colors.surface
                            : Colors.transparent,
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(11),
                        ),
                      ),
                      onPressed: () => setState(() {
                        window = option;
                        selected = null;
                        interacted = false;
                      }),
                      child: Text(
                        '$option hari',
                        style: TextStyle(
                          fontWeight: window == option
                              ? FontWeight.w700
                              : FontWeight.w500,
                        ),
                      ),
                    ),
                  ),
              ],
            ),
          ),
          const SizedBox(height: 16),
          Row(
            children: [
              Expanded(
                flex: 3,
                child: Text(
                  'Terjadwal sampai ${_day(days.last['on'] as String)}',
                  style: Theme.of(
                    context,
                  ).textTheme.titleSmall?.copyWith(fontWeight: FontWeight.w700),
                ),
              ),
              Flexible(
                flex: 2,
                child: TextButton(
                  onPressed: events.isEmpty
                      ? null
                      : () => setState(() => showAllEvents = !showAllEvents),
                  child: Text(showAllEvents ? 'Ringkas' : 'Lihat semua'),
                ),
              ),
            ],
          ),
          for (final event
              in events
                  .where(
                    (e) =>
                        showAllEvents ||
                        (e['due_on'] as String).compareTo(
                              days.last['on'] as String,
                            ) <=
                            0,
                  )
                  .take(showAllEvents ? events.length : 3))
            eventTile(event),
          if (events.isEmpty)
            const Padding(
              padding: EdgeInsets.symmetric(vertical: 12),
              child: Text(
                'Belum ada jadwal bernominal yang menjelaskan perubahan proyeksi.',
              ),
            ),
          Align(
            alignment: Alignment.centerLeft,
            child: TextButton(
              onPressed: () => setState(() {
                window = null;
                selected = null;
                interacted = false;
              }),
              child: const Text('Lihat seluruh horizon'),
            ),
          ),
        ],
      ],
    );
  }
}

class _BalancePainter extends CustomPainter {
  _BalancePainter({
    required this.days,
    required this.selected,
    required this.boundary,
    required this.showTooltip,
    required this.color,
    required this.grid,
    required this.ink,
    required this.background,
    required this.safe,
    required this.textDirection,
    required this.textScaler,
    required this.annotations,
    this.comparison = const [],
    this.stepped = false,
  });
  final List<Map<String, dynamic>> days;
  final int selected, boundary;
  final bool showTooltip;
  final Color color, grid, ink, background;
  final String? safe;
  final TextDirection textDirection;
  final TextScaler textScaler;
  final Map<String, String> annotations;
  final List<Map<String, dynamic>?> comparison;
  final bool stepped;

  @override
  void paint(Canvas canvas, Size size) {
    final plot = Rect.fromLTRB(8, 20, size.width - 62, size.height - 36);
    final values = days.map((d) => _cents(d['balance'] as String)).toList();
    final scaleValues = [
      ...values,
      for (final d in comparison)
        if (d != null) _cents(d['balance'] as String),
    ];
    final min = scaleValues.reduce((a, b) => a < b ? a : b),
        max = scaleValues.reduce((a, b) => a > b ? a : b);
    final span = max - min;
    var pad = span == BigInt.zero
        ? max.abs() ~/ BigInt.from(10)
        : span ~/ BigInt.from(10);
    if (pad < BigInt.one) pad = BigInt.one;
    if (span == BigInt.zero && pad < BigInt.from(100)) pad = BigInt.from(100);
    final low = min - pad, high = max + pad;
    double y(BigInt v) =>
        plot.top +
        (high - v).toDouble() / (high - low).toDouble() * plot.height;
    double x(int i) => values.length == 1
        ? plot.center.dx
        : plot.left + i / (values.length - 1) * plot.width;
    TextPainter label(
      String text, {
      double width = 70,
      Color? tint,
      double fontSize = 12,
    }) => TextPainter(
      text: TextSpan(
        text: text,
        style: TextStyle(
          color: tint ?? ink,
          fontSize: fontSize,
          fontFamily: 'GeistSans',
        ),
      ),
      textDirection: textDirection,
      textScaler: textScaler,
      maxLines: 1,
      ellipsis: '…',
    )..layout(maxWidth: width);
    void dashed(Offset a, Offset b, Paint paint) {
      final length = (b - a).distance;
      if (length == 0) return;
      for (double d = 0; d < length; d += 10) {
        canvas.drawLine(
          a + (b - a) * (d / length),
          a + (b - a) * (math.min(d + 5, length) / length),
          paint,
        );
      }
    }

    final gridPaint = Paint()
      ..color = grid
      ..strokeWidth = 1;
    for (final tick in [high, low + (high - low) ~/ BigInt.two, low]) {
      final dy = y(tick);
      canvas.drawLine(Offset(plot.left, dy), Offset(plot.right, dy), gridPaint);
      final t = label(_compact(tick), width: 62);
      t.paint(canvas, Offset(size.width - t.width, dy - t.height / 2));
    }
    final zero = BigInt.zero;
    if (low <= zero && high >= zero) {
      dashed(
        Offset(plot.left, y(zero)),
        Offset(plot.right, y(zero)),
        Paint()
          ..color = ink
          ..strokeWidth = 1,
      );
      final t = label('Rp0');
      t.paint(canvas, Offset(plot.left + 4, y(zero) - t.height - 3));
    }
    if (safe != null) {
      final threshold = _cents(safe!);
      if (threshold >= low && threshold <= high) {
        dashed(
          Offset(plot.left, y(threshold)),
          Offset(plot.right, y(threshold)),
          Paint()
            ..color = ink
            ..strokeWidth = 1,
        );
        final t = label('Batas aman', width: 100);
        t.paint(
          canvas,
          Offset(plot.right - t.width, y(threshold) - t.height - 3),
        );
      }
    }
    final path = Path()..moveTo(x(0), y(values.first));
    for (var i = 1; i < values.length; i++) {
      if (stepped) path.lineTo(x(i), y(values[i - 1]));
      path.lineTo(x(i), y(values[i]));
    }
    final area = Path.from(path)
      ..lineTo(x(values.length - 1), plot.bottom)
      ..lineTo(x(0), plot.bottom)
      ..close();
    canvas.drawPath(
      area,
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [
            color.withValues(alpha: 0.10),
            color.withValues(alpha: 0.005),
          ],
        ).createShader(plot),
    );
    final stroke = Paint()
      ..color = color
      ..strokeWidth = 3
      ..strokeJoin = StrokeJoin.round
      ..strokeCap = StrokeCap.round;
    if (comparison.isNotEmpty) {
      final baseline = Path();
      var connected = false;
      for (var i = 0; i < comparison.length; i++) {
        final d = comparison[i];
        if (d == null) {
          connected = false;
          continue;
        }
        final dy = y(_cents(d['balance'] as String));
        if (connected) {
          if (stepped) {
            baseline.lineTo(
              x(i),
              y(_cents(comparison[i - 1]!['balance'] as String)),
            );
          }
          baseline.lineTo(x(i), dy);
        } else {
          baseline.moveTo(x(i), dy);
        }
        connected = true;
      }
      canvas.drawPath(
        baseline,
        Paint()
          ..color = ink.withValues(alpha: 0.65)
          ..strokeWidth = 2
          ..style = PaintingStyle.stroke,
      );
    }
    // Dash the entire future path continuously, including across daily vertices.
    if (boundary >= 0) {
      final history = Path()..moveTo(x(0), y(values.first));
      for (var i = 1; i <= boundary; i++) {
        if (stepped) history.lineTo(x(i), y(values[i - 1]));
        history.lineTo(x(i), y(values[i]));
      }
      canvas.drawPath(history, stroke..style = PaintingStyle.stroke);
    }
    final futureStart = math.max(boundary, 0);
    final future = Path()..moveTo(x(futureStart), y(values[futureStart]));
    for (var i = futureStart + 1; i < values.length; i++) {
      if (stepped) future.lineTo(x(i), y(values[i - 1]));
      future.lineTo(x(i), y(values[i]));
    }
    for (final metric in future.computeMetrics()) {
      for (double d = 0; d < metric.length; d += 12) {
        canvas.drawPath(
          metric.extractPath(d, math.min(d + 6, metric.length)),
          stroke..style = PaintingStyle.stroke,
        );
      }
    }
    if (boundary >= 0) {
      dashed(
        Offset(x(boundary), plot.top),
        Offset(x(boundary), plot.bottom),
        gridPaint,
      );
      for (final pair in [
        ('Riwayat', x(boundary) - 6, true),
        ('Proyeksi', x(boundary) + 6, false),
      ]) {
        final t = label(pair.$1, width: 65, tint: color);
        final dx = pair.$3 ? pair.$2 - t.width : pair.$2;
        if (dx >= plot.left && dx + t.width <= plot.right) {
          t.paint(canvas, Offset(dx, plot.bottom - t.height - 5));
        }
      }
    }

    // Date labels share plot gutters; include reference day without collisions.
    final candidates = <int>{0, values.length - 1, if (boundary >= 0) boundary};
    final step = values.length <= 16
        ? 3
        : math.max(1, ((values.length - 1) / 3).ceil());
    for (var i = step; i < values.length - 1; i += step) {
      candidates.add(i);
    }
    final order = [
      if (boundary >= 0) boundary,
      0,
      values.length - 1,
      ...candidates,
    ];
    final occupied = <Rect>[];
    for (final i in order.toSet()) {
      final t = label(_day(days[i]['on'] as String), width: 65);
      final dx = (x(i) - t.width / 2).clamp(plot.left, plot.right - t.width);
      final rect = Rect.fromLTWH(
        dx - 4,
        plot.bottom + 12,
        t.width + 8,
        t.height,
      );
      if (occupied.any((r) => r.overlaps(rect))) continue;
      occupied.add(rect);
      t.paint(canvas, Offset(dx, plot.bottom + 12));
    }
    for (var i = 0; i < days.length; i++) {
      final text = annotations[days[i]['on']];
      if (text == null || (showTooltip && i == selected)) continue;
      final t = label(text, width: 100, tint: color);
      final dx = (x(i) - t.width / 2).clamp(plot.left, plot.right - t.width);
      final dy = (y(values[i]) - t.height - 10).clamp(
        plot.top + 2,
        plot.bottom - t.height,
      );
      canvas.drawRRect(
        RRect.fromRectAndRadius(
          Rect.fromLTWH(dx - 3, dy - 2, t.width + 6, t.height + 4),
          const Radius.circular(3),
        ),
        Paint()..color = background.withValues(alpha: 0.94),
      );
      t.paint(canvas, Offset(dx, dy));
    }
    if (showTooltip) {
      dashed(
        Offset(x(selected), plot.top),
        Offset(x(selected), plot.bottom),
        gridPaint,
      );
      final t = label(
        '${_day(days[selected]['on'] as String)} · ${_compact(values[selected])}',
        width: 155,
        tint: color,
        fontSize: 12,
      );
      final dx = (x(selected) - t.width / 2).clamp(
        plot.left,
        plot.right - t.width,
      );
      final dy = (y(values[selected]) - t.height - 18).clamp(
        plot.top + 2,
        plot.bottom - t.height - 4,
      );
      canvas.drawRRect(
        RRect.fromRectAndRadius(
          Rect.fromLTWH(dx - 7, dy - 5, t.width + 14, t.height + 10),
          const Radius.circular(6),
        ),
        Paint()..color = background,
      );
      t.paint(canvas, Offset(dx, dy));
    }
    if (selected < comparison.length && comparison[selected] != null) {
      canvas.drawCircle(
        Offset(
          x(selected),
          y(_cents(comparison[selected]!['balance'] as String)),
        ),
        4,
        Paint()..color = ink,
      );
    }
    for (final i in {
      selected,
      if (boundary >= 0) boundary,
      for (var j = 0; j < days.length; j++)
        if (annotations.containsKey(days[j]['on'])) j,
    }) {
      canvas.drawCircle(
        Offset(x(i), y(values[i])),
        5,
        Paint()..color = background,
      );
      canvas.drawCircle(
        Offset(x(i), y(values[i])),
        4,
        Paint()
          ..color = color
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2,
      );
    }
  }

  @override
  bool shouldRepaint(_BalancePainter old) => true;
}

class _ProjectionLegend extends StatelessWidget {
  const _ProjectionLegend({
    required this.label,
    required this.dashed,
    required this.color,
  });
  final String label;
  final bool dashed;
  final Color color;
  @override
  Widget build(BuildContext context) => Row(
    mainAxisSize: MainAxisSize.min,
    children: [
      ExcludeSemantics(
        child: SizedBox(
          width: 18,
          child: Row(
            children: [
              for (var i = 0; i < (dashed ? 3 : 1); i++)
                Expanded(
                  child: Container(
                    height: 2,
                    margin: EdgeInsets.only(right: dashed ? 2 : 0),
                    color: color,
                  ),
                ),
            ],
          ),
        ),
      ),
      const SizedBox(width: 6),
      Flexible(
        child: Text(label, style: Theme.of(context).textTheme.bodySmall),
      ),
    ],
  );
}
