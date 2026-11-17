import '../../ui/interaction.dart';
import '../../ui/panels.dart';
import '../ledger/display_time.dart';
import 'package:flutter/material.dart';
import '../ledger/ledger_repository.dart';
import 'push_permission.dart';

String warningIssue(String issue) {
  if (issue.startsWith('income_unknown:')) {
    return 'Perkiraan pemasukan belum diketahui.';
  }
  if (issue.startsWith('expense_unknown:')) {
    return 'Perkiraan pengeluaran belum diketahui.';
  }
  return const {
        'opening_anchor_missing': 'Konfirmasi saldo awal.',
        'safe_balance_missing': 'Tentukan batas aman.',
        'income_coverage_missing': 'Tinjau cakupan jadwal pemasukan 30 hari.',
        'expense_coverage_missing':
            'Tinjau cakupan jadwal pengeluaran 30 hari.',
        'unresolved_due_occurrences': 'Tinjau jadwal yang sudah jatuh tempo.',
      }[issue] ??
      'Periksa data dan jadwal terkonfirmasi.';
}

const warningLabels = {
  'CURRENT_BELOW_SAFE': 'Saldo tercatat di bawah batas aman',
  'FORECAST_BELOW_SAFE': 'Proyeksi 30 hari di bawah batas aman',
  'CASHFLOW_DETERIORATED': 'Kekurangan dana muncul lebih awal',
};

class WarningsScreen extends StatefulWidget {
  const WarningsScreen({
    super.key,
    required this.repository,
    required this.close,
    this.push,
    this.resume = 0,
    this.timezone = 'Asia/Jakarta',
  });
  final LedgerRepository repository;
  final VoidCallback close;
  final PushSession? push;
  final int resume;
  final String timezone;
  @override
  State<WarningsScreen> createState() => _WarningsScreenState();
}

