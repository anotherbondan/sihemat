import 'package:flutter/material.dart';

import 'ledger_repository.dart';
import '../warnings/push_permission.dart';
import '../warnings/warnings_screen.dart';
import '../planning/planning_screen.dart';
import '../assistant/assistant_screen.dart';

class LedgerScreen extends StatefulWidget {
  const LedgerScreen({
    super.key,
    required this.repository,
    required this.logout,
    this.pushPermissions,
    this.resume = 0,
  });
  final LedgerRepository repository;
  final PushPermissionGateway? pushPermissions;
  final int resume;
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
  bool planningTab = false, projectionTab = false, assistantTab = false;
  final transactionDetails = <String, Map<String, dynamic>>{};
  final incomeSource = TextEditingController();
  String? essentiality;
  bool metadataTouched = false;
  final linkedDetails = <String, List<Map<String, dynamic>>>{};
  final allocations = <Map<String, dynamic>>[];
  final choices = <Map<String, dynamic>>[];
  final allocationAmount = TextEditingController();
  String? selectedOccurrence, occurrenceNext;
  String occurrenceRange = '';
  bool allocationsTouched = false;
  String? editingId;
  LedgerOperation? pending;
  final amount = TextEditingController();
  final when = TextEditingController();
  final safe = TextEditingController();
  final category = TextEditingController();
  final note = TextEditingController();
  String kind = 'expense';
  bool leaving = false, needsReload = false, profileTab = false;
  bool warningsTab = false;
  PushSession? push;

  Future<void> _syncPush() async {
    try {
      await push?.sync();
    } catch (_) {
      /* Ledger and in-app warnings stay available. */
    }
    if (mounted && !leaving) setState(() {});
  }

  @override
  void didUpdateWidget(LedgerScreen old) {
    super.didUpdateWidget(old);
    if (old.resume != widget.resume && !leaving) {
      _syncPush();
    }
  }

  @override
  void initState() {
    super.initState();
    if (widget.pushPermissions != null) {
      push = PushSession(widget.repository, widget.pushPermissions!);
      _syncPush();
    }
    _load();
  }

