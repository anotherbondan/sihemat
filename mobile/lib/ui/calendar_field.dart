import 'package:flutter/material.dart';
import 'text_field.dart';
import '../features/ledger/display_time.dart';

/// Calendar dates stay date-only strings, without device timezone conversion.
class CalendarField extends StatelessWidget {
  const CalendarField({
    super.key,
    required this.controller,
    required this.label,
    required this.timezone,
    this.enabled = true,
    this.optional = false,
    this.onChanged,
    this.labelStyle,
    this.compact = false,
  });
  final TextEditingController controller;
  final String label, timezone;
  final bool enabled, optional, compact;
  final TextStyle? labelStyle;
  final ValueChanged<String>? onChanged;

  @override
  Widget build(
    BuildContext context,
  ) => ValueListenableBuilder<TextEditingValue>(
    valueListenable: controller,
    builder: (context, value, _) {
      final seed =
          DateTime.tryParse(value.text) ??
          ledgerLocalTime(DateTime.now().toUtc().toIso8601String(), timezone)!;
      Future<void> pick() async {
        FocusManager.instance.primaryFocus?.unfocus();
        final selected = await showDatePicker(
          context: context,
          initialDate: seed,
          firstDate: DateTime(1),
          lastDate: DateTime(9999, 12, 31),
          initialEntryMode: DatePickerEntryMode.calendarOnly,
          helpText: label,
          cancelText: 'Batal',
          confirmText: 'Pilih',
        );
        if (selected == null || !context.mounted || !enabled) return;
        final date =
            '${selected.year.toString().padLeft(4, '0')}-${selected.month.toString().padLeft(2, '0')}-${selected.day.toString().padLeft(2, '0')}';
        controller.text = date;
        onChanged?.call(date);
      }

      return UiFieldLabel(
        label: label,
        style: labelStyle,
        child: InputDecorator(
          isEmpty: value.text.isEmpty,
          decoration: InputDecoration(
            enabled: enabled,
            suffixIcon: optional && value.text.isNotEmpty
                ? IconButton(
                    tooltip: 'Hapus $label',
                    onPressed: !enabled
                        ? null
                        : () {
                            controller.clear();
                            onChanged?.call('');
                          },
                    icon: const Icon(Icons.close),
                  )
                : null,
          ),
          child: TextButton.icon(
            onPressed: enabled ? pick : null,
            style: TextButton.styleFrom(
              alignment: Alignment.centerLeft,
              padding: EdgeInsets.zero,
              minimumSize: compact ? const Size(0, 24) : null,
              tapTargetSize: compact ? MaterialTapTargetSize.shrinkWrap : null,
            ),
            icon: const Icon(Icons.calendar_month_outlined),
            label: Text(
              value.text.isEmpty
                  ? 'Pilih tanggal'
                  : formatLedgerDay(value.text),
            ),
          ),
        ),
      );
    },
  );
}
