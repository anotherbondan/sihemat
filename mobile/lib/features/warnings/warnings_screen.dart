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
  });
  final LedgerRepository repository;
  final VoidCallback close;
  final PushSession? push;
  final int resume;
  @override
  State<WarningsScreen> createState() => _WarningsScreenState();
}

class _WarningsScreenState extends State<WarningsScreen> {
  Map<String, dynamic>? warnings, preferences;
  bool busy = false, enabled = false, review = false;
  Set<String> types = warningLabels.keys.toSet();
  String? error;
  LedgerOperation? pending;

  @override
  void initState() {
    super.initState();
    _load();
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
      setState(() {
        preferences = result;
        pending = null;
        review = false;
      });
      await _load();
    } on LedgerFailure catch (failure) {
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
      }
    } catch (_) {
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
    backgroundColor: const Color(0xFFEFE6DA),
    body: SafeArea(
      child: ListView(
        padding: const EdgeInsets.fromLTRB(24, 28, 24, 24),
        children: [
          const Text(
            'Peringatan',
            style: TextStyle(fontSize: 26, fontWeight: FontWeight.w800),
          ),
          if (busy)
            const Padding(
              padding: EdgeInsets.only(top: 12),
              child: LinearProgressIndicator(minHeight: 2),
            ),
          if (error != null)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 12),
              child: Text(
                error!,
                style: const TextStyle(color: Color(0xFFB12720)),
              ),
            ),
          if (warnings != null) ...[
            const SizedBox(height: 12),
            Text(
              'Diperiksa: ${warnings!['as_of']}',
              style: const TextStyle(color: Color(0xFF765E5B)),
            ),
            if ((warnings!['items'] as List).isNotEmpty)
              Container(
                margin: const EdgeInsets.only(top: 14),
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  color: const Color(0xFFFFF0B8),
                  borderRadius: BorderRadius.circular(16),
                ),
                child: Text(
                  warningLabels[(warnings!['items'] as List).first['rule']] ??
                      'Dana kurang lebih awal',
                  style: const TextStyle(
                    color: Color(0xFF8E410B),
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ),
            for (final issue in (warnings!['issues'] as List))
              Padding(
                padding: const EdgeInsets.only(top: 10),
                child: Text(warningIssue(issue as String)),
              ),
            if ((warnings!['items'] as List).isEmpty)
              _warningCard(
                const Text(
                  'Tidak ada episode peringatan aktif pada pemeriksaan ini.',
                ),
              ),
            for (final item in (warnings!['items'] as List))
              _warningCard(
                Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      warningLabels[item['rule']] ?? 'Peringatan arus kas',
                      style: const TextStyle(fontWeight: FontWeight.w800),
                    ),
                    const SizedBox(height: 6),
                    Text(
                      'Saldo acuan: ${formatIdr(item['basis']['recorded_balance'] as String)}',
                    ),
                    if (item['basis']['first_below_safe'] != null)
                      Text('Mulai: ${item['basis']['first_below_safe']}'),
                  ],
                ),
              ),
          ],
          const SizedBox(height: 14),
          _warningCard(
            Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    const Expanded(
                      child: Text(
                        'Push notifikasi',
                        style: TextStyle(
                          fontWeight: FontWeight.w800,
                          fontSize: 18,
                        ),
                      ),
                    ),
                    Text(
                      widget.push?.permission == 'permitted'
                          ? 'Izin diberikan'
                          : 'Izin belum diberikan',
                      style: const TextStyle(color: Color(0xFF765E5B)),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                const Text(
                  'Peringatan tetap tampil di aplikasi walau push ditolak.',
                ),
                const SizedBox(height: 12),
                if (widget.push != null)
                  FilledButton(
                    onPressed: busy ? null : _request,
                    style: FilledButton.styleFrom(
                      backgroundColor: const Color(0xFF6E1D2D),
                      minimumSize: const Size.fromHeight(48),
                    ),
                    child: const Text('Minta izin notifikasi'),
                  ),
              ],
            ),
          ),
          if (preferences != null)
            _warningCard(
              Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Jenis peringatan: ${types.map((type) => warningLabels[type]).whereType<String>().join(' · ')}',
                  ),
                  const SizedBox(height: 12),
                  if (!review) ...[
                    SwitchListTile(
                      title: const Text('Izinkan push untuk peringatan baru'),
                      value: enabled,
                      onChanged: busy
                          ? null
                          : (value) => setState(() => enabled = value),
                    ),
                    for (final entry in warningLabels.entries)
                      CheckboxListTile(
                        title: Text(entry.value),
                        value: types.contains(entry.key),
                        onChanged: busy
                            ? null
                            : (value) => setState(() {
                                if (value == true) {
                                  types.add(entry.key);
                                } else {
                                  types.remove(entry.key);
                                }
                              }),
                      ),
                  ],
                  if (!review)
                    OutlinedButton(
                      onPressed: busy
                          ? null
                          : () => setState(() => review = true),
                      child: const Text('Tinjau preferensi'),
                    )
                  else ...[
                    Text(enabled ? 'Push diaktifkan.' : 'Push dimatikan.'),
                    if (pending == null)
                      TextButton(
                        onPressed: busy
                            ? null
                            : () => setState(() => review = false),
                        child: const Text('Koreksi preferensi'),
                      ),
                    const SizedBox(height: 8),
                    FilledButton(
                      onPressed: busy ? null : _save,
                      style: FilledButton.styleFrom(
                        backgroundColor: const Color(0xFF6E1D2D),
                      ),
                      child: const Text('Konfirmasi preferensi'),
                    ),
                  ],
                ],
              ),
            ),
          const SizedBox(height: 14),
          OutlinedButton(
            onPressed: busy ? null : _load,
            style: OutlinedButton.styleFrom(
              foregroundColor: const Color(0xFF6E1D2D),
              minimumSize: const Size.fromHeight(50),
              side: const BorderSide(color: Color(0xFF6E1D2D)),
            ),
            child: const Text('Muat ulang peringatan'),
          ),
        ],
      ),
    ),
    bottomNavigationBar: NavigationBar(
      selectedIndex: 0,
      backgroundColor: const Color(0xFFFBF7F1),
      indicatorColor: const Color(0xFFF0DFD5),
      destinations: const [
        NavigationDestination(
          icon: Icon(Icons.home_outlined),
          label: 'Beranda',
        ),
        NavigationDestination(
          icon: Icon(Icons.receipt_long_outlined),
          label: 'Transaksi',
        ),
        NavigationDestination(
          icon: Icon(Icons.event_note_outlined),
          label: 'Jadwal',
        ),
        NavigationDestination(
          icon: Icon(Icons.insights_outlined),
          label: 'Proyeksi',
        ),
        NavigationDestination(
          icon: Icon(Icons.chat_bubble_outline),
          label: 'Asisten',
        ),
      ],
      onDestinationSelected: (index) {
        if (index == 0) widget.close();
        if (index == 2) Navigator.of(context).pushNamed('/planning');
        if (index == 3)
          Navigator.of(
            context,
          ).pushNamed('/planning', arguments: {'initialProjection': true});
        if (index == 4) Navigator.of(context).pushNamed('/assistant');
      },
    ),
  );

  Widget _warningCard(Widget child) => Container(
    margin: const EdgeInsets.only(bottom: 12),
    padding: const EdgeInsets.all(16),
    decoration: BoxDecoration(
      color: const Color(0xFFFBF7F1),
      borderRadius: BorderRadius.circular(18),
      border: Border.all(color: const Color(0xFFDCCFC0)),
    ),
    child: child,
  );

  @override
  Widget build(BuildContext context) => _warningDesign(context);

  Widget _legacyBuild(BuildContext context) => SafeArea(
    child: SingleChildScrollView(
      padding: const EdgeInsets.all(24),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            'Peringatan arus kas',
            style: Theme.of(context).textTheme.headlineSmall,
          ),
          const Text(
            'Peringatan di aplikasi tetap tersedia saat push dimatikan atau izin ditolak.',
          ),
          TextButton(
            onPressed: busy ? null : widget.close,
            child: const Text('Kembali ke beranda'),
          ),
          if (busy)
            const LinearProgressIndicator(semanticsLabel: 'Memuat peringatan'),
          if (error != null) Text(error!, semanticsLabel: error),
          if (pending == null)
            OutlinedButton(
              onPressed: busy ? null : _load,
              child: const Text('Muat ulang peringatan'),
            ),
          if (warnings != null) ...[
            Text('Diperiksa: ${warnings!['as_of']}'),
            if (error != null)
              const Text('Informasi sebelumnya; belum berhasil diperbarui.'),
            if (warnings!['status'] == 'needs_review')
              const Text('Data perlu ditinjau; proyeksi belum lengkap.'),
            for (final issue in (warnings!['issues'] as List))
              Text(warningIssue(issue as String)),
            if ((warnings!['items'] as List).isEmpty)
              const Text(
                'Tidak ada episode peringatan aktif pada pemeriksaan ini.',
              ),
            for (final item in (warnings!['items'] as List))
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        warningLabels[item['rule']] ?? 'Peringatan arus kas',
                      ),
                      Text(
                        'Saldo acuan: ${formatIdr(item['basis']['recorded_balance'] as String)}',
                      ),
                      if (item['rule'] != 'CURRENT_BELOW_SAFE' &&
                          item['basis']['first_below_safe'] != null)
                        Text(
                          'Tanggal proyeksi: ${item['basis']['first_below_safe']}',
                        ),
                      if (item['evaluation_status'] == 'needs_review')
                        const Text('Detail berubah; perlu ditinjau kembali.'),
                    ],
                  ),
                ),
              ),
          ],
          const Divider(),
          const Text('Preferensi push opsional'),
          Text(
            'Izin perangkat: ${const {'permitted': 'diizinkan', 'denied': 'ditolak', 'unknown': 'belum diketahui'}[widget.push?.permission] ?? 'belum diketahui'}',
          ),
          const Text(
            'Pengiriman push belum tersedia pada build lokal ini. Peringatan di aplikasi tetap diperbarui.',
          ),
          if (widget.push != null)
            TextButton(
              onPressed: busy ? null : _request,
              child: const Text('Minta izin notifikasi'),
            ),
          if (widget.push != null && !widget.push!.synchronized)
            const Text('Status perangkat belum tersinkron.'),
          if (preferences != null) ...[
            if (!review) ...[
              SwitchListTile(
                title: const Text('Izinkan push untuk episode baru'),
                value: enabled,
                onChanged: busy ? null : (v) => setState(() => enabled = v),
              ),
              for (final entry in warningLabels.entries)
                CheckboxListTile(
                  title: Text('Push: ${entry.value}'),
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
              FilledButton(
                onPressed: busy ? null : () => setState(() => review = true),
                child: const Text('Tinjau preferensi'),
              ),
            ] else ...[
              Text(
                enabled
                    ? 'Push diaktifkan untuk episode baru yang memenuhi syarat.'
                    : 'Push dimatikan.',
              ),
              for (final type in types)
                Text('Jenis dipilih: ${warningLabels[type]}'),
              const Text(
                'Jam tenang 21.00?08.00 WIB; maksimal sekali per jenis dalam 24 jam. Pengiriman OS tidak dijamin.',
              ),
              FilledButton(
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
        ],
      ),
    ),
  );
}
