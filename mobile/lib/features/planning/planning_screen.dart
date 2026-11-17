import '../../ui/interaction.dart';
import '../../ui/text_field.dart';
import '../../ui/calendar_field.dart';
import 'package:flutter/material.dart';
import '../ledger/ledger_repository.dart';
import '../ledger/display_time.dart';
import '../../ui/panels.dart';
import 'projection_chart.dart';
import 'projection_details.dart';
import 'projection_form.dart';
import 'projection_summary.dart';

/// Account-scoped child of LedgerScreen; no cached financial arithmetic.
class PlanningScreen extends StatefulWidget {
  const PlanningScreen({
    super.key,
    required this.repository,
    required this.close,
    this.navigationLock,
    this.scrollController,
    this.initialProjection = false,
    this.onProjectionChanged,
  });
  final LedgerRepository repository;
  final ValueNotifier<bool>? navigationLock;
  final ScrollController? scrollController;
  final VoidCallback close;
  final bool initialProjection;
  final ValueChanged<bool>? onProjectionChanged;
  @override
  State<PlanningScreen> createState() => _PlanningScreenState();
}

class _PlanningScreenState extends State<PlanningScreen> {
  Map<String, dynamic>? setup, projection, simulation;
  final schedules = <Map<String, dynamic>>[];
  final occurrences = <Map<String, dynamic>>[];
  final coverage = <Map<String, dynamic>>[];
  final fields = <String, TextEditingController>{};
  late final scroll = widget.scrollController ?? ScrollController();
  String? error, form, scheduleCursor, occurrenceCursor;
  String kind = 'expense', repeat = 'monthly', horizon = '30d';
  String? selectedSchedule;
  bool busy = false,
      stale = false,
      uncertain = false,
      noKnown = false,
      closed = false;
  bool review = false, unknownResult = false;
  late bool showProjection = widget.initialProjection;
  LedgerOperation? pending;
  Map<String, dynamic>? editingSchedule;
  String occurrenceStart = '', occurrenceEnd = '';
  int get revision => setup!['financial_revision'] as int;
  String value(String name) => fields[name]?.text.trim() ?? '';
  String day(DateTime date) => date.toIso8601String().substring(0, 10);
  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    if (widget.scrollController == null) scroll.dispose();
    for (final c in fields.values) {
      c.dispose();
    }
    super.dispose();
  }

  void resetFields(Map<String, dynamic> values) {
    for (final c in fields.values) {
      c.dispose();
    }
    fields.clear();
    for (final e in values.entries) {
      fields[e.key] = TextEditingController(text: e.value?.toString() ?? '');
    }
  }

  void showFormStart() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted && scroll.hasClients) scroll.jumpTo(0);
    });
  }

  Future<void> _load() async {
    setState(() {
      busy = true;
      error = null;
      projection = null;
      simulation = null;
    });
    try {
      final now = DateTime.now();
      if (occurrenceStart.isEmpty) {
        occurrenceStart = day(now.subtract(const Duration(days: 30)));
        occurrenceEnd = day(now.add(const Duration(days: 335)));
      }
      final values = await Future.wait([
        widget.repository.read('onboarding'),
        widget.repository.read('schedules'),
        widget.repository.read('planning-status'),
        widget.repository.read(
          'occurrences?start=$occurrenceStart&end=$occurrenceEnd',
        ),
      ]);
      final s = values[0];
      final page = values[1];
      final status = values[2];
      final occ = values[3];
      if (!mounted) return;
      if ([
        page,
        status,
        occ,
      ].any((p) => p['financial_revision'] != s['financial_revision'])) {
        throw LedgerFailure.stale;
      }
      setState(() {
        setup = s;
        schedules
          ..clear()
          ..addAll((page['items'] as List).cast());
        occurrences
          ..clear()
          ..addAll((occ['items'] as List).cast());
        coverage
          ..clear()
          ..addAll((status['items'] as List).cast());
        scheduleCursor = page['next_cursor'] as String?;
        occurrenceCursor = occ['next_cursor'] as String?;
        selectedSchedule = null;
        stale = false;
        projection = null;
        simulation = null;
      });
    } catch (_) {
      if (mounted) {
        setState(() {
          stale = true;
          error = 'Data belum tersedia. Muat ulang sebelum meninjau.';
        });
      }
    } finally {
      if (mounted) {
        setState(() => busy = false);
        if (scroll.hasClients) scroll.jumpTo(0);
      }
    }
  }

  Future<void> more(bool schedule) async {
    setState(() => busy = true);
    try {
      final page = await widget.repository.read(
        schedule
            ? 'schedules?cursor=$scheduleCursor'
            : 'occurrences?start=$occurrenceStart&end=$occurrenceEnd&cursor=$occurrenceCursor',
      );
      if (!mounted) return;
      if (page['financial_revision'] != revision) {
        throw LedgerFailure.stale;
      }
      setState(() {
        if (schedule) {
          schedules.addAll((page['items'] as List).cast());
          scheduleCursor = page['next_cursor'] as String?;
        } else {
          occurrences.addAll((page['items'] as List).cast());
          occurrenceCursor = page['next_cursor'] as String?;
        }
      });
    } catch (_) {
      if (mounted) {
        setState(() {
          stale = true;
          error = 'Daftar berubah. Muat ulang.';
        });
      }
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  void scheduleForm([Map<String, dynamic>? item, String? suggestedAmount]) {
    final versions = item?['versions'] as List?;
    final rule = versions?.last['rule'] as Map<String, dynamic>?;
    setState(() {
      simulation = null;
      form = 'schedule';
      editingSchedule = item;
      review = false;
      error = null;
      pending = null;
      kind = rule?['kind'] as String? ?? 'expense';
      repeat = rule?['repeat'] as String? ?? 'monthly';
      resetFields({
        'amount': suggestedAmount ?? rule?['amount'],
        'first_on': rule?['first_on'],
        'end_on': rule?['end_on'],
        'category': rule?['category'],
        'source': rule?['source'],
        'uncertainty': rule?['uncertainty'],
      });
    });
    showFormStart();
  }

  void begin(String type, Map<String, dynamic> values) {
    setState(() {
      form = type;
      review = false;
      pending = null;
      error = null;
      resetFields(values);
    });
    showFormStart();
  }

  void prepare(String method, String path, Map<String, dynamic> body) {
    setState(() {
      pending = LedgerOperation(method, path, {
        'expected_revision': revision,
        ...body,
      });
      review = true;
      error = null;
    });
    showFormStart();
  }

  void reviewForm() {
    if (form == 'schedule') {
      final amount = projectionMoneyInput(value('amount'));
      final first = DateTime.tryParse(value('first_on'));
      final end = DateTime.tryParse(value('end_on'));
      String? validation;
      if (amount == null) {
        validation =
            'Isi nominal lebih dari nol, misalnya 600000 atau 600.000.';
      } else if (first == null || day(first) != value('first_on')) {
        validation = 'Pilih tanggal pertama jadwal.';
      } else if (value('end_on').isNotEmpty &&
          (end == null || day(end) != value('end_on') || end.isBefore(first))) {
        validation = 'Tanggal akhir harus sama atau setelah tanggal pertama.';
      } else if (value('source').isEmpty || value('source').length > 500) {
        validation = 'Isi sumber / uraian, maksimal 500 karakter.';
      } else if (value('category').length > 80 ||
          value('uncertainty').length > 500) {
        validation =
            'Kategori maksimal 80 karakter dan ketidakpastian maksimal 500 karakter.';
      }
      if (validation != null) {
        setState(() => error = validation);
        if (scroll.hasClients) scroll.jumpTo(0);
        return;
      }
      prepare(
        editingSchedule == null ? 'POST' : 'PATCH',
        'schedules${editingSchedule == null ? '' : '/${editingSchedule!['id']}'}',
        {
          'kind': kind,
          'amount': amount!,
          'first_on': value('first_on'),
          'repeat': repeat,
          'end_on': value('end_on').isEmpty ? null : value('end_on'),
          'category': value('category').isEmpty ? null : value('category'),
          'source': value('source'),
          'uncertainty': value('uncertainty').isEmpty
              ? null
              : value('uncertainty'),
        },
      );
    } else if (form == 'coverage') {
      prepare('PUT', 'planning-status', {
        'kind': kind,
        'confirmed_through': value('confirmed_through'),
        'no_known_schedules': noKnown,
        'unknown_details': value('unknown_details').isEmpty
            ? null
            : value('unknown_details'),
      });
    } else if (form == 'resolution') {
      prepare(
        'PUT',
        'schedules/${value('schedule_id')}/occurrences/${value('occurrence_on')}',
        {
          'due_on': value('due_on'),
          'closed': closed,
          'reason': value('reason'),
        },
      );
    }
  }

  Future<void> save() async {
    if (busy || pending == null) return;
    setState(() {
      busy = true;
      error = null;
    });
    try {
      await widget.repository.save(pending!);
      if (!mounted) return;
      AndroidFeedback.success();
      setState(() {
        pending = null;
        form = null;
        review = false;
        unknownResult = false;
      });
      await _load();
    } catch (e) {
      if (!mounted) return;
      AndroidFeedback.failure();
      setState(() {
        if (e == LedgerFailure.invalid) {
          // A rejected write is known not to have committed. Keep the input for
          // correction; the next review creates a new operation and key.
          pending = null;
          review = false;
          unknownResult = false;
          error = 'Input ditolak. Periksa isian lalu tinjau kembali.';
        } else if (e == LedgerFailure.stale ||
            e == LedgerFailure.unauthorized) {
          stale = true;
          pending = null;
          review = false;
          form = null;
          error =
              'Data berubah atau input ditolak. Muat ulang lalu tinjau kembali.';
        } else {
          unknownResult = true;
          error = 'Status simpan belum diketahui. Coba operasi yang sama.';
        }
      });
    } finally {
      if (mounted) {
        setState(() => busy = false);
        if (error != null && scroll.hasClients) scroll.jumpTo(0);
      }
    }
  }

  Future<void> calculate({bool simulate = false}) async {
    if (busy || stale) return;
    setState(() {
      busy = true;
      error = null;
      // A simulation also fetches a fresh baseline. Hide the previous snapshot
      // while that basis is unknown, including after a stale/unavailable result.
      projection = null;
      simulation = null;
    });
    try {
      final body = <String, dynamic>{
        'expected_revision': revision,
        'horizon': horizon,
      };
      if (simulate) {
        if (value('purchase_amount').isNotEmpty) {
          body.addAll({
            'purchase_amount':
                projectionMoneyInput(value('purchase_amount')) ??
                (throw const FormatException('Nominal pembelian tidak valid')),
            'purchase_on': value('purchase_on'),
          });
        }
        if (value('monthly_reduction').isNotEmpty) {
          body.addAll({
            'monthly_reduction':
                projectionMoneyInput(value('monthly_reduction')) ??
                (throw const FormatException(
                  'Nominal pengurangan tidak valid',
                )),
            'schedule_id': selectedSchedule,
          });
        }
      }
      final out = await widget.repository.save(
        LedgerOperation('POST', simulate ? 'simulations' : 'projections', body),
      );
      if (!mounted) return;
      setState(() {
        if (simulate) {
          simulation = out;
          projection = out['baseline'] as Map<String, dynamic>;
        } else {
          projection = out;
        }
      });
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted && scroll.hasClients) scroll.jumpTo(0);
      });
    } catch (e) {
      if (mounted) {
        AndroidFeedback.failure();
        setState(() {
          stale = e == LedgerFailure.stale;
          error = stale
              ? 'Proyeksi kedaluwarsa. Muat ulang dan tinjau.'
              : 'Perhitungan ditolak atau belum tersedia. Periksa input dan coba lagi.';
        });
        if (scroll.hasClients) scroll.jumpTo(0);
      }
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  Widget textField(String key, String label) =>
      {'first_on', 'end_on', 'confirmed_through', 'due_on'}.contains(key)
      ? CalendarField(
          controller: fields[key]!,
          label: label.replaceAll(' YYYY-MM-DD', ''),
          timezone: setup?['timezone'] as String? ?? 'UTC',
          enabled: !busy && !unknownResult,
          optional: key == 'end_on',
        )
      : UiTextField(
          controller: fields[key],
          textInputAction:
              const ['uncertainty', 'unknown_details', 'reason'].contains(key)
              ? TextInputAction.done
              : TextInputAction.next,
          onSubmitted: (_) {
            if (!busy &&
                !unknownResult &&
                const [
                  'uncertainty',
                  'unknown_details',
                  'reason',
                ].contains(key)) {
              reviewForm();
            }
          },
          enabled: !busy && !unknownResult,
          keyboardType: key == 'amount'
              ? const TextInputType.numberWithOptions(decimal: true)
              : TextInputType.text,
          decoration: InputDecoration(
            labelText: label,
            hintText: key == 'amount' ? '600.000' : null,
          ),
        );
  Widget choice(
    String value,
    List<String> values,
    ValueChanged<String?> change,
  ) => DropdownButton<String>(
    onTap: () => FocusManager.instance.primaryFocus?.unfocus(),
    isExpanded: true,
    value: value,
    items: values
        .map(
          (v) => DropdownMenuItem(
            value: v,
            child: Text(switch (v) {
              'income' => 'Pemasukan',
              'expense' => 'Pengeluaran',
              'once' => 'Sekali',
              'daily' => 'Harian',
              'weekly' => 'Mingguan',
              'monthly' => 'Bulanan',
              '30d' => '30 hari',
              '3m' => '3 bulan',
              '6m' => '6 bulan',
              '12m' => '12 bulan',
              _ => v,
            }),
          ),
        )
        .toList(),
    onChanged: busy ? null : change,
  );
  Widget scheduleSummary(Map<String, dynamic> version) {
    final rule = version['rule'] as Map<String, dynamic>;
    if (rule['stopped'] == true) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text('Jadwal dihentikan'),
          Text(
            'Berlaku ${formatLedgerDay(version['effective_from'] as String?)}',
          ),
        ],
      );
    }
    const repeats = {
      'once': 'Sekali',
      'daily': 'Setiap hari',
      'weekly': 'Setiap minggu',
      'monthly': 'Setiap bulan',
    };
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          formatIdr(rule['amount'] as String),
          style: Theme.of(context).textTheme.titleLarge?.copyWith(
            fontFeatures: stableDigits,
            fontWeight: FontWeight.w600,
          ),
        ),
        Text(
          '${rule['kind'] == 'income' ? 'Pemasukan' : 'Pengeluaran'} · ${repeats[rule['repeat']] ?? 'Pengulangan belum diketahui'}',
        ),
        const SizedBox(height: 6),
        Text('Mulai ${formatLedgerDay(rule['first_on'] as String?)}'),
        if (rule['end_on'] != null)
          Text('Sampai ${formatLedgerDay(rule['end_on'] as String?)}'),
        if (version['effective_from'] != null)
          Text(
            'Berlaku ${formatLedgerDay(version['effective_from'] as String?)}${version['effective_until'] == null ? '' : ' sampai ${formatLedgerDay(version['effective_until'] as String?)}'}',
            style: Theme.of(context).textTheme.bodySmall,
          ),
        if (rule['category'] != null)
          Text('Kategori: ${displayValue(rule['category'] as String?)}'),
        if (rule['uncertainty'] != null)
          Text(
            'Ketidakpastian: ${displayValue(rule['uncertainty'] as String?)}',
          ),
      ],
    );
  }

  Widget periodControls() => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      const Text('Lihat sampai'),
      const SizedBox(height: 8),
      LayoutBuilder(
        builder: (context, c) {
          final narrow =
              c.maxWidth < 300 ||
              MediaQuery.textScalerOf(context).scale(14) > 20;
          return Wrap(
            spacing: 6,
            runSpacing: 6,
            children: [
              for (final period in const {
                '30d': '30 hari',
                '3m': '3 bulan',
                '6m': '6 bulan',
                '12m': '12 bulan',
              }.entries)
                SizedBox(
                  width: (c.maxWidth - (narrow ? 6 : 18)) / (narrow ? 2 : 4),
                  child: TextButton(
                    key: ValueKey('projection-period-${period.key}'),
                    style: TextButton.styleFrom(
                      minimumSize: const Size(0, 44),
                      padding: const EdgeInsets.symmetric(horizontal: 4),
                      backgroundColor: horizon == period.key
                          ? Theme.of(context).colorScheme.primary
                          : Theme.of(context).colorScheme.surfaceContainerLow,
                      foregroundColor: horizon == period.key
                          ? Theme.of(context).colorScheme.onPrimary
                          : Theme.of(context).colorScheme.onSurfaceVariant,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(9),
                      ),
                    ),
                    onPressed: busy || stale
                        ? null
                        : () {
                            if (horizon != period.key) {
                              AndroidFeedback.selection();
                            }
                            setState(() => horizon = period.key);
                            calculate();
                          },
                    child: Text(period.value),
                  ),
                ),
            ],
          );
        },
      ),
      if (projection == null) ...[
        const SizedBox(height: 12),
        UiButton(
          onPressed: busy || stale ? null : () => calculate(),
          child: const Text('Hitung proyeksi'),
        ),
      ],
      const SizedBox(height: 12),
    ],
  );

  Widget simulationControls() => ProjectionForm(
    children: [
      const ProjectionNotice(
        text:
            'Simulasi sementara. Tidak mengubah data yang sudah terkonfirmasi.',
      ),
      UiTextField(
        inputKey: const PageStorageKey('simulation-purchase-input'),
        labelStyle: const TextStyle(
          fontSize: 14,
          fontWeight: FontWeight.w600,
          color: Color(0xFF291E21),
        ),
        controller: fields.putIfAbsent(
          'purchase_amount',
          () => TextEditingController(),
        ),
        enabled: !busy && !stale,
        keyboardType: const TextInputType.numberWithOptions(decimal: true),
        onChanged: (_) => setState(() => simulation = null),
        decoration: const InputDecoration(
          labelText: 'Pembelian sekali',
          prefixText: 'Rp  ',
          hintText: '500.000',
        ),
      ),
      CalendarField(
        controller: fields.putIfAbsent(
          'purchase_on',
          () => TextEditingController(),
        ),
        label: 'Tanggal pembelian',
        labelStyle: const TextStyle(
          fontSize: 14,
          fontWeight: FontWeight.w600,
          color: Color(0xFF291E21),
        ),
        compact: true,
        timezone: setup?['timezone'] as String? ?? 'UTC',
        enabled: !busy && !stale,
        optional: true,
        onChanged: (_) => setState(() => simulation = null),
      ),
      UiFieldLabel(
        label: 'Pengeluaran bulanan',
        style: const TextStyle(
          fontSize: 14,
          fontWeight: FontWeight.w600,
          color: Color(0xFF291E21),
        ),
        child: DropdownButtonFormField<String>(
          onTap: () => FocusManager.instance.primaryFocus?.unfocus(),
          initialValue: selectedSchedule,
          isExpanded: true,
          icon: const Icon(Icons.expand_more),
          hint: const Text('Pilih jadwal'),
          items: schedules
              .where((s) {
                final r = (s['versions'] as List).last['rule'];
                return r['kind'] == 'expense' && r['repeat'] == 'monthly';
              })
              .map(
                (s) => DropdownMenuItem(
                  value: s['id'] as String,
                  child: Text(
                    displayValue(
                      (s['versions'] as List).last['rule']['source'] as String?,
                    ),
                  ),
                ),
              )
              .toList(),
          onChanged: busy || stale
              ? null
              : (v) => setState(() {
                  selectedSchedule = v;
                  simulation = null;
                }),
        ),
      ),
      UiTextField(
        inputKey: const PageStorageKey('simulation-reduction-input'),
        textInputAction: TextInputAction.done,
        onSubmitted: (_) {
          if (!busy && !stale) calculate(simulate: true);
        },
        labelStyle: const TextStyle(
          fontSize: 14,
          fontWeight: FontWeight.w600,
          color: Color(0xFF291E21),
        ),
        controller: fields.putIfAbsent(
          'monthly_reduction',
          () => TextEditingController(),
        ),
        enabled: !busy && !stale,
        keyboardType: const TextInputType.numberWithOptions(decimal: true),
        onChanged: (_) => setState(() => simulation = null),
        decoration: const InputDecoration(
          labelText: 'Pengurangan per bulan',
          prefixText: 'Rp  ',
          hintText: '200.000',
        ),
      ),
      UiButton(
        onPressed: busy || stale ? null : () => calculate(simulate: true),
        child: const Text(
          'Coba simulasi',
          style: TextStyle(fontSize: 16, fontWeight: FontWeight.w600),
        ),
      ),
    ],
  );

  Widget projectionView(Map<String, dynamic> p, String title) =>
      ProjectionSummary(
        key: ValueKey('projection-result-$title'),
        data: p,
        baseline: simulation == null ? null : projection,
      );

  Widget projectionDetails(Map<String, dynamic> p) => ProjectionDetails(
    data: p,
    fullWidth: true,
    onReview: busy || stale
        ? null
        : (o) {
            closed = o['closed'] as bool;
            begin('resolution', {
              'schedule_id': o['schedule_id'],
              'occurrence_on': o['occurrence_on'],
              'due_on': o['due_on'],
              'reason': o['reason'],
            });
          },
  );

  @override
  Widget build(BuildContext context) {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      final notifier = widget.navigationLock;
      final locked = busy || unknownResult || form != null;
      if (notifier != null && notifier.value != locked) notifier.value = locked;
    });
    return ListView(
      key: const Key('planning-page'),
      controller: scroll,
      keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
      padding: EdgeInsets.fromLTRB(
        0,
        24,
        0,
        widget.navigationLock == null ? bottomSpacing(context) : 24,
      ),
      children: insetPageChildren([
        if (busy) const UiSkeleton(),
        if (error != null) Text(error!),
        if (widget.navigationLock == null && projection == null)
          TextButton(
            onPressed: busy || unknownResult ? null : widget.close,
            child: const Text('Kembali ke beranda'),
          ),
        if (setup != null) ...[
          if (!showProjection || projection == null || form != null)
            Text(
              'Zona waktu: ${setup!['timezone']}',
              style: Theme.of(context).textTheme.bodySmall,
            ),
          const SizedBox(height: 12),
          if (form != null) ...[
            Text(
              'Tinjau ${form == 'schedule'
                  ? 'jadwal'
                  : form == 'coverage'
                  ? 'kelengkapan'
                  : 'occurrence'}',
            ),
            if (review) ...[
              for (final e in pending!.body.entries.where(
                (e) => e.key != 'expected_revision',
              ))
                Text(
                  "${const {'kind': 'Arah', 'amount': 'Nominal estimasi', 'first_on': 'Tanggal pertama', 'repeat': 'Pengulangan', 'end_on': 'Tanggal akhir', 'category': 'Kategori', 'source': 'Sumber', 'uncertainty': 'Ketidakpastian', 'confirmed_through': 'Cakupan sampai', 'no_known_schedules': 'Tidak ada jadwal diketahui', 'unknown_details': 'Belum diketahui', 'due_on': 'Jatuh tempo', 'closed': 'Tutup sisa', 'reason': 'Alasan'}[e.key] ?? e.key}: ${e.value is String || e.value == null ? displayValue(e.value as String?) : e.value}",
                ),
              const Text(
                'Perubahan jadwal berlaku mulai besok lokal. Kewajiban lama dan transaksi tetap tersimpan.',
              ),
              UiButton(
                onPressed: busy ? null : save,
                child: const Text('Konfirmasi simpan jadwal'),
              ),
              if (!unknownResult)
                TextButton(
                  onPressed: busy ? null : () => setState(() => review = false),
                  child: const Text('Koreksi'),
                ),
            ] else ...[
              if (form == 'schedule' || form == 'coverage')
                choice(kind, [
                  'income',
                  'expense',
                ], (v) => setState(() => kind = v!)),
              if (form == 'schedule') ...[
                textField('amount', 'Nominal estimasi IDR (600000.00)'),
                textField('first_on', 'Tanggal pertama YYYY-MM-DD'),
                choice(repeat, [
                  'once',
                  'daily',
                  'weekly',
                  'monthly',
                ], (v) => setState(() => repeat = v!)),
                textField('end_on', 'Tanggal akhir opsional YYYY-MM-DD'),
                textField('category', 'Kategori opsional'),
                textField('source', 'Sumber / uraian'),
                textField('uncertainty', 'Ketidakpastian opsional'),
                const Text(
                  'Nominal/tanggal belum diketahui: catat di Kelengkapan, tanpa membuat jadwal numerik.',
                ),
              ],
              if (form == 'coverage') ...[
                textField('confirmed_through', 'Cakupan sampai YYYY-MM-DD'),
                CheckboxListTile(
                  value: noKnown,
                  onChanged: (v) => setState(() => noKnown = v!),
                  title: const Text(
                    'Tidak ada jadwal yang diketahui dalam cakupan',
                  ),
                ),
                textField(
                  'unknown_details',
                  'Nominal/tanggal yang belum diketahui (opsional)',
                ),
              ],
              if (form == 'resolution') ...[
                Text(
                  'Occurrence ${value('occurrence_on')} · ${value('schedule_id')}',
                ),
                textField('due_on', 'Jatuh tempo baru YYYY-MM-DD'),
                CheckboxListTile(
                  value: closed,
                  onChanged: (v) => setState(() => closed = v!),
                  title: const Text('Tutup sisa rencana'),
                ),
                textField('reason', 'Alasan wajib'),
              ],
              UiButton(
                onPressed: busy ? null : reviewForm,
                child: const Text('Tinjau jadwal'),
              ),
              TextButton(
                onPressed: busy
                    ? null
                    : () => setState(() {
                        form = null;
                        pending = null;
                      }),
                child: const Text('Batal'),
              ),
            ],
          ] else ...[
            SizedBox(
              width: double.infinity,
              child: SegmentedButton<bool>(
                showSelectedIcon: false,
                segments: const [
                  ButtonSegment(
                    value: true,
                    label: Text(
                      'Proyeksi',
                      key: Key('planning-projection-tab'),
                    ),
                  ),
                  ButtonSegment(value: false, label: Text('Jadwal')),
                ],
                selected: {showProjection},
                onSelectionChanged: busy || unknownResult
                    ? null
                    : (selection) {
                        setState(() => showProjection = selection.single);
                        widget.onProjectionChanged?.call(showProjection);
                      },
              ),
            ),
            const SizedBox(height: 20),
            if (!showProjection) ...[
              UiButton(
                onPressed: busy || stale ? null : scheduleForm,
                child: const Text('Tambah jadwal'),
              ),
              if (schedules.isEmpty && !busy && !stale)
                const Padding(
                  padding: EdgeInsets.symmetric(vertical: 12),
                  child: Text(
                    'Belum ada jadwal. Tambahkan rencana pemasukan atau pengeluaran. Jadwal tidak langsung menjadi transaksi.',
                  ),
                ),
              TextButton(
                onPressed: busy || stale
                    ? null
                    : () {
                        kind = 'income';
                        noKnown = false;
                        begin('coverage', {
                          'confirmed_through': '',
                          'unknown_details': '',
                        });
                      },
                child: const Text('Konfirmasi kelengkapan'),
              ),
              UiPanel(
                title: 'Kelengkapan jadwal',
                children: [
                  for (final c in coverage) ...[
                    Text(
                      c['kind'] == 'income' ? 'Pemasukan' : 'Pengeluaran',
                      style: Theme.of(context).textTheme.titleSmall,
                    ),
                    Text(
                      c['no_known_schedules'] == true
                          ? 'Tidak ada jadwal yang diketahui.'
                          : 'Ditinjau sampai ${formatLedgerDay(c['confirmed_through'] as String?)}',
                    ),
                    if (c['unknown_details'] != null &&
                        (c['unknown_details'] as String).isNotEmpty)
                      Text(
                        'Perlu dilengkapi: ${displayValue(c['unknown_details'] as String?)}',
                      ),
                  ],
                ],
              ),
              for (final s in schedules)
                UiPanel(
                  title: displayValue(
                    ((s['versions'] as List).last['rule'] as Map)['source']
                        as String?,
                    fallback: 'Jadwal',
                  ),
                  icon: Icons.event_note_outlined,
                  children: [
                    for (final v in s['versions'] as List)
                      scheduleSummary(v as Map<String, dynamic>),
                    if (((s['versions'] as List).last['rule']
                            as Map)['stopped'] !=
                        true)
                      Wrap(
                        children: [
                          TextButton(
                            onPressed: busy || stale
                                ? null
                                : () => scheduleForm(s),
                            child: const Text('Edit jadwal'),
                          ),
                          TextButton(
                            onPressed: busy || stale
                                ? null
                                : () {
                                    form = 'stop';
                                    prepare(
                                      'DELETE',
                                      'schedules/${s['id']}?expected_revision=$revision',
                                      {},
                                    );
                                  },
                            child: const Text('Hentikan jadwal'),
                          ),
                        ],
                      ),
                  ],
                ),
              if (scheduleCursor != null)
                TextButton(
                  onPressed: busy ? null : () => more(true),
                  child: const Text('Jadwal berikutnya'),
                ),
              Text(
                'Jadwal jatuh tempo',
                style: Theme.of(context).textTheme.titleMedium,
              ),
              Text(
                '${formatLedgerDay(occurrenceStart)} hingga ${formatLedgerDay(occurrenceEnd)}',
                style: Theme.of(context).textTheme.bodySmall,
              ),
              for (final o in occurrences)
                ListTile(
                  title: Text(
                    displayValue(o['source'] as String?, fallback: 'Jadwal'),
                  ),
                  subtitle: Text(
                    'Jatuh tempo ${formatLedgerDay(o['due_on'] as String?)}\nSisa ${formatIdr(o['remaining'] as String)} · tercatat ${formatIdr(o['allocated'] as String)}',
                    style: DefaultTextStyle.of(
                      context,
                    ).style.copyWith(fontFeatures: stableDigits),
                  ),
                  trailing: TextButton(
                    onPressed: busy || stale
                        ? null
                        : () {
                            closed = o['closed'] as bool;
                            begin('resolution', {
                              'schedule_id': o['schedule_id'],
                              'occurrence_on': o['occurrence_on'],
                              'due_on': o['due_on'],
                              'reason': o['reason'],
                            });
                          },
                    child: const Text('Tinjau'),
                  ),
                ),
              if (occurrenceCursor != null)
                TextButton(
                  onPressed: busy ? null : () => more(false),
                  child: const Text('Jatuh tempo berikutnya'),
                ),
            ] else ...[
              periodControls(),
              if (projection != null)
                projectionView(
                  simulation == null
                      ? projection!
                      : simulation!['scenario'] as Map<String, dynamic>,
                  'Perkiraan saldo',
                ),
              if (projection == null)
                const UiPanel(
                  title: 'Belum ada hasil proyeksi',
                  children: [
                    Text(
                      'Pilih periode, lalu hitung untuk melihat perkiraan saldo dan data yang perlu ditinjau.',
                    ),
                  ],
                ),

              if (simulation != null)
                TextButton(
                  onPressed: busy || stale
                      ? null
                      : () => setState(() => simulation = null),
                  child: const Text('Batalkan simulasi'),
                ),
              ExpansionTile(
                key: const PageStorageKey('projection-simulation'),
                title: const Text(
                  'Coba simulasi pembelian',
                  style: TextStyle(fontSize: 16, fontWeight: FontWeight.w600),
                ),
                subtitle: const Text('Coba skenario tanpa mengubah data'),
                tilePadding: EdgeInsets.zero,
                shape: const Border(top: BorderSide(color: Color(0xFFEFE4E7))),
                collapsedShape: const Border(
                  top: BorderSide(color: Color(0xFFEFE4E7)),
                ),
                children: [simulationControls()],
              ),
              if (simulation != null) ...[
                Text(
                  'Selisih saldo akhir: ${formatIdr(simulation!['ending_delta'] as String)}',
                  style: DefaultTextStyle.of(
                    context,
                  ).style.copyWith(fontFeatures: stableDigits),
                ),
                Text(
                  'Selisih saldo terendah: ${formatIdr(simulation!['minimum_delta'] as String)}',
                  style: DefaultTextStyle.of(
                    context,
                  ).style.copyWith(fontFeatures: stableDigits),
                ),
                if (selectedSchedule != null &&
                    simulation!['schedule_edit'] != null)
                  TextButton(
                    onPressed: busy || stale
                        ? null
                        : () => scheduleForm(
                            schedules.firstWhere(
                              (s) => s['id'] == selectedSchedule,
                            ),
                            (simulation!['schedule_edit']
                                    as Map<String, dynamic>)['amount']
                                as String,
                          ),
                    child: const Text('Buka edit jadwal untuk review terpisah'),
                  ),
              ],
              if (projection != null) ...[
                projectionDetails(
                  simulation == null
                      ? projection!
                      : simulation!['scenario'] as Map<String, dynamic>,
                ),
                ExpansionTile(
                  title: const Text('Riwayat dan proyeksi'),
                  tilePadding: EdgeInsets.zero,
                  children: [
                    ProjectionChart(
                      timeline:
                          ((simulation == null
                                      ? projection!
                                      : simulation!['scenario'])['timeline']
                                  as List)
                              .cast<Map<String, dynamic>>(),
                      history: (projection!['history'] as List? ?? const [])
                          .cast<Map<String, dynamic>>(),
                      safeBalance: projection!['safe_balance'] as String?,
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                const Text(
                  'Perkiraan dan simulasi tidak mencatat transaksi atau mengubah jadwal.',
                  style: TextStyle(fontSize: 12),
                ),
              ],
            ],
          ],
        ],
        if (showProjection &&
            form == null &&
            pending == null &&
            !unknownResult) ...[
          const Divider(height: 32),
          LayoutBuilder(
            builder: (context, c) {
              final buttons = [
                OutlinedButton(
                  style: OutlinedButton.styleFrom(
                    side: const BorderSide(color: Color(0xFF641F2D)),
                    minimumSize: const Size(0, 48),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                  ),
                  onPressed: busy
                      ? null
                      : () {
                          setState(() => showProjection = false);
                          widget.onProjectionChanged?.call(false);
                        },
                  child: const Text('Kelola jadwal'),
                ),
                OutlinedButton.icon(
                  style: OutlinedButton.styleFrom(
                    side: const BorderSide(color: Color(0xFF641F2D)),
                    minimumSize: const Size(0, 48),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                  ),
                  onPressed: busy ? null : _load,
                  icon: const Icon(Icons.refresh),
                  label: const Text('Muat ulang'),
                ),
              ];
              return MediaQuery.textScalerOf(context).scale(14) > 20
                  ? Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: buttons,
                    )
                  : Row(
                      children: [
                        Expanded(child: buttons[0]),
                        const SizedBox(width: 12),
                        Expanded(child: buttons[1]),
                      ],
                    );
            },
          ),
        ] else if (pending == null && !unknownResult)
          OutlinedButton(
            onPressed: busy ? null : _load,
            child: const Text('Muat ulang jadwal'),
          ),
      ], fullWidth: (child) => child is ProjectionDetails),
    );
  }
}
