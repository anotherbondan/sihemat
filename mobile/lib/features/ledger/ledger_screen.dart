import 'package:flutter/material.dart';

import 'ledger_repository.dart';

class LedgerScreen extends StatefulWidget {
  const LedgerScreen({
    super.key,
    required this.repository,
    required this.logout,
  });
  final LedgerRepository repository;
  final Future<void> Function() logout;
  @override
  State<LedgerScreen> createState() => _LedgerScreenState();
}

class _LedgerScreenState extends State<LedgerScreen> {
  Map<String, dynamic>? setup, dashboard;
  final items = <Map<String, dynamic>>[];
  String? cursor, error;
  bool busy = false,
      transactions = false,
      editing = false,
      review = false,
      correction = false;
  String? editingId;
  LedgerOperation? pending;
  final amount = TextEditingController();
  final when = TextEditingController();
  final safe = TextEditingController();
  final category = TextEditingController();
  final note = TextEditingController();
  String kind = 'expense';
  bool leaving = false, needsReload = false, profileTab = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    for (final c in [amount, when, safe, category, note]) {
      c.dispose();
    }
    super.dispose();
  }

  bool get anchored => setup?['opening_at'] != null;
  int get revision => setup!['financial_revision'] as int;
  Future<void> _load() async {
    if (leaving) return;
    setState(() {
      busy = true;
      error = null;
    });
    try {
      final s = await widget.repository.read('onboarding');
      final d = s['opening_at'] == null
          ? null
          : await widget.repository.read('dashboard');
      final page = await widget.repository.read('transactions');
      if (!mounted || leaving) return;
      if ((d != null && d['financial_revision'] != s['financial_revision']) ||
          (page['financial_revision'] != null &&
              page['financial_revision'] != s['financial_revision'])) {
        throw LedgerFailure.stale;
      }
      setState(() {
        needsReload = false;
        setup = s;
        dashboard = d;
        if (s['opening_at'] == null && when.text.isEmpty) {
          when.text = DateTime.now().toUtc().toIso8601String();
        }
        items
          ..clear()
          ..addAll((page['items'] as List).cast<Map<String, dynamic>>());
        cursor = page['next_cursor'] as String?;
      });
    } catch (_) {
      if (mounted && !leaving) {
        needsReload = true;
        setState(
          () => error = 'Data belum tersedia. Periksa koneksi dan muat ulang.',
        );
      }
    } finally {
      if (mounted && !leaving) setState(() => busy = false);
    }
  }

  void _form({Map<String, dynamic>? item, bool anchor = false}) {
    if (needsReload || busy) return;
    setState(() {
      correction = anchor;
      editing = true;
      review = false;
      pending = null;
      error = null;
      editingId = item?['id'] as String?;
      if (anchor) {
        amount.text = setup?['opening_balance'] as String? ?? '';
        when.text = setup?['opening_at'] as String? ?? '';
      } else {
        amount.text = item?['amount'] as String? ?? '';
        when.text =
            item?['occurred_at'] as String? ??
            DateTime.now().toUtc().toIso8601String();
      }
      safe.text = setup?['safe_balance'] as String? ?? '';
      category.text = item?['category'] as String? ?? '';
      note.text = item?['note'] as String? ?? '';
      kind = item?['kind'] as String? ?? 'expense';
    });
  }

  bool get anchorForm => !anchored || correction;
  void _review() {
    if (needsReload || busy) return;
    if (!RegExp(r'^-?(0|[1-9][0-9]{0,17})\.[0-9]{2}$').hasMatch(amount.text) ||
        (!anchorForm &&
            (amount.text.startsWith('-') || amount.text == '0.00')) ||
        !RegExp(r'(Z|[+-]\d\d:\d\d)$').hasMatch(when.text) ||
        DateTime.tryParse(when.text) == null ||
        (anchorForm &&
            safe.text.isNotEmpty &&
            !RegExp(r'^(0|[1-9][0-9]{0,17})\.[0-9]{2}$').hasMatch(safe.text))) {
      setState(
        () => error =
            'Periksa nominal (contoh 25000.00) dan waktu ISO dengan offset.',
      );
      return;
    }
    final body = <String, dynamic>{'expected_revision': revision};
    if (anchorForm) {
      body.addAll({
        'opening_balance': amount.text,
        'opening_at': when.text,
        'safe_balance': safe.text.isEmpty ? null : safe.text,
        'confirm_anchor_correction': correction,
      });
    } else {
      body.addAll({
        'amount': amount.text,
        'kind': kind,
        'occurred_at': when.text,
        'category': category.text.isEmpty ? null : category.text,
        'note': note.text.isEmpty ? null : note.text,
      });
    }
    setState(() {
      pending = LedgerOperation(
        anchorForm
            ? 'PUT'
            : editingId == null
            ? 'POST'
            : 'PATCH',
        anchorForm
            ? 'onboarding'
            : 'transactions${editingId == null ? '' : '/$editingId'}',
        body,
      );
      review = true;
      error = null;
    });
  }

  Future<void> _save() async {
    if (busy || pending == null) return;
    setState(() {
      busy = true;
      error = null;
    });
    try {
      await widget.repository.save(pending!);
      if (!mounted || leaving) return;
      setState(() {
        pending = null;
        review = false;
        editing = false;
        correction = false;
      });
      await _load();
    } catch (e) {
      if (!mounted || leaving) return;
      setState(() {
        if (e == LedgerFailure.stale ||
            e == LedgerFailure.invalid ||
            e == LedgerFailure.unauthorized) {
          pending = null;
          needsReload = true;
          review = false;
          editing = false;
          error =
              'Data berubah atau input ditolak. Muat ulang lalu tinjau kembali.';
        } else {
          error =
              'Status simpan belum diketahui. Coba simpan lagi dengan operasi yang sama.';
        }
      });
    } finally {
      if (mounted && !leaving) setState(() => busy = false);
    }
  }

  void _delete(Map<String, dynamic> item) {
    if (needsReload || busy) return;
    setState(() {
      correction = false;
      editingId = item['id'] as String;
      editing = true;
      review = true;
      pending = LedgerOperation(
        'DELETE',
        'transactions/${item['id']}?expected_revision=$revision',
        {'expected_revision': revision},
      );
      amount.text = item['amount'] as String;
      when.text = item['occurred_at'] as String;
      category.text = item['category'] as String? ?? '';
      note.text = item['note'] as String? ?? '';
      kind = item['kind'] as String;
    });
  }

  Future<void> _more() async {
    setState(() => busy = true);
    try {
      final page = await widget.repository.read(
        'transactions?cursor=${Uri.encodeComponent(cursor!)}',
      );
      if (!mounted || leaving) return;
      if (page['financial_revision'] != revision) {
        await _load();
        return;
      }
      setState(() {
        items.addAll((page['items'] as List).cast<Map<String, dynamic>>());
        cursor = page['next_cursor'] as String?;
      });
    } catch (_) {
      if (mounted && !leaving) {
        setState(() => error = 'Daftar belum tersedia. Coba lagi.');
      }
    } finally {
      if (mounted && !leaving) setState(() => busy = false);
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(
      title: const Text('HEBAT'),
      actions: [
        TextButton(
          onPressed: () async {
            setState(() {
              leaving = true;
              setup = null;
              dashboard = null;
              items.clear();
              pending = null;
              editing = false;
              review = false;
              busy = true;
            });
            try {
              await widget.logout();
            } catch (_) {
              if (mounted) {
                setState(() {
                  error = 'Keluar belum selesai. Coba lagi.';
                  busy = false;
                });
              }
            }
          },
          child: const Text('Keluar'),
        ),
      ],
    ),
    body: ListView(
      padding: const EdgeInsets.all(24),
      children: [
        if (busy) const LinearProgressIndicator(),
        if (error != null) Text(error!),
        if (setup != null) ...[
          Text('Zona waktu: ${setup!['timezone']}'),
          const Text(
            'Pengaturan finansial belum lengkap: jadwal pemasukan/pengeluaran dan preferensi peringatan belum diatur.',
          ),
          if (editing || !anchored) ...[
            Text(
              anchorForm ? 'Saldo awal' : 'Transaksi manual',
              style: Theme.of(context).textTheme.headlineSmall,
            ),
            if (!review) ...[
              TextField(
                controller: amount,
                decoration: const InputDecoration(
                  labelText: 'Nominal IDR (contoh 25000.00)',
                ),
              ),
              TextField(
                controller: when,
                decoration: const InputDecoration(
                  labelText: 'Waktu efektif ISO 8601 dengan offset',
                ),
              ),
              if (anchorForm)
                TextField(
                  controller: safe,
                  decoration: const InputDecoration(
                    labelText: 'Batas aman opsional',
                  ),
                )
              else ...[
                DropdownButton<String>(
                  value: kind,
                  items: const [
                    DropdownMenuItem(value: 'income', child: Text('Pemasukan')),
                    DropdownMenuItem(
                      value: 'expense',
                      child: Text('Pengeluaran'),
                    ),
                  ],
                  onChanged: (v) => setState(() => kind = v!),
                ),
                TextField(
                  controller: category,
                  maxLength: 80,
                  decoration: const InputDecoration(
                    labelText: 'Kategori opsional',
                  ),
                ),
                TextField(
                  controller: note,
                  maxLength: 500,
                  decoration: const InputDecoration(
                    labelText: 'Catatan opsional',
                  ),
                ),
              ],
              FilledButton(
                onPressed: busy ? null : _review,
                child: const Text('Tinjau'),
              ),
            ] else ...[
              Text('Tinjau: ${formatIdr(amount.text)}'),
              Text('Waktu: ${when.text}'),
              if (anchorForm)
                Text(
                  'Batas aman: ${safe.text.isEmpty ? 'Belum diatur' : formatIdr(safe.text)}',
                )
              else ...[
                Text(kind == 'income' ? 'Pemasukan' : 'Pengeluaran'),
                Text('Kategori: ${category.text}'),
                Text('Catatan: ${note.text}'),
              ],
              if (correction)
                const Text('Konfirmasi ini mengoreksi saldo/waktu acuan.'),
              FilledButton(
                onPressed: busy ? null : _save,
                child: Text(
                  pending?.method == 'DELETE'
                      ? 'Konfirmasi hapus'
                      : 'Konfirmasi simpan',
                ),
              ),
              if (error == null)
                TextButton(
                  onPressed: busy
                      ? null
                      : () => setState(() {
                          if (pending?.method == 'DELETE') editing = false;
                          review = false;
                          pending = null;
                        }),
                  child: Text(
                    pending?.method == 'DELETE' ? 'Batal hapus' : 'Koreksi',
                  ),
                ),
            ],
            if (pending == null && anchored)
              TextButton(
                onPressed: () => setState(() => editing = false),
                child: const Text('Batal'),
              ),
          ] else ...[
            Wrap(
              spacing: 12,
              children: [
                TextButton(
                  onPressed: () => setState(() {
                    transactions = false;
                    profileTab = false;
                  }),
                  child: const Text('Beranda'),
                ),
                TextButton(
                  onPressed: () => setState(() {
                    transactions = true;
                    profileTab = false;
                  }),
                  child: const Text('Transaksi'),
                ),
                TextButton(
                  onPressed: () => setState(() {
                    transactions = false;
                    profileTab = true;
                  }),
                  child: const Text('Profil akun'),
                ),
              ],
            ),
            if (profileTab) ...[
              const Text('Akun terhubung'),
              Text('Revisi finansial: $revision'),
              const Text('Onboarding finansial belum lengkap.'),
            ],
            if (!transactions && !profileTab && dashboard != null) ...[
              Text(
                'Saldo tercatat: ${formatIdr(dashboard!['recorded_balance'] as String)}',
              ),
              Text(
                'Periode: ${dashboard!['period_start']} – ${dashboard!['period_end']}',
              ),
              Text(
                'Saldo awal periode: ${formatIdr(dashboard!['period_opening_balance'] as String)}',
              ),
              Text('Pemasukan: ${formatIdr(dashboard!['income'] as String)}'),
              Text(
                'Pengeluaran: ${formatIdr(dashboard!['expense'] as String)}',
              ),
              Text(
                'Saldo akhir periode: ${formatIdr(dashboard!['period_closing_balance'] as String)}',
              ),
              for (final c in dashboard!['categories'] as List)
                Text(
                  '${c['category'] ?? 'Tanpa kategori'}: masuk ${formatIdr(c['income'] as String)}, keluar ${formatIdr(c['expense'] as String)}',
                ),
              Text('Acuan server: ${dashboard!['as_of']}'),
              if (dashboard!['partial_coverage'] == true)
                Text(
                  'Cakupan dimulai ${dashboard!['coverage_start']}; riwayat sebelumnya belum tercatat.',
                ),
              Text(
                dashboard!['safe_balance'] == null
                    ? 'Batas aman belum diatur.'
                    : dashboard!['current_below_safe'] == true
                    ? 'Saldo di bawah batas aman.'
                    : 'Saldo tidak di bawah batas aman.',
              ),
              if (dashboard!['safe_balance'] != null)
                Text(
                  'Batas aman: ${formatIdr(dashboard!['safe_balance'] as String)}',
                ),
              TextButton(
                onPressed: () => _form(anchor: true),
                child: const Text('Koreksi saldo awal / batas aman'),
              ),
            ],
            if (transactions) ...[
              if (items.isEmpty) const Text('Belum ada transaksi.'),
              for (final item in items)
                Card(
                  child: Column(
                    children: [
                      Text(
                        '${item['kind'] == 'income' ? 'Pemasukan' : 'Pengeluaran'} ${formatIdr(item['amount'] as String)}',
                      ),
                      Text(
                        '${item['occurred_at']} · ${item['category'] ?? 'Tanpa kategori'}',
                      ),
                      Text(item['note'] as String? ?? ''),
                      TextButton(
                        onPressed: busy ? null : () => _form(item: item),
                        child: const Text('Edit'),
                      ),
                      TextButton(
                        onPressed: busy ? null : () => _delete(item),
                        child: const Text('Hapus'),
                      ),
                    ],
                  ),
                ),
              if (cursor != null)
                TextButton(
                  onPressed: busy ? null : _more,
                  child: const Text('Muat berikutnya'),
                ),
            ],
            FilledButton(
              onPressed: busy ? null : () => _form(),
              child: const Text('Tambah transaksi'),
            ),
          ],
        ],
        if (pending == null)
          OutlinedButton(
            onPressed: busy ? null : _load,
            child: const Text('Muat ulang'),
          ),
      ],
    ),
  );
}
