import 'package:flutter/material.dart';

import 'ledger_repository.dart';
import 'dashboard_view.dart';
import 'transaction_card.dart';
import 'display_time.dart';
import 'money_input.dart';
import 'transaction_time_field.dart';
import '../../ui/panels.dart';
import '../warnings/push_permission.dart';

class LedgerScreen extends StatefulWidget {
  const LedgerScreen({
    super.key,
    required this.repository,
    required this.logout,
    this.pushPermissions,
    this.pushSession,
    this.resume = 0,
  });
  final LedgerRepository repository;
  final PushPermissionGateway? pushPermissions;
  final PushSession? pushSession;
  final int resume;
  final Future<void> Function() logout;
  @override
  State<LedgerScreen> createState() => _LedgerScreenState();
}

class _LedgerScreenState extends State<LedgerScreen> {
  Map<String, dynamic>? setup, dashboard;
  Map<String, dynamic>? warnings;
  final items = <Map<String, dynamic>>[];
  String? cursor, error;
  String? amountError, timeError;
  final contentScroll = ScrollController();
  bool busy = false,
      transactions = false,
      editing = false,
      review = false,
      correction = false;
  bool planningTab = false, projectionTab = false, assistantTab = false;
  final expandedTransactions = <String>{};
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
  bool leaving = false, needsReload = false;
  PushSession? push;
  final planningLock = ValueNotifier<bool>(true);
  final assistantLock = ValueNotifier<bool>(true);
  final idleLock = ValueNotifier<bool>(false);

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
      push =
          widget.pushSession ??
          PushSession(widget.repository, widget.pushPermissions!);
      _syncPush();
    }
    _load();
  }

  @override
  void dispose() {
    contentScroll.dispose();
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
    planningLock.dispose();
    assistantLock.dispose();
    idleLock.dispose();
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
      Map<String, dynamic>? warningSnapshot;
      try {
        warningSnapshot = await widget.repository.read('warnings');
      } catch (_) {
        // Dashboard tetap dapat ditampilkan ketika pemeriksaan warning gagal.
      }
      if (!mounted || leaving) return;
      if ((d != null && d['financial_revision'] != s['financial_revision']) ||
          (page['financial_revision'] != null &&
              page['financial_revision'] != s['financial_revision'])) {
        throw LedgerFailure.stale;
      }
      setState(() {
        needsReload = false;
        expandedTransactions.clear();
        linkedDetails.clear();
        transactionDetails.clear();
        setup = s;
        dashboard = d;
        warnings = warningSnapshot;
        if (s['opening_at'] == null && when.text.isEmpty) {
          when.text = effectiveTimeIso(DateTime.now());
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
      amountError = null;
      timeError = null;
      if (anchor) {
        amount.text = setup?['opening_balance'] as String? ?? '';
        when.text = setup?['opening_at'] as String? ?? '';
      } else {
        amount.text = item?['amount'] as String? ?? '';
        when.text =
            item?['occurred_at'] as String? ?? effectiveTimeIso(DateTime.now());
      }
      safe.text = setup?['safe_balance'] as String? ?? '';
      category.text = item?['category'] as String? ?? '';
      note.text = item?['note'] as String? ?? '';
      kind = item?['kind'] as String? ?? 'expense';
    });
  }

  void _toggleTransaction(Map<String, dynamic> item) {
    if (busy || needsReload) return;
    final id = item['id'] as String;
    if (expandedTransactions.contains(id)) {
      setState(() => expandedTransactions.remove(id));
    } else {
      setState(() => expandedTransactions.add(id));
      if (!transactionDetails.containsKey(id)) _showLinks(item);
    }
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
    FocusManager.instance.primaryFocus?.unfocus();
    if (!anchorForm) {
      final canonical = canonicalMoneyInput(amount.text);
      final validTime =
          RegExp(r'(Z|[+-]\d\d:\d\d)$').hasMatch(when.text) &&
          DateTime.tryParse(when.text) != null;
      setState(() {
        amountError = canonical == null || canonical == '0.00'
            ? 'Isi nominal lebih dari nol, maksimal dua angka desimal. Tanpa pemisah ribuan.'
            : null;
        timeError = validTime
            ? null
            : 'Pilih tanggal dan jam atau periksa format waktu beserta zona waktunya.';
      });
      if (amountError != null || timeError != null) {
        setState(() => error = 'Periksa kolom yang ditandai sebelum meninjau.');
        if (contentScroll.hasClients) contentScroll.jumpTo(0);
        return;
      }
      amount.text = canonical!;
    }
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
    amount.text = value!;
    if (anchorForm) safe.text = threshold ?? '';
    when.text = effectiveTimeIso(instant!);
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
    if (contentScroll.hasClients) contentScroll.jumpTo(0);
  }

  Widget transactionFooter() => SafeArea(
    child: Padding(
      padding: const EdgeInsets.fromLTRB(24, 12, 24, 8),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          FilledButton(
            onPressed: busy
                ? null
                : review
                ? _save
                : _review,
            child: Text(
              review
                  ? pending?.method == 'DELETE'
                        ? 'Konfirmasi hapus'
                        : 'Konfirmasi simpan'
                  : 'Tinjau',
            ),
          ),
          if (!busy && (!review || error == null))
            TextButton(
              onPressed: () => setState(() {
                if (!review || pending?.method == 'DELETE') editing = false;
                review = false;
                pending = null;
              }),
              child: Text(
                review
                    ? pending?.method == 'DELETE'
                          ? 'Batal hapus'
                          : 'Koreksi'
                    : 'Batal',
              ),
            ),
        ],
      ),
    ),
  );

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

  Future<void> _openAssistant() async {
    final manual = await Navigator.of(context).pushNamed('/assistant');
    if (manual == true && mounted && !leaving) {
      _form();
    }
  }

  String _compactIdr(String amount) => formatIdr(amount).replaceAll(',00', '');

  Widget _homeHeader(BuildContext context) => Padding(
    padding: const EdgeInsets.fromLTRB(24, 22, 24, 8),
    child: Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'HEBAT',
                style: Theme.of(context).textTheme.headlineSmall?.copyWith(
                  color: const Color(0xFF216B54),
                  fontWeight: FontWeight.w800,
                  letterSpacing: -0.6,
                ),
              ),
              Text(
                'WIB · ${setup?['timezone'] ?? 'Asia/Jakarta'}',
                style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                  color: const Color(0xFF765E5B),
                ),
              ),
            ],
          ),
        ),
        OutlinedButton(
          onPressed: () => Navigator.of(context).pushNamed('/profile'),
          style: OutlinedButton.styleFrom(
            foregroundColor: const Color(0xFF6E1D2D),
            side: const BorderSide(color: Color(0xFF6E1D2D)),
            padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 14),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(16),
            ),
          ),
          child: const Text('Profil'),
        ),
      ],
    ),
  );

  Widget _balanceCard(BuildContext context) {
    final balance = dashboard!['recorded_balance'] as String;
    final opening = dashboard!['period_opening_balance'] as String;
    final closing = dashboard!['period_closing_balance'] as String;
    return Container(
      margin: const EdgeInsets.symmetric(horizontal: 24, vertical: 10),
      padding: const EdgeInsets.fromLTRB(20, 18, 20, 20),
      decoration: BoxDecoration(
        color: const Color(0xFF6E1D2D),
        borderRadius: BorderRadius.circular(22),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'Saldo tercatat',
            style: TextStyle(color: Color(0xFFF7EDE4), fontSize: 14),
          ),
          const SizedBox(height: 8),
          Text(
            _compactIdr(balance),
            style: const TextStyle(
              color: Color(0xFFFFFBF7),
              fontSize: 36,
              height: 1,
              fontWeight: FontWeight.w800,
              letterSpacing: -1.2,
            ),
          ),
          const SizedBox(height: 18),
          Row(
            children: [
              Expanded(
                child: Text(
                  'Awal Okt: ${_compactIdr(opening)}',
                  style: const TextStyle(
                    color: Color(0xFFF7EDE4),
                    fontSize: 13,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
              Text(
                'Akhir: ${_compactIdr(closing)}',
                style: const TextStyle(
                  color: Color(0xFFF7EDE4),
                  fontSize: 13,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _warningCard(BuildContext context) {
    final items =
        (warnings?['items'] as List?)?.cast<Map<String, dynamic>>() ??
        const <Map<String, dynamic>>[];
    if (items.isEmpty) return const SizedBox.shrink();
    final item = items.first;
    final date = item['basis']?['first_below_safe'];
    return InkWell(
      onTap: () => Navigator.of(context).pushNamed(
        '/warnings',
        arguments: {'push': push, 'resume': widget.resume},
      ),
      borderRadius: BorderRadius.circular(18),
      child: Container(
        margin: const EdgeInsets.fromLTRB(24, 4, 24, 12),
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: const Color(0xFFFFF0B8),
          borderRadius: BorderRadius.circular(18),
        ),
        child: RichText(
          text: TextSpan(
            style: Theme.of(context).textTheme.bodyMedium?.copyWith(
              color: const Color(0xFF8E410B),
              fontWeight: FontWeight.w700,
              height: 1.35,
            ),
            children: [
              TextSpan(
                text: date == null
                    ? 'Periksa kondisi arus kas Anda. '
                    : 'Proyeksi saldo turun di bawah batas aman pada $date. ',
              ),
              const TextSpan(
                text: 'Lihat peringatan',
                style: TextStyle(decoration: TextDecoration.underline),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _metricCard(String label, String value, {required bool expense}) =>
      Expanded(
        child: Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: const Color(0xFFFBF7F1),
            borderRadius: BorderRadius.circular(18),
            border: Border.all(color: const Color(0xFFDCCFC0)),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(label, style: const TextStyle(color: Color(0xFF765E5B))),
              const SizedBox(height: 6),
              Text(
                value,
                style: TextStyle(
                  color: expense
                      ? const Color(0xFFC52B1D)
                      : const Color(0xFF216B54),
                  fontSize: 20,
                  fontWeight: FontWeight.w800,
                ),
              ),
            ],
          ),
        ),
      );

  Widget _safeBalanceCard(BuildContext context) {
    final safe = dashboard!['safe_balance'] as String?;
    final below = dashboard!['current_below_safe'] == true;
    return Container(
      margin: const EdgeInsets.only(top: 14),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: const Color(0xFFFBF7F1),
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: const Color(0xFFDCCFC0)),
      ),
      child: Column(
        children: [
          Row(
            children: [
              const Expanded(
                child: Text(
                  'Batas aman',
                  style: TextStyle(fontWeight: FontWeight.w700),
                ),
              ),
              Text(
                safe == null ? 'Belum diatur' : _compactIdr(safe),
                style: const TextStyle(fontWeight: FontWeight.w700),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Container(
            height: 7,
            decoration: BoxDecoration(
              color: below ? const Color(0xFFC52B1D) : const Color(0xFF6E1D2D),
              borderRadius: BorderRadius.circular(8),
            ),
          ),
          const SizedBox(height: 10),
          Align(
            alignment: Alignment.centerLeft,
            child: Text(
              below
                  ? 'Saldo tercatat di bawah batas aman'
                  : safe == null
                  ? 'Batas aman belum diatur; status risiko belum dapat disimpulkan.'
                  : 'Saldo memenuhi batas aman · data server ${dashboard!['as_of']}',
              style: const TextStyle(color: Color(0xFF765E5B)),
            ),
          ),
        ],
      ),
    );
  }

  Widget _categoryCard(BuildContext context) {
    final categories = (dashboard!['categories'] as List)
        .cast<Map<String, dynamic>>();
    return Container(
      margin: const EdgeInsets.only(top: 14),
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 12),
      decoration: BoxDecoration(
        color: const Color(0xFFFBF7F1),
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: const Color(0xFFDCCFC0)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'Pengeluaran per kategori',
            style: TextStyle(fontWeight: FontWeight.w700, fontSize: 16),
          ),
          const SizedBox(height: 12),
          for (final category in categories)
            Padding(
              padding: const EdgeInsets.only(bottom: 10),
              child: Row(
                children: [
                  Expanded(
                    child: Text(category['category'] ?? 'Tanpa kategori'),
                  ),
                  Text(
                    _compactIdr(category['expense'] as String),
                    style: const TextStyle(color: Color(0xFF765E5B)),
                  ),
                ],
              ),
            ),
        ],
      ),
    );
  }

  Widget _homePage(BuildContext context) => SafeArea(
    child: ListView(
      padding: const EdgeInsets.only(bottom: 24),
      children: [
        _homeHeader(context),
        if (busy) const LinearProgressIndicator(minHeight: 2),
        if (error != null)
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 8),
            child: Text(error!),
          ),
        if (dashboard != null) ...[
          _balanceCard(context),
          _warningCard(context),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 24),
            child: Row(
              children: [
                _metricCard(
                  'Pemasukan',
                  _compactIdr(dashboard!['income'] as String),
                  expense: false,
                ),
                const SizedBox(width: 12),
                _metricCard(
                  'Pengeluaran',
                  _compactIdr(dashboard!['expense'] as String),
                  expense: true,
                ),
              ],
            ),
          ),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 24),
            child: _safeBalanceCard(context),
          ),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 24),
            child: _categoryCard(context),
          ),
          const SizedBox(height: 18),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 24),
            child: FilledButton(
              onPressed: busy ? null : () => _form(),
              style: FilledButton.styleFrom(
                backgroundColor: const Color(0xFF6E1D2D),
                minimumSize: const Size.fromHeight(52),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(16),
                ),
              ),
              child: const Text('Tambah transaksi'),
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(24, 10, 24, 0),
            child: OutlinedButton(
              onPressed: busy ? null : () => _form(anchor: true),
              style: OutlinedButton.styleFrom(
                foregroundColor: const Color(0xFF6E1D2D),
                minimumSize: const Size.fromHeight(52),
                side: const BorderSide(color: Color(0xFF6E1D2D)),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(16),
                ),
              ),
              child: const Text('Koreksi saldo awal / batas aman'),
            ),
          ),
        ],
      ],
    ),
  );

  Widget _transactionCard(Map<String, dynamic> item) {
    final income = item['kind'] == 'income';
    final details = transactionDetails[item['id']];
    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: const Color(0xFFFBF7F1),
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: const Color(0xFFDCCFC0)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  item['note'] as String? ?? 'Transaksi tanpa catatan',
                  style: const TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ),
              Text(
                '${income ? '+' : '-'}${formatIdr(item['amount'] as String).replaceAll(',00', '')}',
                style: TextStyle(
                  color: income
                      ? const Color(0xFF216B54)
                      : const Color(0xFFC52B1D),
                  fontSize: 18,
                  fontWeight: FontWeight.w800,
                ),
              ),
            ],
          ),
          const SizedBox(height: 4),
          Text(
            '${income ? 'Pemasukan' : item['category'] ?? 'Pengeluaran'} · ${item['occurred_at']}',
            style: const TextStyle(color: Color(0xFF765E5B)),
          ),
          if (details != null)
            Padding(
              padding: const EdgeInsets.only(top: 10),
              child: Text(
                'Sumber: ${details['income_source'] ?? 'Belum diketahui'} · ${details['essentiality'] ?? 'Belum ditentukan'}',
                style: const TextStyle(color: Color(0xFF765E5B)),
              ),
            ),
          if (linkedDetails.containsKey(item['id']))
            Container(
              margin: const EdgeInsets.only(top: 10),
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                color: const Color(0xFFEEDBD5),
                borderRadius: BorderRadius.circular(10),
              ),
              child: Text(
                linkedDetails[item['id']]!.isEmpty
                    ? 'Tidak ada realisasi tertaut.'
                    : 'Terhubung ke jadwal: ${linkedDetails[item['id']]!.first['schedule_id']}',
              ),
            ),
          const SizedBox(height: 12),
          Row(
            children: [
              Expanded(
                child: OutlinedButton(
                  onPressed: busy ? null : () => _existing(item),
                  style: OutlinedButton.styleFrom(
                    foregroundColor: const Color(0xFF6E1D2D),
                    minimumSize: const Size.fromHeight(48),
                    side: const BorderSide(color: Color(0xFF6E1D2D)),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(14),
                    ),
                  ),
                  child: const Text('Edit'),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: OutlinedButton(
                  onPressed: busy
                      ? null
                      : () => _existing(item, deleting: true),
                  style: OutlinedButton.styleFrom(
                    foregroundColor: const Color(0xFFC52B1D),
                    minimumSize: const Size.fromHeight(48),
                    side: const BorderSide(color: Color(0xFFC52B1D)),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(14),
                    ),
                  ),
                  child: const Text('Hapus'),
                ),
              ),
            ],
          ),
          TextButton(
            onPressed: busy ? null : () => _showLinks(item),
            child: const Text('Lihat realisasi'),
          ),
        ],
      ),
    );
  }

  Widget _transactionListPage(BuildContext context) => Scaffold(
    backgroundColor: const Color(0xFFEFE6DA),
    body: SafeArea(
      child: ListView(
        padding: const EdgeInsets.fromLTRB(24, 28, 24, 24),
        children: [
          Row(
            children: [
              const Expanded(
                child: Text(
                  'Transaksi',
                  style: TextStyle(fontSize: 26, fontWeight: FontWeight.w800),
                ),
              ),
              FilledButton(
                onPressed: busy ? null : () => _form(),
                style: FilledButton.styleFrom(
                  backgroundColor: const Color(0xFF6E1D2D),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(14),
                  ),
                ),
                child: const Text('Tambah'),
              ),
            ],
          ),
          if (busy)
            const Padding(
              padding: EdgeInsets.only(top: 12),
              child: LinearProgressIndicator(minHeight: 2),
            ),
          if (error != null)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 12),
              child: Text(error!),
            ),
          const SizedBox(height: 16),
          if (items.isEmpty) const Text('Belum ada transaksi terkonfirmasi.'),
          for (final item in items) _transactionCard(item),
          if (cursor != null)
            OutlinedButton(
              onPressed: busy ? null : _more,
              style: OutlinedButton.styleFrom(
                foregroundColor: const Color(0xFF6E1D2D),
                minimumSize: const Size.fromHeight(50),
                side: const BorderSide(color: Color(0xFF6E1D2D)),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(14),
                ),
              ),
              child: const Text('Muat berikutnya'),
            ),
        ],
      ),
    ),
    bottomNavigationBar: _bottomNav(context, selectedIndex: 1),
  );

  Widget _transactionFormPage(BuildContext context) => Scaffold(
    backgroundColor: const Color(0xFFEFE6DA),
    body: SafeArea(
      child: ListView(
        padding: const EdgeInsets.fromLTRB(24, 28, 24, 24),
        children: [
          Text(
            anchorForm
                ? 'Koreksi saldo awal'
                : editingId == null
                ? 'Tambah transaksi'
                : 'Edit transaksi',
            style: const TextStyle(fontSize: 26, fontWeight: FontWeight.w800),
          ),
          if (error != null)
            Padding(
              padding: const EdgeInsets.only(top: 12),
              child: Text(error!),
            ),
          const SizedBox(height: 18),
          if (!review) ...[
            if (!anchorForm)
              Row(
                children: [
                  Expanded(
                    child: _formChoice(
                      'Pengeluaran',
                      kind == 'expense',
                      () => setState(() => kind = 'expense'),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: _formChoice(
                      'Pemasukan',
                      kind == 'income',
                      () => setState(() => kind = 'income'),
                    ),
                  ),
                ],
              ),
            _formField('Nominal IDR (contoh 25000.00)', amount),
            Padding(
              padding: const EdgeInsets.only(top: 14),
              child: EffectiveTimeField(
                controller: when,
                enabled: !busy && !needsReload,
                errorText: timeError,
              ),
            ),
            if (!anchorForm) ...[
              _formField('Kategori', category),
              _formField('Catatan', note),
              _formField('Sumber pemasukan opsional', incomeSource),
              Row(
                children: [
                  Expanded(
                    child: _formChoice(
                      'Wajib',
                      essentiality == 'mandatory',
                      () => setState(() {
                        essentiality = 'mandatory';
                        metadataTouched = true;
                      }),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: _formChoice(
                      'Fleksibel',
                      essentiality == 'flexible',
                      () => setState(() {
                        essentiality = 'flexible';
                        metadataTouched = true;
                      }),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: _formChoice(
                      'Belum ditentukan',
                      essentiality == null,
                      () => setState(() {
                        essentiality = null;
                        metadataTouched = true;
                      }),
                    ),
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
                          value: '${o['schedule_id']}/${o['occurrence_on']}',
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
                  onPressed: busy ? null : () => _chooseOccurrences(more: true),
                  child: const Text('Pilihan occurrence berikutnya'),
                ),
              const Text(
                'Alokasi hanya atas pilihan Anda. Backend memvalidasi arah, nominal, dan sisa.',
              ),
            ] else
              _formField('Batas aman opsional', safe),
          ],
          if (review) ...[
            const SizedBox(height: 14),
            _formReviewCard(),
          ] else ...[
            const SizedBox(height: 24),
            Row(
              children: [
                Expanded(
                  child: OutlinedButton(
                    onPressed: busy
                        ? null
                        : () => setState(() => editing = false),
                    style: OutlinedButton.styleFrom(
                      foregroundColor: const Color(0xFF6E1D2D),
                      minimumSize: const Size.fromHeight(50),
                      side: const BorderSide(color: Color(0xFF6E1D2D)),
                    ),
                    child: const Text('Batal'),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  flex: 2,
                  child: FilledButton(
                    onPressed: busy || needsReload ? null : _review,
                    style: FilledButton.styleFrom(
                      backgroundColor: const Color(0xFF6E1D2D),
                      minimumSize: const Size.fromHeight(50),
                    ),
                    child: const Text('Tinjau'),
                  ),
                ),
              ],
            ),
          ],
        ],
      ),
    ),
    bottomNavigationBar: _bottomNav(context, selectedIndex: 1),
  );

  Widget _formField(String label, TextEditingController controller) => Padding(
    padding: const EdgeInsets.only(top: 14),
    child: TextField(
      controller: controller,
      enabled: !busy,
      keyboardType: controller == amount || controller == safe
          ? TextInputType.numberWithOptions(
              decimal: true,
              signed: controller == amount && anchorForm,
            )
          : TextInputType.text,
      onChanged: controller == incomeSource
          ? (_) => metadataTouched = true
          : null,
      decoration: InputDecoration(
        labelText: label,
        errorText: controller == amount
            ? amountError
            : controller == safe
            ? safeError
            : null,
        errorMaxLines: 3,
        helperText: controller == amount || controller == safe
            ? 'Rupiah bulat boleh, tanpa pemisah ribuan.'
            : null,
        filled: true,
        fillColor: const Color(0xFFFBF7F1),
        border: OutlineInputBorder(borderRadius: BorderRadius.circular(16)),
      ),
    ),
  );

  Widget _formChoice(String label, bool selected, VoidCallback onTap) =>
      OutlinedButton(
        onPressed: busy ? null : onTap,
        style: OutlinedButton.styleFrom(
          foregroundColor: const Color(0xFF6E1D2D),
          backgroundColor: selected ? const Color(0xFFFFDAD8) : null,
          minimumSize: const Size.fromHeight(50),
          side: BorderSide(
            color: selected ? const Color(0xFF6E1D2D) : const Color(0xFFCDBEAF),
          ),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(14),
          ),
        ),
        child: Text(label),
      );

  Widget _formReviewCard() => Container(
    padding: const EdgeInsets.all(16),
    decoration: BoxDecoration(
      color: const Color(0xFFFBF7F1),
      borderRadius: BorderRadius.circular(18),
      border: Border.all(color: const Color(0xFF6E1D2D)),
    ),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text('Nominal: ${formatIdr(amount.text)}'),
        Text('Waktu: ${formatEffectiveTime(when.text)}'),
        if (!anchorForm) ...[
          for (final a in allocations)
            Text(
              'Realisasi: ${a['schedule_id']}/${a['occurrence_on']} / ${formatIdr(a['amount'] as String)}',
            ),
          Text(
            'Sumber: ${incomeSource.text.isEmpty ? 'Belum diketahui' : incomeSource.text}',
          ),
          Text('Penandaan: ${essentiality ?? 'Belum ditentukan'}'),
          Text(kind == 'income' ? 'Pemasukan' : 'Pengeluaran'),
          Text('Kategori: ${category.text}'),
          Text('Catatan: ${note.text}'),
          Text('Penandaan: ${essentiality ?? 'Belum ditentukan'}'),
        ] else
          Text(
            'Batas aman: ${safe.text.isEmpty ? 'Belum diatur' : formatIdr(safe.text)}',
          ),
        const SizedBox(height: 12),
        FilledButton(
          onPressed: busy ? null : _save,
          style: FilledButton.styleFrom(
            backgroundColor: const Color(0xFF6E1D2D),
          ),
          child: Text(
            pending?.method == 'DELETE'
                ? 'Konfirmasi hapus'
                : 'Konfirmasi simpan',
          ),
        ),
        TextButton(
          onPressed: busy ? null : () => setState(() => review = false),
          child: const Text('Koreksi'),
        ),
      ],
    ),
  );

  Widget _bottomNav(
    BuildContext context, {
    int selectedIndex = 0,
  }) => NavigationBar(
    selectedIndex: selectedIndex,
    backgroundColor: const Color(0xFFFBF7F1),
    indicatorColor: const Color(0xFFF0DFD5),
    destinations: const [
      NavigationDestination(icon: Icon(Icons.home_outlined), label: 'Beranda'),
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
      switch (index) {
        case 0:
          setState(() {
            transactions = false;
            editing = false;
          });
        case 1:
          setState(() => transactions = true);
        case 2:
          Navigator.of(context)
              .pushNamed('/planning', arguments: {'initialProjection': false})
              .then((_) => _load());
        case 3:
          Navigator.of(context)
              .pushNamed('/planning', arguments: {'initialProjection': true})
              .then((_) => _load());
        case 4:
          _openAssistant();
      }
    },
  );

  bool get focusedPage => editing || planningTab || assistantTab || warningsTab;

  ValueNotifier<bool> get activeNavigationLock => planningTab
      ? planningLock
      : assistantTab
      ? assistantLock
      : idleLock;
  int get selectedSection => planningTab
      ? 3
      : assistantTab
      ? 2
      : transactions
      ? 1
      : 0;

  void _selectSection(int index) {
    if (busy || leaving || pending != null || activeNavigationLock.value) {
      return;
    }
    if (!profileTab && selectedSection == index) return;
    final leavingChild = planningTab || assistantTab;
    if (index == 2) assistantLock.value = true;
    if (index == 3) planningLock.value = true;
    setState(() {
      transactions = index == 1;
      assistantTab = index == 2;
      planningTab = index == 3;
      projectionTab = index == 3;
      profileTab = false;
      warningsTab = false;
    });
    if (leavingChild) _load();
  }

  void _showSchedules() {
    if (busy || leaving || pending != null) return;
    planningLock.value = true;
    setState(() {
      planningTab = true;
      projectionTab = false;
      profileTab = false;
      transactions = false;
    });
  }

  void _showWarnings() {
    if (busy || leaving || pending != null) return;
    setState(() {
      warningsTab = true;
      profileTab = false;
      transactions = false;
    });
  }

  Future<void> _logout() async {
    if (busy) return;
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
      error = null;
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
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(
      title: Text(
        editing || setup != null && !anchored
            ? anchorForm
                  ? 'Saldo awal'
                  : review
                  ? pending?.method == 'DELETE'
                        ? 'Hapus transaksi'
                        : 'Periksa transaksi'
                  : editingId == null
                  ? 'Tambah transaksi'
                  : 'Edit transaksi'
            : warningsTab
            ? 'Peringatan'
            : assistantTab
            ? 'Asisten'
            : planningTab
            ? 'Proyeksi'
            : profileTab
            ? 'Profil akun'
            : transactions
            ? 'Transaksi'
            : 'Beranda',
      ),
      leading: profileTab && !editing
          ? BackButton(onPressed: busy ? null : () => _selectSection(0))
          : null,
      actions: [
        if (leaving)
          TextButton(
            onPressed: busy ? null : _logout,
            child: const Text('Coba keluar lagi'),
          )
        else if (setup != null && !anchored)
          TextButton(
            onPressed: busy ? null : _logout,
            child: const Text('Keluar'),
          )
        else if (!focusedPage && !profileTab) ...[
          IconButton(
            tooltip: 'Muat ulang',
            onPressed: busy ? null : _load,
            icon: const Icon(Icons.refresh_rounded),
          ),
          IconButton(
            tooltip: 'Peringatan',
            onPressed: busy ? null : _showWarnings,
            icon: const Icon(Icons.notifications_none_rounded),
          ),
          IconButton(
            tooltip: 'Profil akun',
            onPressed: busy
                ? null
                : () => setState(() {
                    profileTab = true;
                    transactions = false;
                  }),
            icon: const Icon(Icons.account_circle_outlined),
          ),
        ],
      ],
    ),
    bottomNavigationBar:
        editing && !anchorForm && MediaQuery.viewInsetsOf(context).bottom == 0
        ? transactionFooter()
        : anchored &&
              !editing &&
              !warningsTab &&
              !profileTab &&
              !leaving &&
              !(assistantTab && MediaQuery.viewInsetsOf(context).bottom > 0)
        ? ValueListenableBuilder<bool>(
            valueListenable: activeNavigationLock,
            builder: (context, locked, _) => Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                if (transactions)
                  Padding(
                    padding: const EdgeInsets.fromLTRB(24, 12, 24, 8),
                    child: SizedBox(
                      width: double.infinity,
                      child: FilledButton.icon(
                        onPressed: busy || needsReload ? null : () => _form(),
                        icon: const Icon(Icons.add),
                        label: const Text('Tambah transaksi'),
                      ),
                    ),
                  ),
                NavigationBar(
                  selectedIndex: selectedSection,
                  onDestinationSelected: busy || locked ? null : _selectSection,
                  destinations: [
                    NavigationDestination(
                      icon: Icon(Icons.home_outlined),
                      selectedIcon: Icon(Icons.home_rounded),
                      enabled: !busy && !locked,
                      label: 'Beranda',
                    ),
                    NavigationDestination(
                      icon: Icon(Icons.receipt_long_outlined),
                      selectedIcon: Icon(Icons.receipt_long_rounded),
                      enabled: !busy && !locked,
                      label: 'Transaksi',
                    ),
                    NavigationDestination(
                      icon: Icon(Icons.chat_bubble_outline_rounded),
                      enabled: !busy && !locked,
                      label: 'Asisten',
                    ),
                    NavigationDestination(
                      icon: Icon(Icons.timeline_rounded),
                      enabled: !busy && !locked,
                      label: 'Proyeksi',
                    ),
                  ],
                ),
              ],
            ),
          )
        : null,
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
            navigationLock: assistantLock,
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
            navigationLock: planningLock,
            key: ValueKey(projectionTab),
            repository: widget.repository,
            initialProjection: projectionTab,
            close: () {
              setState(() => planningTab = false);
              _load();
            },
          )
        : ListView(
            controller: contentScroll,
            keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
            key: ValueKey(
              editing
                  ? 'editor'
                  : profileTab
                  ? 'profile'
                  : transactions
                  ? 'transactions'
                  : 'home',
            ),
            padding: const EdgeInsets.all(24),
            children: [
              if (busy) const LinearProgressIndicator(),
              if (error != null) Text(error!),
              if (setup != null) ...[
                if ((editing || !anchored) && anchorForm)
                  Text('Zona waktu: ${setup!['timezone']}'),
                if (editing || !anchored) ...[
                  if (!review) ...[
                    if (anchorForm) ...[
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
                      TextField(
                        controller: safe,
                        decoration: const InputDecoration(
                          labelText: 'Batas aman opsional',
                        ),
                      ),
                    ] else ...[
                      UiPanel(
                        title: 'Nominal dan jenis',
                        icon: Icons.payments_outlined,
                        children: [
                          DropdownButton<String>(
                            isExpanded: true,
                            value: kind,
                            items: const [
                              DropdownMenuItem(
                                value: 'expense',
                                child: Text('Pengeluaran'),
                              ),
                              DropdownMenuItem(
                                value: 'income',
                                child: Text('Pemasukan'),
                              ),
                            ],
                            onChanged: busy
                                ? null
                                : (v) => setState(() => kind = v!),
                          ),
                          TextField(
                            key: const Key('transaction-amount'),
                            controller: amount,
                            enabled: !busy,
                            keyboardType: const TextInputType.numberWithOptions(
                              decimal: true,
                            ),
                            textInputAction: TextInputAction.done,
                            onSubmitted: (_) =>
                                FocusManager.instance.primaryFocus?.unfocus(),
                            style: Theme.of(context).textTheme.headlineSmall
                                ?.copyWith(fontWeight: FontWeight.w600),
                            decoration: InputDecoration(
                              labelText: 'Nominal',
                              prefixText: 'Rp ',
                              hintText: '25000',
                              errorText: amountError,
                              errorMaxLines: 4,
                              helperText:
                                  'Tanpa pemisah ribuan. Contoh: 25000 atau 25000,50.',
                              helperMaxLines: 3,
                              border: const OutlineInputBorder(),
                            ),
                          ),
                        ],
                      ),
                      UiPanel(
                        title: 'Waktu transaksi',
                        icon: Icons.schedule_outlined,
                        children: [
                          TransactionTimeField(
                            controller: when,
                            timezone: setup!['timezone'] as String,
                            enabled: !busy,
                            errorText: timeError,
                          ),
                          const Text(
                            'Catat transaksi yang sudah terjadi. Gunakan Jadwal untuk rencana mendatang.',
                          ),
                        ],
                      ),
                      UiPanel(
                        title: 'Keterangan (opsional)',
                        children: [
                          TextField(
                            controller: category,
                            maxLength: 80,
                            enabled: !busy,
                            decoration: const InputDecoration(
                              labelText: 'Kategori opsional',
                              hintText: 'Contoh: Makan',
                              border: OutlineInputBorder(),
                            ),
                          ),
                          TextField(
                            controller: note,
                            maxLength: 500,
                            enabled: !busy,
                            minLines: 2,
                            maxLines: 4,
                            decoration: const InputDecoration(
                              labelText: 'Catatan opsional',
                              hintText: 'Tambahkan detail transaksi',
                              border: OutlineInputBorder(),
                            ),
                          ),
                        ],
                      ),
                    ],
                    if (!anchorForm) ...[
                      UiPanel(
                        children: [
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
                                isExpanded: true,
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
                        ],
                      ),
                      UiPanel(
                        children: [
                          ExpansionTile(
                            title: const Text('Hubungkan ke jadwal (opsional)'),
                            tilePadding: EdgeInsets.zero,
                            shape: const Border(),
                            collapsedShape: const Border(),
                            children: [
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
                                child: const Text(
                                  'Pilih occurrence untuk realisasi',
                                ),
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
                                      : (v) => setState(
                                          () => selectedOccurrence = v,
                                        ),
                                ),
                                TextField(
                                  controller: allocationAmount,
                                  decoration: const InputDecoration(
                                    labelText:
                                        'Nominal realisasi IDR (100000.00)',
                                  ),
                                ),
                                TextButton(
                                  onPressed: busy ? null : _addAllocation,
                                  child: const Text(
                                    'Tambahkan realisasi ke review',
                                  ),
                                ),
                              ],
                              if (occurrenceNext != null)
                                TextButton(
                                  onPressed: busy
                                      ? null
                                      : () => _chooseOccurrences(more: true),
                                  child: const Text(
                                    'Pilihan occurrence berikutnya',
                                  ),
                                ),
                              const Text(
                                'Alokasi hanya atas pilihan Anda. Backend memvalidasi arah, nominal, dan sisa.',
                              ),
                            ],
                          ),
                        ],
                      ),
                    ],
                    if (anchorForm)
                      FilledButton(
                        onPressed: busy ? null : _review,
                        child: const Text('Tinjau'),
                      ),
                  ] else ...[
                    UiPanel(
                      title: pending?.method == 'DELETE'
                          ? 'Tinjau penghapusan'
                          : 'Periksa sebelum menyimpan',
                      icon: Icons.fact_check_outlined,
                      children: [
                        Text(
                          '${anchorForm ? 'Tinjau' : 'Nominal'}: ${formatIdr(amount.text)}',
                          style: Theme.of(context).textTheme.headlineSmall
                              ?.copyWith(fontWeight: FontWeight.w600),
                        ),
                        if (!anchorForm)
                          Text(kind == 'income' ? 'Pemasukan' : 'Pengeluaran'),
                        Text(
                          'Waktu: ${formatLedgerTime(when.text, setup!['timezone'] as String, time: true)}',
                        ),
                        if (anchorForm)
                          Text(
                            'Batas aman: ${safe.text.isEmpty ? 'Belum diatur' : formatIdr(safe.text)}',
                          )
                        else ...[
                          Text(
                            'Kategori: ${category.text.isEmpty ? 'Tanpa kategori' : category.text}',
                          ),
                          Text(
                            'Catatan: ${note.text.isEmpty ? 'Tidak ada' : note.text}',
                          ),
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
                        ExpansionTile(
                          title: const Text('Waktu lengkap'),
                          children: [SelectableText(when.text)],
                        ),
                      ],
                    ),
                    if (!anchorForm && pending?.method != 'DELETE')
                      const Text(
                        'Transaksi baru tersimpan setelah Anda menekan Konfirmasi simpan.',
                      ),
                    if (anchorForm)
                      FilledButton(
                        onPressed: busy ? null : _save,
                        child: Text(
                          pending?.method == 'DELETE'
                              ? 'Konfirmasi hapus'
                              : 'Konfirmasi simpan',
                        ),
                      ),
                    if (anchorForm && error == null)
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
                  if (anchorForm && pending == null && anchored)
                    TextButton(
                      onPressed: () => setState(() => editing = false),
                      child: const Text('Batal'),
                    ),
                ] else ...[
                  if (profileTab) ...[
                    const Text('Akun terhubung'),
                    Text('Revisi finansial: $revision'),
                    Text(
                      setup?['onboarding_complete'] == true
                          ? 'Data awal telah dikonfirmasi.'
                          : 'Onboarding finansial belum lengkap.',
                    ),
                    Text('Zona waktu: ${setup!['timezone']}'),
                    const SizedBox(height: 24),
                    OutlinedButton(
                      onPressed: busy || needsReload
                          ? null
                          : () => _form(anchor: true),
                      child: const Text('Koreksi saldo awal / batas aman'),
                    ),
                    TextButton(
                      onPressed: busy ? null : _showSchedules,
                      child: const Text('Jadwal'),
                    ),
                    TextButton(
                      onPressed: busy ? null : _showWarnings,
                      child: const Text('Peringatan'),
                    ),
                    const SizedBox(height: 24),
                    OutlinedButton(
                      onPressed: busy ? null : _logout,
                      child: const Text('Keluar'),
                    ),
                  ],
                  if (!transactions && !profileTab && dashboard != null)
                    DashboardView(
                      snapshot: dashboard!,
                      setup: setup!,
                      add: busy || needsReload ? null : () => _form(),
                      anchor: busy || needsReload
                          ? null
                          : () => _form(anchor: true),
                      schedules: busy ? null : _showSchedules,
                      warnings: busy ? null : _showWarnings,
                    ),
                  if (transactions) ...[
                    if (items.isEmpty) const Text('Belum ada transaksi.'),
                    if (!ledgerZoneSupported(setup!['timezone'] as String))
                      Text(
                        'Waktu ditampilkan dalam UTC. Zona akun: ${setup!['timezone']}.',
                      ),
                    for (final item in items)
                      TransactionCard(
                        key: ValueKey(item['id']),
                        item: item,
                        timezone: setup!['timezone'] as String,
                        expanded: expandedTransactions.contains(item['id']),
                        loading:
                            busy && !transactionDetails.containsKey(item['id']),
                        details: transactionDetails[item['id']],
                        links: linkedDetails[item['id']],
                        open: busy || needsReload
                            ? null
                            : () => _toggleTransaction(item),
                        edit: busy || needsReload
                            ? null
                            : () => _existing(item),
                        delete: busy || needsReload
                            ? null
                            : () => _existing(item, deleting: true),
                      ),
                    if (cursor != null)
                      TextButton(
                        onPressed: busy ? null : _more,
                        child: const Text('Muat berikutnya'),
                      ),
                  ],
                ],
              ],
              if (pending == null &&
                  !leaving &&
                  (editing || !anchored || profileTab))
                OutlinedButton(
                  onPressed: busy ? null : _load,
                  child: const Text('Muat ulang'),
                ),
            ],
          ),
  );
}
