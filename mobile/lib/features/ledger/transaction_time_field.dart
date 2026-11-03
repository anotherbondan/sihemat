import 'package:flutter/material.dart';
import 'display_time.dart';

class TransactionTimeField extends StatelessWidget {
  const TransactionTimeField({
    super.key,
    required this.controller,
    required this.timezone,
    required this.enabled,
    this.errorText,
  });
  final TextEditingController controller;
  final String timezone;
  final bool enabled;
  final String? errorText;

  @override
  Widget build(
    BuildContext context,
  ) => ValueListenableBuilder<TextEditingValue>(
    valueListenable: controller,
    builder: (context, value, _) {
      final local = ledgerLocalTime(value.text, timezone);
      final initial =
          local ??
          ledgerLocalTime(DateTime.now().toUtc().toIso8601String(), timezone)!;
      Future<void> date() async {
        FocusManager.instance.primaryFocus?.unfocus();
        final selected = await showDatePicker(
          context: context,
          initialDate: initial,
          firstDate: DateTime(1),
          lastDate: DateTime(9999, 12, 31),
          helpText: 'Tanggal transaksi',
          cancelText: 'Batal',
          confirmText: 'Pilih',
          fieldLabelText: 'Tanggal',
          fieldHintText: 'dd/mm/yyyy',
        );
        if (selected == null || !context.mounted) return;
        controller.text = ledgerCalendarTimestamp(
          DateTime.utc(
            selected.year,
            selected.month,
            selected.day,
            initial.hour,
            initial.minute,
            initial.second,
            initial.millisecond,
            initial.microsecond,
          ),
          timezone,
        );
      }

      Future<void> time() async {
        FocusManager.instance.primaryFocus?.unfocus();
        final selected = await showTimePicker(
          context: context,
          initialTime: TimeOfDay.fromDateTime(initial),
          helpText: 'Jam transaksi',
          cancelText: 'Batal',
          confirmText: 'Pilih',
          builder: (context, child) => MediaQuery(
            data: MediaQuery.of(context).copyWith(alwaysUse24HourFormat: true),
            child: child!,
          ),
        );
        if (selected == null || !context.mounted) return;
        controller.text = ledgerCalendarTimestamp(
          DateTime.utc(
            initial.year,
            initial.month,
            initial.day,
            selected.hour,
            selected.minute,
          ),
          timezone,
        );
      }

      String two(int n) => n.toString().padLeft(2, '0');
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          LayoutBuilder(
            builder: (context, constraints) {
              final dateButton = OutlinedButton.icon(
                key: const Key('transaction-date'),
                onPressed: enabled ? date : null,
                icon: const Icon(Icons.calendar_today_outlined),
                label: Padding(
                  padding: const EdgeInsets.symmetric(vertical: 12),
                  child: Text(
                    local == null
                        ? 'Pilih tanggal'
                        : formatLedgerTime(value.text, timezone),
                  ),
                ),
              );
              final timeButton = OutlinedButton.icon(
                key: const Key('transaction-time'),
                onPressed: enabled ? time : null,
                icon: const Icon(Icons.schedule_outlined),
                label: Padding(
                  padding: const EdgeInsets.symmetric(vertical: 12),
                  child: Text(
                    local == null
                        ? 'Pilih jam'
                        : '${two(local.hour)}.${two(local.minute)} ${ledgerDisplayZone(timezone)}',
                  ),
                ),
              );
              if (constraints.maxWidth >= 280 &&
                  MediaQuery.textScalerOf(context).scale(14) <= 18) {
                return Row(
                  children: [
                    Expanded(child: dateButton),
                    const SizedBox(width: 8),
                    Expanded(child: timeButton),
                  ],
                );
              }
              return Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [dateButton, const SizedBox(height: 8), timeButton],
              );
            },
          ),
          const SizedBox(height: 10),
          Text(
            ledgerZoneSupported(timezone)
                ? 'Zona waktu akun: $timezone'
                : 'Zona $timezone belum didukung. Pilihan tanggal dan jam memakai UTC.',
            style: Theme.of(context).textTheme.bodySmall,
          ),
          if (errorText != null)
            Text(
              errorText!,
              style: TextStyle(color: Theme.of(context).colorScheme.error),
            ),
          ExpansionTile(
            tilePadding: EdgeInsets.zero,
            title: const Text('Masukkan waktu secara manual'),
            shape: const Border(),
            collapsedShape: const Border(),
            children: [
              TextField(
                key: const Key('transaction-timestamp'),
                controller: controller,
                enabled: enabled,
                keyboardType: TextInputType.datetime,
                decoration: const InputDecoration(
                  labelText: 'Waktu efektif ISO 8601 dengan offset',
                  hintText: '2026-01-03T12:00:00+07:00',
                  border: OutlineInputBorder(),
                ),
              ),
            ],
          ),
        ],
      );
    },
  );
}
