import 'package:flutter/material.dart';

const _wibOffset = Duration(hours: 7);

DateTime? parseEffectiveTime(String value) {
  final match = RegExp(
    r'^(\d{4})-(\d{2})-(\d{2})T(\d{2}):(\d{2}):(\d{2})(?:\.\d{1,6})?(Z|[+-]\d{2}:\d{2})$',
  ).firstMatch(value.trim());
  if (match == null) return null;
  final parts = [for (var i = 1; i <= 6; i++) int.parse(match[i]!)];
  final date = DateTime.utc(parts[0], parts[1], parts[2]);
  if (parts[0] < 1 ||
      date.year != parts[0] ||
      date.month != parts[1] ||
      date.day != parts[2] ||
      parts[3] > 23 ||
      parts[4] > 59 ||
      parts[5] > 59) {
    return null;
  }
  final offset = match[7]!;
  if (offset != 'Z' &&
      (int.parse(offset.substring(1, 3)) > 23 ||
          int.parse(offset.substring(4, 6)) > 59)) {
    return null;
  }
  return DateTime.tryParse(value.trim());
}

/// These UTC-flagged components represent the WIB wall clock, never device time.
DateTime _wibWallTime(DateTime instant) => instant.toUtc().add(_wibOffset);

String _wallTimeIso(DateTime wall) =>
    wall.toIso8601String().replaceFirst(RegExp(r'Z$'), '+07:00');

String effectiveTimeIso(DateTime instant) =>
    _wallTimeIso(_wibWallTime(instant));

String formatEffectiveTime(String value) {
  final instant = parseEffectiveTime(value);
  if (instant == null) return '';
  final wall = _wibWallTime(instant);
  String two(int n) => n.toString().padLeft(2, '0');
  return '${two(wall.day)}/${two(wall.month)}/${wall.year.toString().padLeft(4, '0')} '
      '${two(wall.hour)}:${two(wall.minute)}:${two(wall.second)} WIB';
}

class EffectiveTimeField extends StatefulWidget {
  const EffectiveTimeField({
    super.key,
    required this.controller,
    this.enabled = true,
    this.errorText,
  });

  final TextEditingController controller;
  final bool enabled;
  final String? errorText;

  @override
  State<EffectiveTimeField> createState() => _EffectiveTimeFieldState();
}

class _EffectiveTimeFieldState extends State<EffectiveTimeField> {
  final _display = TextEditingController();
  bool _picking = false;

  @override
  void initState() {
    super.initState();
    widget.controller.addListener(_refresh);
    _refresh();
  }

  @override
  void didUpdateWidget(EffectiveTimeField oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.controller != widget.controller) {
      oldWidget.controller.removeListener(_refresh);
      widget.controller.addListener(_refresh);
      _refresh();
    }
  }

  void _refresh() =>
      _display.text = formatEffectiveTime(widget.controller.text);

  @override
  void dispose() {
    widget.controller.removeListener(_refresh);
    _display.dispose();
    super.dispose();
  }

  Future<void> _pick() async {
    if (!widget.enabled || _picking) return;
    FocusScope.of(context).unfocus();
    final source = widget.controller;
    final seed = _wibWallTime(
      parseEffectiveTime(source.text) ?? DateTime.now().toUtc(),
    );
    setState(() => _picking = true);
    try {
      final date = await showDatePicker(
        context: context,
        initialDate: DateTime.utc(seed.year, seed.month, seed.day),
        currentDate: _wibWallTime(DateTime.now()),
        firstDate: DateTime.utc(1),
        lastDate: DateTime.utc(9999, 12, 31),
        helpText: 'Pilih tanggal efektif (WIB)',
        cancelText: 'Batal',
        confirmText: 'Pilih tanggal',
      );
      if (!mounted || date == null || source != widget.controller) return;
      final time = await showTimePicker(
        context: context,
        initialTime: TimeOfDay(hour: seed.hour, minute: seed.minute),
        helpText: 'Pilih jam (WIB)',
        orientation: Orientation.portrait,
        cancelText: 'Batal',
        confirmText: 'Pilih jam',
        hourLabelText: 'Jam',
        minuteLabelText: 'Menit',
        builder: (context, child) => MediaQuery(
          data: MediaQuery.of(context).copyWith(alwaysUse24HourFormat: true),
          child: child!,
        ),
      );
      if (!mounted ||
          time == null ||
          source != widget.controller ||
          !widget.enabled) {
        return;
      }
      // Preserve sub-minute precision so selecting the same minute doesn't move
      // a transaction before an opening anchor created seconds earlier.
      final wall = DateTime.utc(
        date.year,
        date.month,
        date.day,
        time.hour,
        time.minute,
        seed.second,
        seed.millisecond,
        seed.microsecond,
      );
      source.text = _wallTimeIso(wall);
    } finally {
      if (mounted) setState(() => _picking = false);
    }
  }

  @override
  Widget build(BuildContext context) => TextField(
    key: const ValueKey('effective-time-display'),
    controller: _display,
    readOnly: true,
    enabled: widget.enabled && !_picking,
    onTap: _pick,
    decoration: InputDecoration(
      labelText: 'Waktu efektif',
      hintText: 'Pilih tanggal dan jam',
      helperText: 'WIB (UTC+07:00)',
      errorText: widget.errorText,
      errorMaxLines: 3,
      filled: true,
      fillColor: const Color(0xFFFBF7F1),
      border: OutlineInputBorder(borderRadius: BorderRadius.circular(16)),
      suffixIcon: IconButton(
        tooltip: 'Pilih tanggal dan jam efektif',
        onPressed: widget.enabled && !_picking ? _pick : null,
        icon: const Icon(Icons.calendar_month),
      ),
    ),
  );
}