  @override
  void dispose() {
    for (final c in [
      amount,
      when,
      safe,
      category,
      note,
      allocationAmount,
      incomeSource,
    ]) {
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
        linkedDetails.clear();
        transactionDetails.clear();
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
      incomeSource.clear();
      essentiality = null;
      metadataTouched = false;
      allocations.clear();
      choices.clear();
      allocationsTouched = false;
      selectedOccurrence = null;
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

  Future<void> _showLinks(Map<String, dynamic> item) async {
    if (busy || needsReload) return;
    setState(() => busy = true);
    try {
      final result = await widget.repository.read(
        'transactions/${item['id']}/allocations',
      );
      final metadata = await widget.repository.read(
        'transactions/${item['id']}/details',
      );
      if (!mounted || leaving) return;
      if (metadata['financial_revision'] != revision) {
        throw LedgerFailure.stale;
      }
      if (result['financial_revision'] != revision) {
        throw LedgerFailure.stale;
      }
      setState(() {
        transactionDetails[item['id'] as String] = metadata;
        linkedDetails[item['id'] as String] = (result['allocations'] as List)
            .cast<Map<String, dynamic>>();
      });
    } catch (_) {
      if (mounted && !leaving) {
        setState(() {
          needsReload = true;
          error = 'Keterkaitan berubah atau belum tersedia. Muat ulang.';
        });
      }
    } finally {
      if (mounted && !leaving) {
        setState(() => busy = false);
      }
    }
  }

  Future<void> _existing(
    Map<String, dynamic> item, {
    bool deleting = false,
  }) async {
    if (busy || needsReload) return;
    setState(() => busy = true);
    try {
      final linked = await widget.repository.read(
        'transactions/${item['id']}/allocations',
      );
      final metadata = await widget.repository.read(
        'transactions/${item['id']}/details',
      );
      if (!mounted || leaving) return;
      if (metadata['financial_revision'] != revision) {
        throw LedgerFailure.stale;
      }
      if (linked['financial_revision'] != revision) {
        throw LedgerFailure.stale;
      }
      setState(() => busy = false);
      if (deleting) {
        _delete(item);
      } else {
        _form(item: item);
      }
      setState(() {
        incomeSource.text = metadata['income_source'] as String? ?? '';
        essentiality = metadata['essentiality'] as String?;
        metadataTouched = false;
        allocations
          ..clear()
          ..addAll(
            (linked['allocations'] as List).cast<Map<String, dynamic>>(),
          );
      });
    } catch (_) {
      if (mounted && !leaving) {
        setState(() {
          needsReload = true;
          error = 'Keterkaitan belum tersedia. Muat ulang sebelum edit/hapus.';
        });
      }
    } finally {
      if (mounted && !leaving) {
        setState(() => busy = false);
      }
    }
  }

  Future<void> _chooseOccurrences({bool more = false}) async {
    if (busy) return;
    setState(() => busy = true);
    try {
      if (!more) {
        final now = DateTime.parse(dashboard!['as_of'] as String);
        final start = now
            .subtract(const Duration(days: 180))
            .toIso8601String()
            .substring(0, 10);
        final end = now
            .add(const Duration(days: 180))
            .toIso8601String()
            .substring(0, 10);
        occurrenceRange = 'start=$start&end=$end';
      }
      final page = await widget.repository.read(
        'occurrences?$occurrenceRange${more ? '&cursor=$occurrenceNext' : ''}',
      );
      if (!mounted || leaving) return;
      if (page['financial_revision'] != revision) {
        throw LedgerFailure.stale;
      }
      setState(() {
        if (!more) {
          choices.clear();
          selectedOccurrence = null;
        }
        choices.addAll(
          (page['items'] as List).cast<Map<String, dynamic>>().where(
            (o) => o['closed'] != true,
          ),
        );
        occurrenceNext = page['next_cursor'] as String?;
      });
    } catch (_) {
      if (mounted && !leaving) {
        setState(() {
          needsReload = true;
          error = 'Occurrence belum tersedia. Muat ulang.';
        });
      }
    } finally {
      if (mounted && !leaving) {
        setState(() => busy = false);
      }
    }
  }

  void _addAllocation() {
    if (selectedOccurrence == null) return;
    final o = choices.firstWhere(
      (o) => '${o['schedule_id']}/${o['occurrence_on']}' == selectedOccurrence,
    );
    setState(() {
      allocations.removeWhere(
        (a) =>
            a['schedule_id'] == o['schedule_id'] &&
            a['occurrence_on'] == o['occurrence_on'],
      );
      allocations.add({
        'schedule_id': o['schedule_id'],
        'occurrence_on': o['occurrence_on'],
        'amount': allocationAmount.text,
      });
      allocationsTouched = true;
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
        if (metadataTouched)
          'income_source': incomeSource.text.isEmpty ? null : incomeSource.text,
        if (metadataTouched) 'essentiality': essentiality,
        if (allocationsTouched)
          'allocations': allocations
              .map((a) => Map<String, dynamic>.from(a))
              .toList(),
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
      allocations.clear();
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
              linkedDetails.clear();
              transactionDetails.clear();
              pending = null;
              editing = false;
              review = false;
              busy = true;
            });
            try {
              await push?.revoke();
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
    body: warningsTab && !leaving
        ? WarningsScreen(
            repository: widget.repository,
            push: push,
            resume: widget.resume,
            close: () {
              setState(() => warningsTab = false);
              _load();
            },
          )
        : assistantTab && !leaving
        ? AssistantScreen(
            repository: widget.repository,
            close: () {
              setState(() => assistantTab = false);
              _load();
            },
            manual: () async {
              setState(() => assistantTab = false);
              await _load();
              if (mounted && !leaving) {
                _form();
              }
            },
          )
        : planningTab && !leaving
        ? PlanningScreen(
            key: ValueKey(projectionTab),
            repository: widget.repository,
            initialProjection: projectionTab,
            close: () {
              setState(() => planningTab = false);
              _load();
            },
          )
        : ListView(
            padding: const EdgeInsets.all(24),
            children: [
              if (busy) const LinearProgressIndicator(),
              if (error != null) Text(error!),
              if (setup != null) ...[
                Text('Zona waktu: ${setup!['timezone']}'),
                Text(
                  'Pengaturan finansial belum lengkap: ${(setup!['missing_setup_fields'] as List? ?? ['income_schedules', 'expense_schedules', 'warning_preferences']).join(', ')}',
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
                          DropdownMenuItem(
                            value: 'income',
                            child: Text('Pemasukan'),
                          ),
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
                    if (!anchorForm) ...[
                      ExpansionTile(
                        title: const Text('Sumber dan penandaan opsional'),
                        children: [
                          TextField(
                            controller: incomeSource,
                            maxLength: 120,
                            onChanged: (_) => metadataTouched = true,
                            decoration: const InputDecoration(
                              labelText: 'Sumber pemasukan opsional',
                            ),
                          ),
                          DropdownButton<String>(
                            value: essentiality,
                            hint: const Text('Penandaan belum ditentukan'),
                            items: const [
                              DropdownMenuItem(
                                value: 'mandatory',
                                child: Text('Wajib'),
                              ),
                              DropdownMenuItem(
                                value: 'flexible',
                                child: Text('Fleksibel'),
                              ),
                              DropdownMenuItem(
                                value: 'unspecified',
                                child: Text('Tidak ditentukan'),
                              ),
                            ],
                            onChanged: (v) => setState(() {
                              essentiality = v;
                              metadataTouched = true;
                            }),
                          ),
                          TextButton(
                            onPressed: () => setState(() {
                              essentiality = null;
                              metadataTouched = true;
                            }),
                            child: const Text('Kosongkan penandaan'),
                          ),
                        ],
                      ),
                      for (final a in allocations)
                        ListTile(
                          title: Text(
                            'Realisasi ${a['schedule_id']}/${a['occurrence_on']}: ${a['amount']}',
                          ),
                          trailing: TextButton(
                            onPressed: busy
                                ? null
                                : () => setState(() {
                                    allocations.remove(a);
                                    allocationsTouched = true;
                                  }),
                            child: const Text('Lepas'),
                          ),
                        ),
                      TextButton(
                        onPressed: busy ? null : _chooseOccurrences,
                        child: const Text('Pilih occurrence untuk realisasi'),
                      ),
                      if (choices.isNotEmpty) ...[
                        DropdownButton<String>(
                          isExpanded: true,
                          value: selectedOccurrence,
                          hint: const Text('Pilih occurrence'),
                          items: choices
                              .map(
                                (o) => DropdownMenuItem(
                                  value:
                                      '${o['schedule_id']}/${o['occurrence_on']}',
                                  child: Text(
                                    '${o['due_on']} / ${o['source']} / sisa ${o['remaining']}',
                                  ),
                                ),
                              )
                              .toList(),
                          onChanged: busy
                              ? null
                              : (v) => setState(() => selectedOccurrence = v),
                        ),
                        TextField(
                          controller: allocationAmount,
                          decoration: const InputDecoration(
                            labelText: 'Nominal realisasi IDR (100000.00)',
                          ),
                        ),
                        TextButton(
                          onPressed: busy ? null : _addAllocation,
                          child: const Text('Tambahkan realisasi ke review'),
                        ),
                      ],
                      if (occurrenceNext != null)
                        TextButton(
                          onPressed: busy
                              ? null
                              : () => _chooseOccurrences(more: true),
                          child: const Text('Pilihan occurrence berikutnya'),
                        ),
                      const Text(
                        'Alokasi hanya atas pilihan Anda. Backend memvalidasi arah, nominal, dan sisa.',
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
                      Text(
                        'Sumber: ${incomeSource.text.isEmpty ? 'Belum diketahui' : incomeSource.text}',
                      ),
                      Text(
                        'Penandaan: ${const {'mandatory': 'Wajib', 'flexible': 'Fleksibel', 'unspecified': 'Tidak ditentukan'}[essentiality] ?? 'Belum ditentukan'}',
                      ),
                      for (final a in allocations)
                        Text(
                          'Realisasi: ${a['schedule_id']}/${a['occurrence_on']} / ${formatIdr(a['amount'] as String)}',
                        ),
                      if (pending?.method == 'DELETE')
                        const Text(
                          'Menghapus transaksi melepas seluruh realisasinya dan memulihkan sisa rencana yang belum ditutup.',
                        ),
                    ],
                    if (correction)
                      const Text(
                        'Konfirmasi ini mengoreksi saldo/waktu acuan.',
                      ),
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
                                if (pending?.method == 'DELETE') {
                                  editing = false;
                                }
                                review = false;
                                pending = null;
                              }),
                        child: Text(
                          pending?.method == 'DELETE'
                              ? 'Batal hapus'
                              : 'Koreksi',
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
                        onPressed: busy
                            ? null
                            : () => setState(() {
                                planningTab = true;
                                projectionTab = false;
                              }),
                        child: const Text('Jadwal'),
                      ),
                      TextButton(
                        onPressed: busy
                            ? null
                            : () => setState(() {
                                planningTab = true;
                                projectionTab = true;
                              }),
                        child: const Text('Proyeksi'),
                      ),
                      TextButton(
                        onPressed: busy
                            ? null
                            : () => setState(() => assistantTab = true),
                        child: const Text('Asisten'),
                      ),
                      TextButton(
                        onPressed: () => setState(() {
                          transactions = false;
                          profileTab = true;
                        }),
                        child: const Text('Profil akun'),
                      ),
                      TextButton(
                        onPressed: busy
                            ? null
                            : () => setState(() => warningsTab = true),
                        child: const Text('Peringatan'),
                      ),
                    ],
                  ),
                  if (profileTab) ...[
                    const Text('Akun terhubung'),
                    Text('Revisi finansial: $revision'),
                    Text(
                      setup?['onboarding_complete'] == true
                          ? 'Data awal telah dikonfirmasi.'
                          : 'Onboarding finansial belum lengkap.',
                    ),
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
                    Text(
                      'Pemasukan: ${formatIdr(dashboard!['income'] as String)}',
                    ),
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
                              onPressed: busy ? null : () => _showLinks(item),
                              child: const Text('Lihat realisasi'),
                            ),
                            if (transactionDetails.containsKey(item['id']))
                              Text(
                                'Sumber: ${transactionDetails[item['id']]!['income_source'] ?? 'Belum diketahui'} / Penandaan: ${const {'mandatory': 'Wajib', 'flexible': 'Fleksibel', 'unspecified': 'Tidak ditentukan'}[transactionDetails[item['id']]!['essentiality']] ?? 'Belum ditentukan'}',
                              ),
                            if (linkedDetails.containsKey(item['id'])) ...[
                              if (linkedDetails[item['id']]!.isEmpty)
                                const Text('Tidak ada realisasi tertaut.'),
                              for (final a in linkedDetails[item['id']]!)
                                Text(
                                  'Occurrence ${a['occurrence_on']} / ${a['schedule_id']}: ${formatIdr(a['amount'] as String)}',
                                ),
                            ],
                            TextButton(
                              onPressed: busy ? null : () => _existing(item),
                              child: const Text('Edit'),
                            ),
                            TextButton(
                              onPressed: busy
                                  ? null
                                  : () => _existing(item, deleting: true),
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
