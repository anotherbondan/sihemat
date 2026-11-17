import '../../ui/interaction.dart';
import '../../ui/text_field.dart';
import 'transaction_report_screen.dart';
import 'monthly_transactions_view.dart';
import 'package:flutter/material.dart';

import 'ledger_repository.dart' hide canonicalMoneyInput;
import 'effective_time.dart';
import 'dashboard_view.dart';
import 'transaction_card.dart';
import 'transaction_review.dart';
import 'display_time.dart';
import 'money_input.dart';
import 'transaction_time_field.dart';
import '../../ui/panels.dart';
import '../warnings/push_permission.dart';
import '../warnings/warnings_screen.dart';
import '../assistant/assistant_screen.dart';
import '../planning/planning_screen.dart';

class LedgerScreen extends StatefulWidget {
  const LedgerScreen({
    super.key,
    required this.repository,
    required this.logout,
    this.pushPermissions,
    this.pushSession,
    this.resume = 0,
    this.exampleData = false,
  });
  final LedgerRepository repository;
  final PushPermissionGateway? pushPermissions;
  final PushSession? pushSession;
  final int resume;
  final bool exampleData;
  final Future<void> Function() logout;
  @override
  State<LedgerScreen> createState() => _LedgerScreenState();
}

class _LedgerScreenState extends State<LedgerScreen> {
  Map<String, dynamic>? setup, dashboard;
  Map<String, dynamic>? warnings;
  final items = <Map<String, dynamic>>[];
  String? cursor, error;
  String? amountError, timeError, safeError;
  final contentScroll = ScrollController();
  final planningScroll = ScrollController();
  final assistantScroll = ScrollController();
  final reportScroll = ScrollController();
  bool busy = false,
      transactions = false,
      editing = false,
      review = false,
      correction = false;
  bool planningTab = false, projectionTab = false, assistantTab = false;
  bool warningsTab = false, profileTab = false;
  bool reportTab = false;
  bool showTransactionList = false;
  Map<String, dynamic>? monthlyReport;
  String? transactionMonth, monthlyError;
  bool? displayedProjection;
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
      if (!busy && pending == null && !focusedPage && !profileTab) _load();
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
    planningScroll.dispose();
    assistantScroll.dispose();
    reportScroll.dispose();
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
  bool get hasActiveWarning {
    if (busy || needsReload || setup == null) return false;
    if (dashboard?['financial_revision'] == revision &&
        dashboard?['safe_balance'] != null &&
        dashboard?['current_below_safe'] == true) {
      return true;
    }
    final snapshot = warnings;
    if (snapshot?['financial_revision'] != revision ||
        snapshot?['items'] is! List) {
      return false;
    }
    return (snapshot!['items'] as List).any(
      (item) =>
          item is Map &&
          item['resolved_at'] == null &&
          const [
            'CURRENT_BELOW_SAFE',
            'FORECAST_BELOW_SAFE',
            'CASHFLOW_DETERIORATED',
          ].contains(item['rule']),
    );
  }

