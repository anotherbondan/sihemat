import 'package:flutter/material.dart';
import '../ledger/ledger_repository.dart';
import '../ledger/display_time.dart';
import '../../ui/panels.dart';

/// Account-scoped child of LedgerScreen; no cached financial arithmetic.
class PlanningScreen extends StatefulWidget {
  const PlanningScreen({
    super.key,
    required this.repository,
    required this.close,
    this.navigationLock,
    this.initialProjection = false,
  });
  final LedgerRepository repository;
  final ValueNotifier<bool>? navigationLock;
  final VoidCallback close;
  final bool initialProjection;
  @override
  State<PlanningScreen> createState() => _PlanningScreenState();
}

class _PlanningScreenState extends State<PlanningScreen> {
  final _scroll = ScrollController();
  Map<String, dynamic>? setup, projection, simulation;
  final schedules = <Map<String, dynamic>>[];
  final occurrences = <Map<String, dynamic>>[];
  final coverage = <Map<String, dynamic>>[];
  final fields = <String, TextEditingController>{};
  final scroll = ScrollController();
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
  int visibleDays = 30;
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
    scroll.dispose();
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

  Future<void> _load() async {
    setState(() {
      busy = true;
      error = null;
    });
    try {
      final s = await widget.repository.read('onboarding');
      final page = await widget.repository.read('schedules');
      final status = await widget.repository.read('planning-status');
      final now = DateTime.now();
      if (occurrenceStart.isEmpty) {
        occurrenceStart = day(now.subtract(const Duration(days: 30)));
        occurrenceEnd = day(now.add(const Duration(days: 335)));
      }
      final occ = await widget.repository.read(
        'occurrences?start=$occurrenceStart&end=$occurrenceEnd',
      );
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
        if (error != null && _scroll.hasClients) _scroll.jumpTo(0);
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
  }

  void begin(String type, Map<String, dynamic> values) {
    setState(() {
      form = type;
      review = false;
      pending = null;
      error = null;
      resetFields(values);
    });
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
  }

  void reviewForm() {
    if (form == 'schedule') {
      prepare(
        editingSchedule == null ? 'POST' : 'PATCH',
        'schedules${editingSchedule == null ? '' : '/${editingSchedule!['id']}'}',
        {
          'kind': kind,
          'amount': value('amount'),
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
      setState(() {
        pending = null;
        form = null;
        review = false;
        unknownResult = false;
      });
      await _load();
    } catch (e) {
      if (!mounted) return;
      setState(() {
        if (e == LedgerFailure.stale ||
            e == LedgerFailure.invalid ||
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
      if (mounted) setState(() => busy = false);
    }
  }

  Future<void> calculate({bool simulate = false}) async {
    if (busy || stale) return;
    setState(() {
      busy = true;
      error = null;
      if (!simulate) {
        projection = null;
      }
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
            'purchase_amount': value('purchase_amount'),
            'purchase_on': value('purchase_on'),
          });
        }
        if (value('monthly_reduction').isNotEmpty) {
          body.addAll({
            'monthly_reduction': value('monthly_reduction'),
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
        visibleDays = 30;
      });
    } catch (e) {
      if (mounted) {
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

  Widget textField(String key, String label) => TextField(
    controller: fields[key],
    decoration: InputDecoration(labelText: label),
  );
  Widget choice(
    String value,
    List<String> values,
    ValueChanged<String?> change,
  ) => DropdownButton<String>(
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
  Widget projectionView(Map<String, dynamic> p, String title) => UiPanel(
    title: title,
    icon: Icons.insights_outlined,
    children: [
      Text(
        'Status: ${p['status'] == 'complete' ? 'Cakupan terkonfirmasi' : 'Perlu ditinjau, angka bersyarat'}',
      ),
      Text(
        '${formatLedgerDay(p['starts_on'] as String?)} hingga ${formatLedgerDay(p['ends_on'] as String?)}',
      ),
      Text('Saldo tercatat: ${formatIdr(p['recorded_balance'] as String)}'),
      Text(
        'Saldo akhir: ${formatIdr(p['ending_balance'] as String)}',
        style: Theme.of(
          context,
        ).textTheme.titleLarge?.copyWith(fontWeight: FontWeight.w600),
      ),
      Text('Saldo terendah: ${formatIdr(p['minimum_balance'] as String)}'),
      Text(
        'Batas aman pada proyeksi: ${p['forecast_below_safe'] == null
            ? 'Belum dapat disimpulkan'
            : p['forecast_below_safe'] == true
            ? 'Di bawah batas'
            : 'Tidak di bawah batas pada basis ini'}',
      ),
      for (final issue in p['issues'] as List)
        Text(
          'Perlu ditinjau: ${issue == 'income_coverage_missing'
              ? 'Cakupan pemasukan belum mencakup horizon.'
              : issue == 'expense_coverage_missing'
              ? 'Cakupan pengeluaran belum mencakup horizon.'
              : issue == 'unresolved_due_occurrences'
              ? 'Ada jadwal jatuh tempo yang belum diselesaikan.'
              : issue.toString().replaceFirst('income_unknown:', 'Pemasukan belum diketahui:').replaceFirst('expense_unknown:', 'Pengeluaran belum diketahui:')}',
        ),
      ExpansionTile(
        title: const Text('Rincian dan asumsi'),
        tilePadding: EdgeInsets.zero,
        shape: const Border(),
        collapsedShape: const Border(),
        children: [
          Text(
            'Diperbarui ${formatLedgerTime(p['as_of'] as String?, p['timezone'] as String? ?? 'UTC', time: true)}',
          ),
          Text(
            'Tanggal pertama di bawah batas (bersyarat): ${p['forecast_below_safe'] == null
                ? 'Belum dapat disimpulkan'
                : p['first_below_safe'] == null
                ? 'Tidak ada pada angka bersyarat'
                : formatLedgerDay(p['first_below_safe'] as String?)}',
          ),
          for (final a in p['assumptions'] as List) Text('Asumsi: $a'),
          for (final o in p['unresolved'] as List) ...[
            Text(
              'Belum selesai: ${o['occurrence_on']} · jatuh tempo ${o['due_on']} · sisa ${formatIdr(o['remaining'] as String)}',
            ),
            TextButton(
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
              child: const Text('Tinjau occurrence jatuh tempo'),
            ),
          ],
          ExpansionTile(
            title: const Text('Tabel harian'),
            children: [
              SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                child: DataTable(
                  columns: const [
                    DataColumn(label: Text('Tanggal')),
                    DataColumn(label: Text('Masuk')),
                    DataColumn(label: Text('Keluar')),
                    DataColumn(label: Text('Saldo')),
                  ],
                  rows: (p['timeline'] as List)
                      .take(visibleDays)
                      .map(
                        (d) => DataRow(
                          cells: [
                            DataCell(Text(d['on'] as String)),
                            for (final k in ['income', 'expense', 'balance'])
                              DataCell(Text(formatIdr(d[k] as String))),
                          ],
                        ),
                      )
                      .toList(),
                ),
              ),
              if ((p['timeline'] as List).length > visibleDays)
                TextButton(
                  onPressed: () => setState(() => visibleDays += 30),
                  child: const Text('30 tanggal berikutnya'),
                ),
            ],
          ),
          ExpansionTile(
            title: const Text('Sisa rencana jadwal'),
            children: [
              for (final o in p['occurrences'] as List)
                ListTile(
                  title: Text('${o['due_on']} · ${o['source']}'),
                  subtitle: Text(
                    'Identitas: ${o['schedule_id']}/${o['occurrence_on']}\nSisa ${formatIdr(o['remaining'] as String)} · ketidakpastian: ${o['uncertainty'] ?? 'Tidak dicatat'}',
                  ),
                ),
            ],
          ),
        ],
      ),
    ],
  );
  String _compactIdr(String amount) => formatIdr(amount).replaceAll(',00', '');

  Map<String, dynamic> _rule(Map<String, dynamic> schedule) =>
      ((schedule['versions'] as List).last as Map<String, dynamic>)['rule']
          as Map<String, dynamic>;

  Widget _scheduleCard(Map<String, dynamic> schedule) {
    final rule = _rule(schedule);
    final income = rule['kind'] == 'income';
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
                  rule['source'] as String? ?? 'Jadwal tanpa nama',
                  style: const TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ),
              Text(
                '${income ? '+' : '-'}${_compactIdr(rule['amount'] as String)}',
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
            '${rule['repeat']} · mulai ${rule['first_on']} · ${rule['category'] ?? 'Tanpa kategori'} · ${rule['uncertainty'] ?? 'Tidak pasti'}',
            style: const TextStyle(color: Color(0xFF765E5B)),
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              Expanded(
                child: OutlinedButton(
                  onPressed: busy || stale
                      ? null
                      : () => scheduleForm(schedule),
                  style: OutlinedButton.styleFrom(
                    foregroundColor: const Color(0xFF6E1D2D),
                    minimumSize: const Size.fromHeight(48),
                    side: const BorderSide(color: Color(0xFF6E1D2D)),
                  ),
                  child: const Text('Edit jadwal'),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: OutlinedButton(
                  onPressed: busy || stale || rule['stopped'] == true
                      ? null
                      : () {
                          form = 'stop';
                          prepare(
                            'DELETE',
                            'schedules/${schedule['id']}?expected_revision=$revision',
                            {},
                          );
                        },
                  style: OutlinedButton.styleFrom(
                    foregroundColor: const Color(0xFF6E1D2D),
                    minimumSize: const Size.fromHeight(48),
                    side: const BorderSide(color: Color(0xFF6E1D2D)),
                  ),
                  child: const Text('Hentikan jadwal'),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _planningDesign(BuildContext context) => Scaffold(
    backgroundColor: const Color(0xFFEFE6DA),
    body: SafeArea(
      child: form != null
          ? _legacyBuild(context)
          : ListView(
              controller: _scroll,
              padding: const EdgeInsets.fromLTRB(24, 28, 24, 24),
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        showProjection ? 'Proyeksi' : 'Jadwal',
                        style: const TextStyle(
                          fontSize: 26,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                    ),
                    if (!showProjection)
                      FilledButton(
                        onPressed: busy || stale ? null : scheduleForm,
                        style: FilledButton.styleFrom(
                          backgroundColor: const Color(0xFF6E1D2D),
                        ),
                        child: const Text('Tambah jadwal'),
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
                if (setup != null && !unknownResult)
                  TextButton(
                    onPressed: busy ? null : _load,
                    child: const Text('Muat ulang jadwal'),
                  ),
                const SizedBox(height: 14),
                Row(
                  children: [
                    Expanded(
                      child: _modeButton(
                        'Jadwal',
                        !showProjection,
                        () => setState(() => showProjection = false),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: _modeButton(
                        'Proyeksi',
                        showProjection,
                        () => setState(() => showProjection = true),
                      ),
                    ),
                  ],
                ),
                if (!showProjection) ...[
                  if (occurrences.any((o) => o['closed'] != true))
                    Container(
                      margin: const EdgeInsets.only(top: 14, bottom: 12),
                      padding: const EdgeInsets.all(16),
                      decoration: BoxDecoration(
                        color: const Color(0xFFFFF0B8),
                        borderRadius: BorderRadius.circular(16),
                      ),
                      child: const Text(
                        'Occurrence jatuh tempo. Tinjau jadwal.',
                        style: TextStyle(
                          fontWeight: FontWeight.w700,
                          color: Color(0xFF8E410B),
                        ),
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
                  for (final c in coverage)
                    Text(
                      'Cakupan ${c['kind']}: ${c['confirmed_through']} · ${c['no_known_schedules'] == true ? 'tidak ada jadwal diketahui' : 'jadwal ditinjau'} · ${c['unknown_details'] ?? 'tanpa data tidak diketahui'}',
                    ),

                  for (final schedule in schedules) _scheduleCard(schedule),
                  Text('Occurrence pada $occurrenceStart – $occurrenceEnd'),
                  for (final o in occurrences)
                    ListTile(
                      title: Text('${o['due_on']} · ${o['source']}'),
                      subtitle: Text(
                        'Sisa: ${formatIdr(o['remaining'] as String)} · realisasi ${formatIdr(o['allocated'] as String)}\nIdentitas ${o['occurrence_on']} · ${o['uncertainty'] ?? 'Tanpa catatan ketidakpastian'}',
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
                      child: const Text('Occurrence berikutnya'),
                    ),

                  if (scheduleCursor != null)
                    OutlinedButton(
                      onPressed: busy ? null : () => more(true),
                      child: const Text('Jadwal berikutnya'),
                    ),
                ] else ...[
                  Row(
                    children: [
                      for (final entry in const [
                        ['30 hari', '30d'],
                        ['3 bln', '3m'],
                        ['6 bln', '6m'],
                        ['12 bln', '12m'],
                      ])
                        Expanded(
                          child: Padding(
                            padding: const EdgeInsets.only(right: 6),
                            child: _modeButton(
                              entry[0],
                              horizon == entry[1],
                              () => setState(() {
                                horizon = entry[1];
                                projection = null;
                                simulation = null;
                              }),
                            ),
                          ),
                        ),
                    ],
                  ),
                  const SizedBox(height: 14),
                  Container(
                    padding: const EdgeInsets.all(16),
                    decoration: BoxDecoration(
                      color: const Color(0xFFFBF7F1),
                      borderRadius: BorderRadius.circular(18),
                      border: Border.all(color: const Color(0xFFDCCFC0)),
                    ),
                    child: projection == null
                        ? const Text(
                            'Hitung proyeksi untuk melihat perubahan saldo berdasarkan jadwal terkonfirmasi.',
                          )
                        : projectionView(projection!, 'Proyeksi baseline'),
                  ),
                  const SizedBox(height: 14),
                  FilledButton(
                    onPressed: busy || stale ? null : () => calculate(),
                    style: FilledButton.styleFrom(
                      backgroundColor: const Color(0xFF6E1D2D),
                      minimumSize: const Size.fromHeight(50),
                    ),
                    child: const Text('Hitung proyeksi'),
                  ),
                  const SizedBox(height: 14),
                  Container(
                    padding: const EdgeInsets.all(16),
                    decoration: BoxDecoration(
                      color: const Color(0xFFFBF7F1),
                      borderRadius: BorderRadius.circular(18),
                      border: Border.all(color: const Color(0xFFDCCFC0)),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: _simulationFields(),
                    ),
                  ),
                ],
              ],
            ),
    ),
    bottomNavigationBar: NavigationBar(
      selectedIndex: showProjection ? 3 : 2,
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
        if (index == 4) Navigator.of(context).pushNamed('/assistant');
      },
    ),
  );

  Widget _modeButton(String label, bool selected, VoidCallback onTap) =>
      OutlinedButton(
        onPressed: busy ? null : onTap,
        style: OutlinedButton.styleFrom(
          foregroundColor: selected
              ? const Color(0xFFFFFBF7)
              : const Color(0xFF241318),
          backgroundColor: selected ? const Color(0xFF6E1D2D) : null,
          minimumSize: const Size.fromHeight(48),
          side: BorderSide(
            color: selected ? const Color(0xFF6E1D2D) : const Color(0xFFCDBEAF),
          ),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(14),
          ),
        ),
        child: Text(label),
      );

  List<Widget> _simulationFields() => [
    const Text('Simulasi sementara; tidak mengubah data terkonfirmasi.'),
    TextField(
      controller: fields.putIfAbsent(
        'purchase_amount',
        () => TextEditingController(),
      ),
      onChanged: (_) => setState(() => simulation = null),
      decoration: const InputDecoration(
        labelText: 'Pembelian sekali IDR (500000.00)',
      ),
    ),
    TextField(
      controller: fields.putIfAbsent(
        'purchase_on',
        () => TextEditingController(),
      ),
      onChanged: (_) => setState(() => simulation = null),
      decoration: const InputDecoration(
        labelText: 'Tanggal pembelian YYYY-MM-DD',
      ),
    ),
    DropdownButton<String>(
      value: selectedSchedule,
      hint: const Text('Pilih jadwal pengeluaran bulanan'),
      items: schedules
          .where((s) {
            final r = (s['versions'] as List).last['rule'];
            return r['kind'] == 'expense' && r['repeat'] == 'monthly';
          })
          .map(
            (s) => DropdownMenuItem(
              value: s['id'] as String,
              child: Text(
                ((s['versions'] as List).last['rule']['source']) as String,
              ),
            ),
          )
          .toList(),
      onChanged: busy
          ? null
          : (v) => setState(() {
              selectedSchedule = v;
              simulation = null;
            }),
    ),
    TextField(
      controller: fields.putIfAbsent(
        'monthly_reduction',
        () => TextEditingController(),
      ),
      onChanged: (_) => setState(() => simulation = null),
      decoration: const InputDecoration(
        labelText: 'Pengurangan per occurrence bulanan IDR (200000.00)',
      ),
    ),
    FilledButton(
      onPressed: busy || stale ? null : () => calculate(simulate: true),
      child: const Text('Coba simulasi'),
    ),
    if (simulation != null) ...[
      Text(
        'Selisih saldo akhir: ${formatIdr(simulation!['ending_delta'] as String)}',
      ),
      Text(
        'Selisih minimum: ${formatIdr(simulation!['minimum_delta'] as String)} · D07: ${simulation!['deterioration']}',
      ),
      projectionView(
        simulation!['scenario'] as Map<String, dynamic>,
        'Skenario sementara',
      ),
      if (selectedSchedule != null && simulation!['schedule_edit'] != null)
        TextButton(
          onPressed: busy || stale
              ? null
              : () => scheduleForm(
                  schedules.firstWhere((s) => s['id'] == selectedSchedule),
                  (simulation!['schedule_edit']
                          as Map<String, dynamic>)['amount']
                      as String,
                ),
          child: const Text('Buka edit jadwal untuk review terpisah'),
        ),
    ],
  ];

  @override
  Widget build(BuildContext context) {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      final notifier = widget.navigationLock;
      final locked = busy || unknownResult || form != null;
      if (notifier != null && notifier.value != locked) notifier.value = locked;
    });
    return ListView(
      controller: scroll,
      padding: const EdgeInsets.all(24),
      children: [
        if (busy) const LinearProgressIndicator(),
        if (error != null) Text(error!),
        if (widget.navigationLock == null)
          TextButton(
            onPressed: busy || unknownResult ? null : widget.close,
            child: const Text('Kembali ke beranda'),
          ),
        if (setup != null) ...[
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
                  "${const {'kind': 'Arah', 'amount': 'Nominal estimasi', 'first_on': 'Tanggal pertama', 'repeat': 'Pengulangan', 'end_on': 'Tanggal akhir', 'category': 'Kategori', 'source': 'Sumber', 'uncertainty': 'Ketidakpastian', 'confirmed_through': 'Cakupan sampai', 'no_known_schedules': 'Tidak ada jadwal diketahui', 'unknown_details': 'Belum diketahui', 'due_on': 'Jatuh tempo', 'closed': 'Tutup sisa', 'reason': 'Alasan'}[e.key] ?? e.key}: ${e.value ?? 'Belum diisi'}",
                ),
              const Text(
                'Perubahan jadwal berlaku mulai besok lokal. Kewajiban lama dan transaksi tetap tersimpan.',
              ),
              FilledButton(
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
              FilledButton(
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
                  ButtonSegment(value: false, label: Text('Jadwal')),
                  ButtonSegment(
                    value: true,
                    label: Text(
                      'Proyeksi',
                      key: Key('planning-projection-tab'),
                    ),
                  ),
                ],
                selected: {showProjection},
                onSelectionChanged: busy || unknownResult
                    ? null
                    : (selection) =>
                          setState(() => showProjection = selection.single),
              ),
            ),
            const SizedBox(height: 20),
            if (!showProjection) ...[
              FilledButton(
                onPressed: busy || stale ? null : scheduleForm,
                child: const Text('Tambah jadwal'),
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
              for (final c in coverage)
                Text(
                  'Cakupan ${c['kind']}: ${c['confirmed_through']} · ${c['no_known_schedules'] == true ? 'tidak ada jadwal diketahui' : 'jadwal ditinjau'} · ${c['unknown_details'] ?? 'tanpa data tidak diketahui'}',
                ),
              for (final s in schedules)
                Card(
                  child: Column(
                    children: [
                      for (final v in s['versions'] as List)
                        Text(
                          'Berlaku ${v['effective_from']} – ${v['effective_until'] ?? 'seterusnya'}: ${v['rule']}',
                        ),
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
                ),
              if (scheduleCursor != null)
                TextButton(
                  onPressed: busy ? null : () => more(true),
                  child: const Text('Jadwal berikutnya'),
                ),
              Text('Occurrence pada $occurrenceStart – $occurrenceEnd'),
              for (final o in occurrences)
                ListTile(
                  title: Text('${o['due_on']} · ${o['source']}'),
                  subtitle: Text(
                    'Sisa: ${formatIdr(o['remaining'] as String)} · realisasi ${formatIdr(o['allocated'] as String)}\nIdentitas ${o['occurrence_on']} · ${o['uncertainty'] ?? 'Tanpa catatan ketidakpastian'}',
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
                  child: const Text('Occurrence berikutnya'),
                ),
            ] else ...[
              UiPanel(
                title: 'Perkiraan saldo ke depan',
                icon: Icons.timeline_rounded,
                children: [
                  const Text(
                    'Dari jadwal yang Anda konfirmasi. Hasil bersyarat jika data belum lengkap.',
                  ),
                  choice(
                    horizon,
                    ['30d', '3m', '6m', '12m'],
                    (v) => setState(() {
                      horizon = v!;
                      projection = null;
                      simulation = null;
                    }),
                  ),
                  FilledButton(
                    onPressed: busy || stale ? null : () => calculate(),
                    child: const Text('Hitung proyeksi'),
                  ),
                ],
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
              if (projection != null)
                projectionView(projection!, 'Proyeksi baseline'),
              UiPanel(
                children: [
                  ExpansionTile(
                    title: const Text('Simulasi pengeluaran'),
                    subtitle: const Text('Coba skenario tanpa mengubah data'),
                    tilePadding: EdgeInsets.zero,
                    shape: const Border(),
                    collapsedShape: const Border(),
                    children: [
                      const Text(
                        'Simulasi sementara; tidak mengubah data terkonfirmasi.',
                      ),
                      TextField(
                        controller: fields.putIfAbsent(
                          'purchase_amount',
                          () => TextEditingController(),
                        ),
                        onChanged: (_) => setState(() => simulation = null),
                        decoration: const InputDecoration(
                          labelText: 'Pembelian sekali IDR (500000.00)',
                        ),
                      ),
                      TextField(
                        controller: fields.putIfAbsent(
                          'purchase_on',
                          () => TextEditingController(),
                        ),
                        onChanged: (_) => setState(() => simulation = null),
                        decoration: const InputDecoration(
                          labelText: 'Tanggal pembelian YYYY-MM-DD',
                        ),
                      ),
                      DropdownButton<String>(
                        isExpanded: true,
                        value: selectedSchedule,
                        hint: const Text('Pilih jadwal pengeluaran bulanan'),
                        items: schedules
                            .where((s) {
                              final r = (s['versions'] as List).last['rule'];
                              return r['kind'] == 'expense' &&
                                  r['repeat'] == 'monthly';
                            })
                            .map(
                              (s) => DropdownMenuItem(
                                value: s['id'] as String,
                                child: Text(
                                  ((s['versions'] as List)
                                          .last['rule']['source'])
                                      as String,
                                ),
                              ),
                            )
                            .toList(),
                        onChanged: busy
                            ? null
                            : (v) => setState(() {
                                selectedSchedule = v;
                                simulation = null;
                              }),
                      ),
                      TextField(
                        controller: fields.putIfAbsent(
                          'monthly_reduction',
                          () => TextEditingController(),
                        ),
                        onChanged: (_) => setState(() => simulation = null),
                        decoration: const InputDecoration(
                          labelText:
                              'Pengurangan per occurrence bulanan IDR (200000.00)',
                        ),
                      ),
                      FilledButton(
                        onPressed: busy || stale
                            ? null
                            : () => calculate(simulate: true),
                        child: const Text('Coba simulasi'),
                      ),
                    ],
                  ),
                ],
              ),
              if (simulation != null) ...[
                Text(
                  'Selisih saldo akhir: ${formatIdr(simulation!['ending_delta'] as String)}',
                ),
                Text(
                  'Selisih minimum: ${formatIdr(simulation!['minimum_delta'] as String)} · D07: ${simulation!['deterioration']}',
                ),
                projectionView(
                  simulation!['scenario'] as Map<String, dynamic>,
                  'Skenario sementara',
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
            ],
          ],
        ],
        if (pending == null && !unknownResult)
          OutlinedButton(
            onPressed: busy ? null : _load,
            child: const Text('Muat ulang jadwal'),
          ),
      ],
    );
  }
}