class _WarningsScreenState extends State<WarningsScreen>
    with WidgetsBindingObserver {
  final _scroll = ScrollController();
  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _scroll.dispose();
    super.dispose();
  }

  Map<String, dynamic>? warnings, preferences;
  bool busy = false, enabled = false, review = false;
  Set<String> types = warningLabels.keys.toSet();
  String? error;
  LedgerOperation? pending;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _load();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed &&
        mounted &&
        !busy &&
        pending == null) {
      _load();
    }
  }

  @override
  void didUpdateWidget(WarningsScreen old) {
    super.didUpdateWidget(old);
    if (old.resume != widget.resume && !busy && pending == null) _load();
  }

  Future<void> _load() async {
    setState(() {
      busy = true;
      error = null;
    });
    try {
      final values = await Future.wait([
        widget.repository.read('warnings'),
        widget.repository.read('warning-preferences'),
      ]);
      if (!mounted) return;
      if (values[0]['items'] is! List ||
          values[1]['preferences_revision'] is! int ||
          values[1]['push_enabled'] is! bool ||
          values[1]['enabled_types'] is! List) {
        throw LedgerFailure.unavailable;
      }
      setState(() {
        warnings = values[0];
        preferences = values[1];
        enabled = preferences!['push_enabled'] as bool;
        types = (preferences!['enabled_types'] as List).cast<String>().toSet();
        review = false;
      });
    } catch (_) {
      if (mounted) {
        setState(
          () => error = 'Peringatan belum dapat diperbarui. Muat ulang.',
        );
      }
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  Future<void> _request() async {
    setState(() {
      busy = true;
      error = null;
    });
    try {
      await widget.push!.sync(request: true);
    } catch (_) {
      if (mounted) {
        setState(() => error = 'Status izin belum tersinkron. Coba lagi.');
      }
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  Future<void> _save() async {
    pending ??= LedgerOperation('PATCH', 'warning-preferences', {
      'expected_preferences_revision': preferences!['preferences_revision'],
      'push_enabled': enabled,
      'enabled_types': types.toList()..sort(),
    });
    setState(() {
      busy = true;
      error = null;
    });
    try {
      final result = await widget.repository.save(pending!);
      if (!mounted) return;
      if (result['preferences_revision'] is! int ||
          result['push_enabled'] is! bool ||
          result['enabled_types'] is! List) {
        throw LedgerFailure.unavailable;
      }
      AndroidFeedback.success();
      setState(() {
        preferences = result;
        pending = null;
        review = false;
      });
      await _load();
    } on LedgerFailure catch (failure) {
      AndroidFeedback.failure();
      if (mounted) {
        setState(() {
          if (failure == LedgerFailure.stale) {
            pending = null;
            preferences = null;
            review = false;
          }
          error = failure == LedgerFailure.stale
              ? 'Preferensi berubah. Muat ulang dan tinjau lagi.'
              : 'Simpan belum terkonfirmasi. Coba konfirmasi lagi.';
        });
        if (_scroll.hasClients) _scroll.jumpTo(0);
      }
    } catch (_) {
      AndroidFeedback.failure();
      if (mounted) {
        setState(
          () => error = 'Simpan belum terkonfirmasi. Coba konfirmasi lagi.',
        );
      }
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  Widget _warningDesign(BuildContext context) => Scaffold(
    appBar: AppBar(
      flexibleSpace: const UiHeaderBackdrop(),
      title: const Text('Peringatan'),
      leading: BackButton(
        onPressed: busy || pending != null ? null : widget.close,
      ),
      actions: [
        IconButton(
          tooltip: 'Muat ulang peringatan',
          onPressed: busy || pending != null ? null : _load,
          icon: const Icon(Icons.refresh_rounded),
        ),
      ],
    ),
    body: UiPageBody(
      child: ListView(
        controller: _scroll,
        padding: EdgeInsets.fromLTRB(24, 28, 24, bottomSpacing(context)),
        children: [
          if (busy) const UiSkeleton(),
          if (error != null)
            Padding(
              padding: const EdgeInsets.only(bottom: 16),
              child: Text(
                error!,
                style: TextStyle(color: Theme.of(context).colorScheme.error),
              ),
            ),
          if (warnings != null) ...[
            Text(
              'Diperiksa ${formatLedgerTime(warnings!['as_of'] as String?, widget.timezone, time: true)}',
              style: Theme.of(context).textTheme.bodySmall,
            ),
            const SizedBox(height: 16),
            for (final issue in warnings!['issues'] as List)
              Padding(
                padding: const EdgeInsets.only(bottom: 12),
                child: Text(warningIssue(issue as String)),
              ),
            if ((warnings!['items'] as List).isEmpty)
              const UiPanel(
                title: 'Belum ada peringatan aktif',
                icon: Icons.check_circle_outline,
                children: [
                  Text(
                    'Periksa kembali setelah memperbarui transaksi atau jadwal.',
                  ),
                ],
              ),
            for (final item in warnings!['items'] as List)
              UiPanel(
                title: warningLabels[item['rule']] ?? 'Peringatan arus kas',
                icon: Icons.warning_amber_rounded,
                children: [
                  Text(
                    'Saldo acuan: ${formatIdr(item['basis']['recorded_balance'] as String)}',
                    style: DefaultTextStyle.of(
                      context,
                    ).style.copyWith(fontFeatures: stableDigits),
                  ),
                  if (item['basis']['first_below_safe'] != null)
                    Text(
                      'Mulai ${formatLedgerDay(item['basis']['first_below_safe'] as String?)}',
                    ),
                ],
              ),
          ],
          UiPanel(
            title: 'Notifikasi perangkat',
            icon: Icons.notifications_outlined,
            children: [
              Text(
                widget.push?.permission == 'permitted'
                    ? 'Izin diberikan'
                    : 'Izin belum diberikan',
                style: Theme.of(context).textTheme.titleSmall,
              ),
              const Text(
                'Peringatan tetap tampil di aplikasi walau push ditolak.',
              ),
              if (widget.push != null)
                UiButton(
                  onPressed: busy ? null : _request,
                  child: const Text('Minta izin notifikasi'),
                ),
            ],
          ),
          if (preferences != null)
            UiPanel(
              title: review
                  ? 'Periksa pengaturan notifikasi'
                  : 'Pengaturan notifikasi',
              children: _preferencesControls(),
            ),
        ],
      ),
    ),
  );

  @override
  Widget build(BuildContext context) => _warningDesign(context);

  List<Widget> _preferencesControls() => [
    if (preferences != null) ...[
      if (!review) ...[
        SwitchListTile(
          title: const Text('Aktifkan notifikasi'),
          subtitle: const Text('Untuk peringatan baru'),
          contentPadding: EdgeInsets.zero,
          value: enabled,
          onChanged: busy ? null : (v) => setState(() => enabled = v),
        ),
        for (final entry in warningLabels.entries)
          CheckboxListTile(
            title: Text('Kirim untuk: ${entry.value}'),
            contentPadding: EdgeInsets.zero,
            value: types.contains(entry.key),
            onChanged: busy
                ? null
                : (v) => setState(() {
                    if (v == true) {
                      types.add(entry.key);
                    } else {
                      types.remove(entry.key);
                    }
                  }),
          ),
        UiButton(
          onPressed: busy ? null : () => setState(() => review = true),
          child: const Text('Tinjau preferensi'),
        ),
      ] else ...[
        Text(
          enabled
              ? 'Push diaktifkan untuk episode baru yang memenuhi syarat.'
              : 'Push dimatikan.',
        ),
        for (final type in types) Text('Jenis dipilih: ${warningLabels[type]}'),
        const Text(
          'Jam tenang 21.00–08.00 WIB; maksimal sekali per jenis dalam 24 jam. Pengiriman OS tidak dijamin.',
        ),
        UiButton(
          onPressed: busy ? null : _save,
          child: const Text('Konfirmasi preferensi'),
        ),
        if (pending == null)
          TextButton(
            onPressed: busy ? null : () => setState(() => review = false),
            child: const Text('Koreksi preferensi'),
          ),
      ],
    ],
  ];
}