  Future<void> _load() async {
    if (leaving) return;
    setState(() {
      busy = true;
      error = null;
      monthlyReport = null;
      monthlyError = null;
    });
    final loadMonthly =
        transactions && !showTransactionList && !reportTab && !editing;
    try {
      final s = await widget.repository.read('onboarding');
      // Authentication is serialized by AuthRepository; independent HTTP reads overlap.
      final values = await Future.wait<Map<String, dynamic>?>([
        s['opening_at'] == null
            ? Future<Map<String, dynamic>?>.value()
            : widget.repository.read('dashboard'),
        widget.repository.read('transactions'),
        widget.repository
            .read('warnings')
            .then<Map<String, dynamic>?>(
              (value) => value,
              // Warnings remain optional for displaying the dashboard.
              onError: (Object _) => null,
            ),
        loadMonthly
            ? widget.repository
                  .read(
                    transactionMonth == null
                        ? 'transaction-report'
                        : 'transaction-report?month=$transactionMonth',
                  )
                  .then<Map<String, dynamic>?>(
                    (value) => value,
                    onError: (Object _) => null,
                  )
            : Future<Map<String, dynamic>?>.value(),
      ]);
      final d = values[0];
      final page = values[1]!;
      final warningSnapshot = values[2];
      final monthly = values[3];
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
        if (loadMonthly) {
          final summary = monthly?['summary'];
          if (summary is Map<String, dynamic> &&
              summary['financial_revision'] == s['financial_revision'] &&
              summary['categories'] is List &&
              monthly?['items'] is List &&
              monthly?['net_cashflow'] is String) {
            monthlyReport = monthly;
            transactionMonth = summary['period_start'] as String;
          } else {
            monthlyError =
                'Ringkasan belum tersedia atau data berubah. Muat ulang untuk mencoba lagi.';
          }
        }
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
        amount.text = moneyForEditing(
          setup?['opening_balance'] as String? ?? '',
        );
        when.text = setup?['opening_at'] as String? ?? '';
      } else {
        amount.text = item?['amount'] as String? ?? '';
        when.text =
            item?['occurred_at'] as String? ?? effectiveTimeIso(DateTime.now());
      }
      safe.text = moneyForEditing(setup?['safe_balance'] as String? ?? '');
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
    final value = canonicalMoneyInput(amount.text, signed: anchorForm);
    final threshold = safe.text.trim().isEmpty
        ? null
        : canonicalMoneyInput(safe.text);
    final instant = parseEffectiveTime(when.text);
    setState(() {
      amountError = value == null || (!anchorForm && value == '0.00')
          ? anchorForm
                ? 'Isi nominal rupiah, maksimal 2 angka desimal. Tanpa pemisah ribuan.'
                : 'Isi nominal lebih dari nol, maksimal 2 angka desimal. Tanpa pemisah ribuan.'
          : null;
      timeError = instant == null
          ? anchorForm
                ? 'Pilih tanggal saldo awal.'
                : 'Pilih tanggal dan jam efektif.'
          : null;
      safeError = anchorForm && safe.text.trim().isNotEmpty && threshold == null
          ? 'Batas aman harus nol atau positif.'
          : null;
    });
    if (amountError != null || timeError != null || safeError != null) {
      setState(() => error = 'Periksa kolom yang ditandai sebelum meninjau.');
      if (contentScroll.hasClients) contentScroll.jumpTo(0);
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

  Widget transactionFooter({bool inline = false}) => SafeArea(
    top: false,
    bottom: !inline,
    child: Padding(
      padding: inline
          ? const EdgeInsets.only(top: 12)
          : const EdgeInsets.fromLTRB(24, 12, 24, 8),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          UiButton(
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
                editing = false;
                review = false;
                pending = null;
              }),
              child: Text(
                review
                    ? pending?.method == 'DELETE'
                          ? 'Batal hapus'
                          : 'Batal'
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
      AndroidFeedback.success();
      setState(() {
        pending = null;
        review = false;
        editing = false;
        correction = false;
      });
      await _load();
    } catch (e) {
      if (!mounted || leaving) return;
      AndroidFeedback.failure();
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

  bool get focusedPage =>
      editing || planningTab || assistantTab || warningsTab || reportTab;
  bool get homeVisible =>
      anchored && !focusedPage && !profileTab && !transactions && !leaving;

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

  void _selectSection(int index, {bool reselect = false}) {
    if (busy || leaving || pending != null || activeNavigationLock.value) {
      return;
    }
    if (!profileTab &&
        selectedSection == index &&
        (reselect || (!reportTab && !(index == 1 && showTransactionList)))) {
      final controller = planningTab
          ? planningScroll
          : assistantTab
          ? assistantScroll
          : reportTab
          ? reportScroll
          : contentScroll;
      if (controller.hasClients) {
        controller.animateTo(
          controller.position.minScrollExtent,
          duration: const Duration(milliseconds: 300),
          curve: Curves.easeOutCubic,
        );
      }
      return;
    }
    AndroidFeedback.selection();
    final leavingChild = planningTab || assistantTab;
    if (index == 2) assistantLock.value = true;
    if (index == 3) planningLock.value = true;
    setState(() {
      reportTab = false;
      if (index == 1) showTransactionList = false;
      transactions = index == 1;
      assistantTab = index == 2;
      planningTab = index == 3;
      projectionTab = index == 3;
      displayedProjection = index == 3;
      profileTab = false;
      warningsTab = false;
    });
    if (leavingChild || index == 1) _load();
    if (index == 1) _transactionTop();
  }

  void _transactionTop() => WidgetsBinding.instance.addPostFrameCallback((_) {
    if (mounted && contentScroll.hasClients) contentScroll.jumpTo(0);
  });

  void _allTransactions() {
    setState(() => showTransactionList = true);
    _transactionTop();
  }

  void _showSchedules() {
    if (busy || leaving || pending != null) return;
    planningLock.value = true;
    setState(() {
      planningTab = true;
      projectionTab = false;
      displayedProjection = false;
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
      warnings = null;
      monthlyReport = null;
      transactionMonth = null;
      monthlyError = null;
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
    appBar: warningsTab && !leaving
        ? null
        : AppBar(
            flexibleSpace: planningTab
                ? const ColoredBox(
                    color: Color(0xFF6B1D35),
                    child: SizedBox.expand(),
                  )
                : const UiHeaderBackdrop(),
            centerTitle: planningTab ? false : focusedPage || profileTab,
            titleTextStyle: planningTab
                ? const TextStyle(
                    color: Colors.white,
                    fontFamily: 'GeistSans',
                    fontSize: 18,
                    fontWeight: FontWeight.w600,
                  )
                : null,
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
                  ? (displayedProjection ?? projectionTab)
                        ? 'Proyeksi saldo'
                        : 'Jadwal'
                  : profileTab
                  ? 'Profil akun'
                  : transactions
                  ? reportTab
                        ? 'Laporan transaksi'
                        : 'Transaksi'
                  : 'Beranda',
            ),
            leading:
                (reportTab ||
                        profileTab ||
                        planningTab ||
                        transactions && showTransactionList) &&
                    !editing
                ? BackButton(
                    onPressed: busy
                        ? null
                        : () => _selectSection(
                            reportTab || transactions && showTransactionList
                                ? 1
                                : 0,
                          ),
                  )
                : null,
            actions: [
              if (planningTab && widget.exampleData)
                Padding(
                  padding: const EdgeInsets.only(right: 16),
                  child: Center(
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 5,
                      ),
                      decoration: BoxDecoration(
                        color: const Color(0x2EFFFFFF),
                        borderRadius: BorderRadius.circular(999),
                      ),
                      child: const Text(
                        'Contoh data',
                        style: TextStyle(
                          color: Colors.white,
                          fontSize: 12,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                  ),
                ),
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
                  icon: Semantics(
                    label: hasActiveWarning
                        ? 'Ada peringatan aktif'
                        : 'Peringatan',
                    excludeSemantics: true,
                    child: Badge(
                      key: const Key('active-warning-badge'),
                      isLabelVisible: hasActiveWarning,
                      backgroundColor: const Color(0xFFFFD3DD),
                      child: Icon(
                        hasActiveWarning
                            ? Icons.notifications_active_outlined
                            : Icons.notifications_none_rounded,
                      ),
                    ),
                  ),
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
              ] else if (profileTab && !editing)
                IconButton(
                  tooltip: 'Muat ulang profil',
                  onPressed: busy ? null : _load,
                  icon: const Icon(Icons.refresh_rounded),
                ),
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
            builder: (context, locked, _) => DecoratedBox(
              decoration: const BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
                boxShadow: [
                  BoxShadow(
                    color: Color(0x0D641F2D),
                    blurRadius: 24,
                    offset: Offset(0, -4),
                  ),
                ],
              ),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  if (transactions && !reportTab)
                    Padding(
                      padding: const EdgeInsets.fromLTRB(24, 12, 24, 8),
                      child: SizedBox(
                        width: double.infinity,
                        child: UiButton.icon(
                          onPressed: busy || needsReload ? null : () => _form(),
                          icon: const Icon(Icons.add),
                          label: Text(
                            showTransactionList
                                ? 'Tambah transaksi'
                                : 'Catat transaksi',
                          ),
                        ),
                      ),
                    ),
                  NavigationBar(
                    selectedIndex: selectedSection,
                    onDestinationSelected: busy || locked
                        ? null
                        : (index) => _selectSection(index, reselect: true),
                    destinations: [
                      NavigationDestination(
                        icon: Icon(Icons.home_outlined),
                        selectedIcon: Icon(Icons.home_rounded),
                        enabled: !busy && !locked,
                        label: 'Beranda',
                      ),
                      NavigationDestination(
                        icon: Icon(Icons.swap_horiz_outlined),
                        selectedIcon: Icon(Icons.swap_horiz_rounded),
                        enabled: !busy && !locked,
                        label: 'Transaksi',
                      ),
                      NavigationDestination(
                        icon: Icon(Icons.chat_bubble_outline_rounded),
                        enabled: !busy && !locked,
                        label: 'Asisten',
                      ),
                      NavigationDestination(
                        icon: Icon(Icons.show_chart_rounded),
                        enabled: !busy && !locked,
                        label: 'Proyeksi',
                      ),
                    ],
                  ),
                ],
              ),
            ),
          )
        : null,
    body: UiPageBody(
      rounded: !homeVisible && !warningsTab,
      child: warningsTab && !leaving
          ? WarningsScreen(
              repository: widget.repository,
              push: push,
              resume: widget.resume,
              timezone: setup?['timezone'] as String? ?? 'UTC',
              close: () {
                setState(() => warningsTab = false);
                _load();
              },
            )
          : assistantTab && !leaving
          ? AssistantScreen(
              repository: widget.repository,
              navigationLock: assistantLock,
              scrollController: assistantScroll,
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
              scrollController: planningScroll,
              key: ValueKey(projectionTab),
              repository: widget.repository,
              initialProjection: projectionTab,
              onProjectionChanged: (value) =>
                  setState(() => displayedProjection = value),
              close: () {
                setState(() => planningTab = false);
                _load();
              },
            )
          : reportTab && !leaving
          ? TransactionReportScreen(
              repository: widget.repository,
              scrollController: reportScroll,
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
              padding: homeVisible
                  ? EdgeInsets.zero
                  : EdgeInsets.fromLTRB(
                      24,
                      28,
                      24,
                      !anchored || anchorForm || profileTab
                          ? bottomSpacing(context)
                          : 24,
                    ),
              children: [
                if (busy) const UiSkeleton(),
                if (error != null) Text(error!),
                if (setup != null) ...[
                  if (editing || !anchored) ...[
                    if (!review) ...[
                      if (anchorForm) ...[
                        UiPanel(
                          title: 'Saldo yang Anda miliki',
                          icon: Icons.account_balance_wallet_outlined,
                          children: [
                            UiTextField(
                              inputKey: const Key('opening-amount'),
                              controller: amount,
                              enabled: !busy && !needsReload,
                              keyboardType:
                                  const TextInputType.numberWithOptions(
                                    decimal: true,
                                    signed: true,
                                  ),
                              textInputAction: TextInputAction.next,
                              style: Theme.of(context).textTheme.titleMedium
                                  ?.copyWith(fontWeight: FontWeight.w600),
                              decoration: InputDecoration(
                                labelText: 'Saldo awal',
                                floatingLabelBehavior:
                                    FloatingLabelBehavior.always,
                                prefixText: 'Rp ',
                                hintText: '250000',
                                helperText:
                                    'Contoh: 250000 atau 250000,50. Boleh nol atau negatif.',
                                helperMaxLines: 4,
                                errorText: amountError,
                                errorMaxLines: 3,
                                border: const OutlineInputBorder(),
                              ),
                            ),
                            EffectiveTimeField(
                              controller: when,
                              dateOnly: true,
                              timezone: setup!['timezone'] as String,
                              enabled: !busy && !needsReload,
                              errorText: timeError,
                            ),
                          ],
                        ),
                        UiPanel(
                          title: 'Batas aman (opsional)',
                          children: [
                            const Text(
                              'Saldo minimum yang ingin Anda jaga. Bisa diatur nanti.',
                            ),
                            UiTextField(
                              controller: safe,
                              onSubmitted: (_) {
                                if (!busy && !needsReload) _review();
                              },
                              enabled: !busy && !needsReload,
                              keyboardType:
                                  const TextInputType.numberWithOptions(
                                    decimal: true,
                                  ),
                              textInputAction: TextInputAction.done,
                              decoration: InputDecoration(
                                labelText: 'Batas aman opsional',
                                floatingLabelBehavior:
                                    FloatingLabelBehavior.always,
                                prefixText: 'Rp ',
                                hintText: '100000',
                                errorText: safeError,
                                errorMaxLines: 3,
                                border: const OutlineInputBorder(),
                              ),
                            ),
                          ],
                        ),
                      ] else ...[
                        UiPanel(
                          title: 'Nominal dan jenis',
                          icon: Icons.payments_outlined,
                          children: [
                            DropdownButton<String>(
                              onTap: () =>
                                  FocusManager.instance.primaryFocus?.unfocus(),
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
                            UiTextField(
                              inputKey: const Key('transaction-amount'),
                              controller: amount,
                              enabled: !busy,
                              keyboardType:
                                  const TextInputType.numberWithOptions(
                                    decimal: true,
                                  ),
                              textInputAction: TextInputAction.next,
                              style: Theme.of(context).textTheme.titleMedium
                                  ?.copyWith(fontWeight: FontWeight.w600),
                              decoration: InputDecoration(
                                labelText: 'Nominal',
                                floatingLabelBehavior:
                                    FloatingLabelBehavior.always,
                                prefixText: 'Rp ',
                                hintText: '25000',
                                errorText: amountError,
                                errorMaxLines: 4,
                                helperText:
                                    'Contoh: 25000 atau 25000,50, tanpa titik ribuan.',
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
                            UiTextField(
                              controller: category,
                              maxLength: 80,
                              enabled: !busy,
                              decoration: const InputDecoration(
                                labelText: 'Kategori opsional',
                                hintText: 'Contoh: Makan',
                                border: OutlineInputBorder(),
                              ),
                            ),
                            UiTextField(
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
                              title: const Text(
                                'Sumber dan penandaan opsional',
                              ),
                              children: [
                                UiTextField(
                                  controller: incomeSource,
                                  textInputAction: TextInputAction.done,
                                  onSubmitted: (_) {
                                    if (!busy && !needsReload) _review();
                                  },
                                  maxLength: 120,
                                  onChanged: (_) => metadataTouched = true,
                                  decoration: const InputDecoration(
                                    labelText: 'Sumber pemasukan opsional',
                                  ),
                                ),
                                DropdownButton<String>(
                                  onTap: () => FocusManager
                                      .instance
                                      .primaryFocus
                                      ?.unfocus(),
                                  isExpanded: true,
                                  value: essentiality,
                                  hint: const Text(
                                    'Penandaan belum ditentukan',
                                  ),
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
                              title: const Text(
                                'Hubungkan ke jadwal (opsional)',
                              ),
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
                                    onTap: () => FocusManager
                                        .instance
                                        .primaryFocus
                                        ?.unfocus(),
                                    isExpanded: true,
                                    value: selectedOccurrence,
                                    hint: const Text('Pilih occurrence'),
                                    items: choices
                                        .map(
                                          (o) => DropdownMenuItem(
                                            value:
                                                '${o['schedule_id']}/${o['occurrence_on']}',
                                            child: Text(
                                              '${o['due_on']} / ${displayValue(o['source'] as String?, fallback: 'Jadwal')} / sisa ${o['remaining']}',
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
                                  UiTextField(
                                    controller: allocationAmount,
                                    textInputAction: TextInputAction.done,
                                    onSubmitted: (_) {
                                      if (!busy) _addAllocation();
                                    },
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
                        UiButton(
                          onPressed: busy ? null : _review,
                          child: const Text('Tinjau'),
                        ),
                    ] else ...[
                      if (!anchorForm && pending?.method != 'DELETE')
                        TransactionReview(
                          amount: amount.text,
                          kind: kind,
                          description: note.text,
                          occurredAt: when.text,
                          timezone: setup!['timezone'] as String,
                          category: category.text,
                          essentiality: essentiality,
                          incomeSource: incomeSource.text,
                          updating: editingId != null,
                          origin: editingId == null
                              ? 'Transaksi manual'
                              : 'Perubahan transaksi',
                          edit: busy || error != null
                              ? null
                              : () {
                                  setState(() {
                                    review = false;
                                    pending = null;
                                  });
                                  _transactionTop();
                                },
                          additional: [
                            if (allocations.isEmpty)
                              const Text('Keterkaitan jadwal: tidak ada.'),
                            for (final a in allocations)
                              Text(
                                'Realisasi: ${a['schedule_id']}/${a['occurrence_on']} / ${formatIdr(a['amount'] as String)}',
                                style: DefaultTextStyle.of(
                                  context,
                                ).style.copyWith(fontFeatures: stableDigits),
                              ),
                            Text('Waktu lengkap: ${when.text}'),
                          ],
                        )
                      else
                        UiPanel(
                          title: pending?.method == 'DELETE'
                              ? 'Tinjau penghapusan'
                              : 'Periksa sebelum menyimpan',
                          icon: Icons.fact_check_outlined,
                          children: [
                            Text(
                              '${anchorForm ? 'Tinjau' : 'Nominal'}: ${formatIdr(amount.text)}',
                              style: Theme.of(context).textTheme.headlineSmall
                                  ?.copyWith(
                                    fontWeight: FontWeight.w600,
                                    fontFeatures: stableDigits,
                                  ),
                            ),
                            if (!anchorForm)
                              Text(
                                kind == 'income' ? 'Pemasukan' : 'Pengeluaran',
                              ),
                            Text(
                              anchorForm
                                  ? 'Tanggal saldo awal: ${formatLedgerTime(when.text, setup!['timezone'] as String)}'
                                  : 'Waktu: ${formatLedgerTime(when.text, setup!['timezone'] as String, time: true)}',
                            ),
                            if (anchorForm)
                              Text(
                                'Batas aman: ${safe.text.isEmpty ? 'Belum diatur' : formatIdr(safe.text)}',
                                style: DefaultTextStyle.of(
                                  context,
                                ).style.copyWith(fontFeatures: stableDigits),
                              )
                            else ...[
                              Text(
                                'Kategori: ${displayValue(category.text, fallback: 'Tanpa kategori')}',
                              ),
                              Text(
                                'Catatan: ${displayValue(note.text, fallback: 'Tidak ada')}',
                              ),
                              Text(
                                'Sumber: ${displayValue(incomeSource.text, fallback: 'Belum diketahui')}',
                              ),
                              Text(
                                'Penandaan: ${const {'mandatory': 'Wajib', 'flexible': 'Fleksibel', 'unspecified': 'Tidak ditentukan'}[essentiality] ?? 'Belum ditentukan'}',
                              ),
                              for (final a in allocations)
                                Text(
                                  'Realisasi: ${a['schedule_id']}/${a['occurrence_on']} / ${formatIdr(a['amount'] as String)}',
                                  style: DefaultTextStyle.of(
                                    context,
                                  ).style.copyWith(fontFeatures: stableDigits),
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
                            if (!anchorForm)
                              ExpansionTile(
                                title: const Text('Waktu lengkap'),
                                children: [SelectableText(when.text)],
                              ),
                          ],
                        ),
                      if (anchorForm)
                        UiButton(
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
                    if (editing &&
                        !anchorForm &&
                        MediaQuery.viewInsetsOf(context).bottom > 0)
                      transactionFooter(inline: true),
                    if (anchorForm && pending == null && anchored)
                      TextButton(
                        onPressed: () => setState(() => editing = false),
                        child: const Text('Batal'),
                      ),
                  ] else ...[
                    if (profileTab) ...[
                      UiPanel(
                        title: 'Akun terhubung',
                        icon: Icons.account_circle_outlined,
                        children: [
                          Text(
                            setup?['onboarding_complete'] == true
                                ? 'Data awal telah dikonfirmasi.'
                                : 'Data awal belum lengkap.',
                          ),
                          Text('Zona waktu: ${setup!['timezone']}'),
                        ],
                      ),
                      UiPanel(
                        title: 'Data keuangan',
                        children: [
                          ListTile(
                            contentPadding: EdgeInsets.zero,
                            leading: const Icon(
                              Icons.account_balance_wallet_outlined,
                            ),
                            title: const Text(
                              'Koreksi saldo awal / batas aman',
                            ),
                            subtitle: const Text(
                              'Tinjau kembali sebelum menyimpan perubahan',
                            ),
                            trailing: const Icon(Icons.chevron_right),
                            onTap: busy || needsReload
                                ? null
                                : () => _form(anchor: true),
                          ),
                          const Divider(height: 1),
                          ListTile(
                            contentPadding: EdgeInsets.zero,
                            leading: const Icon(Icons.event_note_outlined),
                            title: const Text('Jadwal'),
                            trailing: const Icon(Icons.chevron_right),
                            subtitle: const Text(
                              'Pemasukan dan pengeluaran terencana',
                            ),

                            onTap: busy ? null : _showSchedules,
                          ),
                          const Divider(height: 1),
                          ListTile(
                            contentPadding: EdgeInsets.zero,
                            leading: const Icon(Icons.notifications_outlined),
                            title: const Text('Peringatan'),
                            subtitle: const Text(
                              'Risiko arus kas dan pengaturan notifikasi',
                            ),
                            trailing: const Icon(Icons.chevron_right),
                            onTap: busy ? null : _showWarnings,
                          ),
                        ],
                      ),
                      OutlinedButton.icon(
                        onPressed: busy ? null : _logout,
                        icon: const Icon(Icons.logout_rounded),
                        label: const Text('Keluar'),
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
                        statusAvailable:
                            !busy &&
                            !needsReload &&
                            dashboard!['financial_revision'] == revision,
                      ),
                    if (transactions) ...[
                      if (!showTransactionList) ...[
                        if (monthlyReport != null)
                          MonthlyTransactionsView(
                            report: monthlyReport!,
                            enabled: !busy && !needsReload,
                            selectMonth: (value) {
                              transactionMonth = value;
                              _load();
                            },
                            allTransactions: _allTransactions,
                            fullReport: () => setState(() => reportTab = true),
                            transaction: (item) => TransactionCard(
                              key: ValueKey(item['id']),
                              compact: true,
                              item: item,
                              timezone: setup!['timezone'] as String,
                              expanded: expandedTransactions.contains(
                                item['id'],
                              ),
                              loading:
                                  busy &&
                                  !transactionDetails.containsKey(item['id']),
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
                          ),
                        if (monthlyError != null) ...[
                          Text(monthlyError!),
                          TextButton(
                            onPressed: busy ? null : _load,
                            child: const Text('Muat ulang ringkasan'),
                          ),
                          TextButton(
                            onPressed: busy ? null : _allTransactions,
                            child: const Text('Semua transaksi'),
                          ),
                        ],
                      ] else ...[
                        ListTile(
                          contentPadding: EdgeInsets.zero,
                          leading: const Icon(Icons.bar_chart_rounded),
                          title: const Text('Laporan transaksi'),
                          subtitle: const Text(
                            'Ringkasan bulanan dan arus kas',
                          ),
                          trailing: const Icon(Icons.chevron_right),
                          onTap: busy || needsReload
                              ? null
                              : () => setState(() => reportTab = true),
                        ),
                        const SizedBox(height: 16),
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
                                busy &&
                                !transactionDetails.containsKey(item['id']),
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
                ],
                if (pending == null &&
                    !leaving &&
                    (needsReload || error != null))
                  OutlinedButton(
                    onPressed: busy ? null : _load,
                    child: const Text('Muat ulang'),
                  ),
              ],
            ),
    ),
  );
}
