import '../../ui/text_field.dart';
import '../../ui/calendar_field.dart';
import '../ledger/transaction_time_field.dart';
import 'package:flutter/material.dart';
import '../ledger/ledger_repository.dart';
import 'draft.dart';
import 'voice_input.dart';
import '../../ui/panels.dart';

class AssistantScreen extends StatefulWidget {
  const AssistantScreen({
    super.key,
    required this.repository,
    required this.close,
    this.navigationLock,
    required this.manual,
  });
  final LedgerRepository repository;
  final ValueNotifier<bool>? navigationLock;
  final VoidCallback close, manual;
  @override
  State<AssistantScreen> createState() => _AssistantScreenState();
}

class _AssistantScreenState extends State<AssistantScreen> {
  final scroll = ScrollController();
  int revision = 0;
  String timezone = '';
  String? cid, error, messageCursor, draftCursor;
  final messages = <Map<String, dynamic>>[];
  final drafts = <DraftView>[];
  final text = TextEditingController();
  Map<String, dynamic>? queuedMessage;
  final periodStart = TextEditingController(),
      periodEnd = TextEditingController();
  final fields = <String, TextEditingController>{};
  late final VoiceInputController voice;
  String? kind, essentiality;
  DraftView? editing, review;
  bool busy = false, stale = false, unknown = false, deleting = false;
  String voiceState = 'idle';
  int voiceSeconds = 0;
  bool voiceTranscript = false;
  LedgerOperation? pending;
  String? pendingKind;
  @override
  void initState() {
    super.initState();
    voice = VoiceInputController(
      onTick: (value) {
        if (mounted) setState(() => voiceSeconds = value);
      },
      onTranscript: (value) {
        if (mounted) {
          setState(() {
            text.text = value;
            voiceTranscript = true;
          });
        }
      },
      onState: (state) {
        if (mounted) setState(() => voiceState = state);
      },
      onError: (message) {
        if (mounted) setState(() => error = message);
      },
    );
    _load();
  }

  @override
  void dispose() {
    for (final c in [text, periodStart, periodEnd, ...fields.values]) {
      c.dispose();
    }
    voice.dispose();
    scroll.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    if (unknown) return;
    setState(() {
      busy = true;
      error = null;
    });
    try {
      final profile = await widget.repository.read('onboarding');
      final list = await widget.repository.read('conversations');
      final rev = profile['financial_revision'];
      final conversations = <Map<String, dynamic>>[
        ...(list['conversations'] as List).cast<Map<String, dynamic>>(),
      ];
      if (list['financial_revision'] != rev) throw LedgerFailure.stale;
      var cursor = list['next_cursor'] as String?;
      while (cursor != null) {
        final page = await widget.repository.read(
          'conversations?cursor=$cursor',
        );
        if (!mounted) return;
        if (page['financial_revision'] != rev) throw LedgerFailure.stale;
        conversations.addAll(
          (page['conversations'] as List).cast<Map<String, dynamic>>(),
        );
        cursor = page['next_cursor'] as String?;
      }
      // The API paginates by UUID, so choose by creation time across all pages.
      conversations.sort((a, b) {
        final order = DateTime.parse(
          b['created_at'] as String,
        ).compareTo(DateTime.parse(a['created_at'] as String));
        return order != 0
            ? order
            : (a['id'] as String).compareTo(b['id'] as String);
      });
      final selected = conversations.any((c) => c['id'] == cid)
          ? cid
          : conversations.firstOrNull?['id'] as String?;
      Map<String, dynamic>? history, proposals;
      if (selected != null) {
        history = await widget.repository.read(
          'conversations/$selected/messages',
        );
        proposals = await widget.repository.read(
          'transaction-drafts?conversation_id=$selected',
        );
      }
      if (!mounted) return;
      if ([
        list,
        if (history != null) history,
        if (proposals != null) proposals,
      ].any((v) => v['financial_revision'] != rev)) {
        throw LedgerFailure.stale;
      }
      setState(() {
        revision = rev as int;
        timezone = profile['timezone'] as String;
        stale = false;
        cid = selected;
        messages
          ..clear()
          ..addAll((history?['messages'] as List? ?? []).cast());
        messageCursor = history?['next_cursor'] as String?;
        drafts
          ..clear()
          ..addAll(
            (proposals?['drafts'] as List? ?? []).map(
              (d) => DraftView.fromJson(d as Map<String, dynamic>),
            ),
          );
        draftCursor = proposals?['next_cursor'] as String?;
        review = null;
        editing = null;
        deleting = false;
      });
    } catch (_) {
      if (mounted) {
        setState(() {
          stale = true;
          error = 'Riwayat belum tersedia atau berubah. Muat ulang.';
        });
      }
    } finally {
      if (mounted) {
        setState(() => busy = false);
      }
    }
  }

  Future<void> more(String type) async {
    if (busy || unknown) return;
    setState(() => busy = true);
    try {
      final path = type == 'messages'
          ? 'conversations/$cid/messages?cursor=$messageCursor'
          : 'transaction-drafts?conversation_id=$cid&cursor=$draftCursor';
      final out = await widget.repository.read(path);
      if (!mounted) return;
      if (out['financial_revision'] != revision) {
        throw LedgerFailure.stale;
      }
      setState(() {
        if (type == 'messages') {
          messages.addAll((out['messages'] as List).cast());
          messageCursor = out['next_cursor'] as String?;
        } else {
          drafts.addAll(
            (out['drafts'] as List).map(
              (d) => DraftView.fromJson(d as Map<String, dynamic>),
            ),
          );
          draftCursor = out['next_cursor'] as String?;
        }
      });
    } catch (_) {
      if (mounted) {
        setState(() {
          stale = true;
          error = 'Riwayat berubah. Muat ulang sebelum melanjutkan.';
        });
      }
    } finally {
      if (mounted) {
        setState(() => busy = false);
      }
    }
  }

  Future<void> act(String type, LedgerOperation op) async {
    if (busy) return;
    var created = false;
    pending = op;
    pendingKind = type;
    setState(() {
      busy = true;
      error = null;
    });
    try {
      final out = await widget.repository.save(op);
      if (!mounted) return;
      final createdId = type == 'create'
          ? (out['conversation'] as Map<String, dynamic>)['id'] as String
          : null;
      if (createdId != null && createdId.isEmpty) {
        throw LedgerFailure.unavailable;
      }
      setState(() {
        unknown = false;
        pending = null;
        pendingKind = null;
        revision = out['financial_revision'] as int;
      });
      if (type == 'edit') {
        final saved = DraftView.fromJson(out['draft'] as Map<String, dynamic>);
        setState(() {
          editing = null;
          review = saved;
          final i = drafts.indexWhere((d) => d.id == saved.id);
          if (i >= 0) drafts[i] = saved;
        });
      } else {
        if (type == 'create') {
          cid = createdId;
          created = true;
        }
        if (type == 'delete') {
          cid = null;
          messages.clear();
          drafts.clear();
        }
        if (type == 'send') {
          text.clear();
          voiceTranscript = false;
        }
        if (!created) await _load();
      }
    } catch (e) {
      if (!mounted) return;
      setState(() {
        if (e == LedgerFailure.stale ||
            e == LedgerFailure.invalid ||
            e == LedgerFailure.unauthorized) {
          pending = null;
          pendingKind = null;
          unknown = false;
          stale = true;
          review = null;
          error =
              'Data berubah atau input ditolak. Muat ulang dan tinjau kembali.';
        } else {
          unknown = true;
          error =
              'Hasil operasi belum diketahui. Coba lagi dengan operasi yang sama.';
        }
      });
    } finally {
      if (mounted) {
        setState(() => busy = false);
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (mounted && scroll.hasClients) {
            scroll.jumpTo(0);
          }
        });
      }
    }
    if (created && mounted && queuedMessage != null) {
      final body = queuedMessage!;
      queuedMessage = null;
      await act(
        'send',
        LedgerOperation('POST', 'conversations/$cid/messages', {
          ...body,
          'expected_revision': revision,
        }),
      );
    }
  }

  void send({bool insight = false}) {
    if (blocked || (!insight && text.text.trim().isEmpty)) return;
    final body = <String, dynamic>{
      'expected_revision': revision,
      'text': text.text.trim().isEmpty
          ? 'Ringkasan periode dari backend.'
          : text.text,
      'input_kind': voiceTranscript ? 'voice_transcript' : 'text',
      'intent': insight ? 'insight' : 'auto',
      if (insight && periodStart.text.isNotEmpty)
        'period_start': periodStart.text,
      if (insight && periodEnd.text.isNotEmpty) 'period_end': periodEnd.text,
    };
    if (cid == null) {
      queuedMessage = body;
      act(
        'create',
        LedgerOperation('POST', 'conversations', {
          'expected_revision': revision,
          'title': 'Asisten',
        }),
      );
    } else {
      act('send', LedgerOperation('POST', 'conversations/$cid/messages', body));
    }
  }

  void form(DraftView draft) {
    for (final c in fields.values) {
      c.dispose();
    }
    fields.clear();
    final item = draft.item;
    for (final key in [
      'amount',
      'occurred_on',
      'category',
      'income_source',
      'description',
    ]) {
      fields[key] = TextEditingController(text: item[key] as String? ?? '');
    }
    fields['occurred_at'] = TextEditingController(
      text: draft.data['occurred_at'] as String? ?? '',
    );
    setState(() {
      editing = draft;
      review = null;
      kind = item['kind'] as String?;
      essentiality = item['essentiality'] as String?;
      error = null;
    });
  }

  String? optional(String key) =>
      fields[key]!.text.isEmpty ? null : fields[key]!.text;
  void prepareReview() {
    final item = <String, dynamic>{
      'kind': kind,
      'amount': optional('amount'),
      'currency': 'IDR',
      'occurred_on': optional('occurred_on'),
      'description': fields['description']!.text,
      'category': optional('category'),
      'income_source': optional('income_source'),
      'essentiality': essentiality,
      'inferred_fields': <String>[],
    };
    act(
      'edit',
      LedgerOperation('PATCH', 'transaction-drafts/${editing!.id}', {
        'expected_revision': revision,
        'expected_draft_version': editing!.version,
        'item': item,
        'occurred_at': optional('occurred_at'),
      }),
    );
  }

  Widget field(String key, String label) => UiTextField(
    controller: fields[key],
    enabled: !busy && !unknown,
    decoration: InputDecoration(labelText: label),
  );
  Widget summary(DraftView d) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      if (d.status == 'confirmed')
        const Text(
          'Draft historis saat konfirmasi. Periksa data terbaru di daftar Transaksi.',
        ),
      Text(
        'Status draft: ${const {'confirmed': 'Transaksi dikonfirmasi', 'stale': 'Acuan berubah; tinjau ulang', 'expired': 'Kedaluwarsa; kirim permintaan baru', 'needs_confirmation': 'Menunggu review / konfirmasi', 'needs_clarification': 'Perlu dilengkapi'}[d.status]}',
      ),
      Text(
        'Nominal: ${d.item['amount'] == null ? 'Belum diketahui' : formatIdr(d.item['amount'] as String)}',
      ),
      Text(
        'Arah: ${d.item['kind'] == 'income'
            ? 'Pemasukan'
            : d.item['kind'] == 'expense'
            ? 'Pengeluaran'
            : 'Belum diketahui'}',
      ),
      Text('Tanggal: ${d.item['occurred_on'] ?? 'Belum diketahui'}'),
      Text(
        'Waktu efektif: ${d.data['occurred_at'] ?? 'Harus ditentukan'} / ${d.data['timezone']}',
      ),
      Text('Kategori: ${d.item['category'] ?? 'Belum ditentukan'}'),
      Text('Sumber: ${d.item['income_source'] ?? 'Belum diketahui'}'),
      Text(
        'Penandaan: ${const {'mandatory': 'Wajib', 'flexible': 'Fleksibel', 'unspecified': 'Tidak ditentukan'}[d.item['essentiality']] ?? 'Belum ditentukan'}',
      ),
      Text('Uraian: ${d.item['description']}'),
      Text(
        'Usulan yang diinferensi: ${(d.item['inferred_fields'] as List).join(', ')}',
      ),
      Text(
        'Acuan ${d.data['reference_at']} / revisi ${d.data['base_financial_revision']}; berlaku sampai ${d.data['expires_at']}',
      ),
      if (d.data['time_source'] == 'date_proposal')
        const Text(
          'Waktu adalah usulan dari tanggal: 12:00 lokal untuk tanggal lampau atau waktu acuan server untuk hari ini. Periksa sebelum konfirmasi.',
        ),
      if ((d.data['issues'] as List).isNotEmpty)
        const Text(
          'Lengkapi arah, nominal, tanggal dan waktu setelah saldo awal, tanpa waktu masa depan.',
        ),
    ],
  );
  Widget insight(Map<String, dynamic> d) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Text(
        d['financial_revision'] == revision
            ? 'Ringkasan pada acuan ini'
            : 'Ringkasan lama. Hitung ulang untuk data terbaru.',
      ),
      Text(
        'Acuan ${d['as_of']} / ${d['timezone']} / revisi ${d['financial_revision']}',
      ),
      Text('Periode ${d['period_start']} - ${d['period_end']}'),
      Text('Saldo tercatat: ${formatIdr(d['recorded_balance'] as String)}'),
      Text(
        'Pemasukan: ${formatIdr(d['income'] as String)} / Pengeluaran: ${formatIdr(d['expense'] as String)}',
      ),
      for (final c in d['categories'] as List)
        Text(
          '${c['category'] ?? 'Tanpa kategori'}: masuk ${formatIdr(c['income'] as String)}, keluar ${formatIdr(c['expense'] as String)}',
        ),
      if (d['partial_coverage'] == true)
        Text('Riwayat parsial sejak ${d['coverage_start']}.'),
    ],
  );
  Widget composer() {
    final colors = Theme.of(context).colorScheme;
    return Material(
      type: MaterialType.transparency,
      child: DecoratedBox(
        decoration: BoxDecoration(
          color: colors.surface,
          borderRadius: BorderRadius.circular(6),
          border: Border.all(color: colors.outlineVariant),
        ),
        child: Padding(
          padding: const EdgeInsets.all(4),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              Expanded(
                child: UiTextField(
                  inputKey: const Key('assistant-message-input'),
                  controller: text,
                  enabled: !blocked,
                  minLines: 1,
                  maxLines: 4,
                  maxLength: 4000,
                  keyboardType: TextInputType.multiline,
                  textInputAction: TextInputAction.newline,
                  decoration: const InputDecoration(
                    hintText: 'Tulis transaksi atau pertanyaan…',
                    counterText: '',
                    filled: false,
                    contentPadding: EdgeInsets.symmetric(
                      horizontal: 16,
                      vertical: 14,
                    ),
                    border: InputBorder.none,
                    enabledBorder: InputBorder.none,
                    focusedBorder: InputBorder.none,
                    disabledBorder: InputBorder.none,
                  ),
                ),
              ),
              const SizedBox(width: 4),
              ValueListenableBuilder<TextEditingValue>(
                valueListenable: text,
                builder: (context, value, _) => SizedBox.square(
                  dimension: 48,
                  child: IconButton.filled(
                    key: const Key('assistant-send'),
                    tooltip: 'Kirim pesan',
                    onPressed: blocked || value.text.trim().isEmpty
                        ? null
                        : send,
                    style: IconButton.styleFrom(
                      backgroundColor: colors.primary,
                      foregroundColor: colors.onPrimary,
                      shape: const CircleBorder(),
                    ),
                    icon: const Icon(Icons.send_rounded, size: 22),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget draftOverview(DraftView d) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Text(
        d.status == 'confirmed' ? 'Draf historis' : 'Draf belum tersimpan',
        style: Theme.of(context).textTheme.labelLarge?.copyWith(
          color: Theme.of(context).colorScheme.primary,
        ),
      ),
      const SizedBox(height: 8),
      Text(
        d.item['description'] as String,
        style: Theme.of(context).textTheme.titleMedium,
      ),
      const SizedBox(height: 8),
      Text(
        'Nominal: ${d.item['amount'] == null ? 'Belum diketahui' : formatIdr(d.item['amount'] as String)}',
      ),
      Text(
        d.item['kind'] == 'income'
            ? 'Pemasukan'
            : d.item['kind'] == 'expense'
            ? 'Pengeluaran'
            : 'Arah belum diketahui',
      ),
      Text(
        'Status: ${const {'confirmed': 'Dikonfirmasi', 'stale': 'Perlu tinjauan ulang', 'expired': 'Kedaluwarsa', 'needs_confirmation': 'Periksa sebelum konfirmasi', 'needs_clarification': 'Perlu dilengkapi'}[d.status]}',
      ),
    ],
  );

  bool get blocked => busy || stale || unknown;
  @override
  Widget build(BuildContext context) {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      final notifier = widget.navigationLock;
      final locked =
          busy || unknown || editing != null || review != null || deleting;
      if (notifier != null && notifier.value != locked) notifier.value = locked;
    });
    return Material(
      type: MaterialType.transparency,
      child: Column(
        children: [
          Expanded(
            child: ListView(
              controller: scroll,
              padding: const EdgeInsets.all(24),
              children: [
                if (messages.isEmpty && drafts.isEmpty && !busy)
                  Padding(
                    padding: const EdgeInsets.symmetric(vertical: 20),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Container(
                          padding: const EdgeInsets.all(18),
                          decoration: BoxDecoration(
                            color: Theme.of(
                              context,
                            ).colorScheme.primaryContainer,
                            borderRadius: BorderRadius.circular(24),
                          ),
                          child: Icon(
                            Icons.chat_bubble_outline_rounded,
                            color: Theme.of(context).colorScheme.primary,
                            size: 30,
                          ),
                        ),
                        const SizedBox(height: 16),
                        Text(
                          'Mulai dari catatan hari ini',
                          style: Theme.of(context).textTheme.titleLarge
                              ?.copyWith(fontWeight: FontWeight.w600),
                        ),
                        const SizedBox(height: 8),
                        const Text(
                          'Tulis pemasukan atau pengeluaran, lalu periksa drafnya.',
                        ),
                        const SizedBox(height: 16),
                        Wrap(
                          spacing: 8,
                          runSpacing: 8,
                          children: [
                            ActionChip(
                              label: const Text('Catat pengeluaran'),
                              onPressed: blocked
                                  ? null
                                  : () => text.text = 'Makan siang 25 ribu',
                            ),
                            ActionChip(
                              label: const Text('Catat pemasukan'),
                              onPressed: blocked
                                  ? null
                                  : () =>
                                        text.text = 'Terima uang saku 500 ribu',
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                Text(
                  'AI dapat keliru. Periksa draf sebelum konfirmasi.',
                  style: Theme.of(context).textTheme.bodySmall,
                ),
                const SizedBox(height: 8),
                if (busy) const UiSkeleton(),
                if (error != null)
                  Text(
                    error!,
                    style: TextStyle(
                      color: Theme.of(context).colorScheme.error,
                    ),
                  ),
                if (unknown)
                  UiButton(
                    onPressed: busy ? null : () => act(pendingKind!, pending!),
                    child: const Text('Coba operasi yang sama'),
                  ),
                Wrap(
                  spacing: 8,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    TextButton.icon(
                      onPressed: busy || unknown ? null : widget.manual,
                      icon: const Icon(Icons.edit_note),
                      label: const Text('Gunakan transaksi manual'),
                    ),
                    if (!unknown)
                      IconButton(
                        tooltip: 'Muat ulang asisten',
                        onPressed: busy ? null : _load,
                        icon: const Icon(Icons.refresh),
                      ),
                    if (widget.navigationLock == null)
                      IconButton(
                        tooltip: 'Kembali ke beranda',
                        onPressed: busy || unknown ? null : widget.close,
                        icon: const Icon(Icons.home_outlined),
                      ),
                  ],
                ),
                const SizedBox(height: 12),
                if (editing != null) ...[
                  UiPanel(
                    children: [
                      const Text('Koreksi draft'),
                      summary(editing!),
                      DropdownButton<String>(
                        isExpanded: true,
                        value: kind,
                        hint: const Text('Pilih arah transaksi'),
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
                        onChanged: blocked
                            ? null
                            : (v) => setState(() => kind = v),
                      ),
                      field('amount', 'Nominal draft IDR (500000.00)'),
                      CalendarField(
                        controller: fields['occurred_on']!,
                        label: 'Tanggal draft',
                        timezone: timezone,
                        enabled: !busy && !unknown,
                        optional: true,
                      ),
                      TransactionTimeField(
                        controller: fields['occurred_at']!,
                        optional: true,
                        timezone: timezone,
                        enabled: !busy && !unknown,
                      ),
                      field('description', 'Uraian draft'),
                      field('category', 'Kategori draft opsional'),
                      field('income_source', 'Sumber pemasukan draft opsional'),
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
                        onChanged: blocked
                            ? null
                            : (v) => setState(() => essentiality = v),
                      ),
                      TextButton(
                        onPressed: blocked
                            ? null
                            : () => setState(() => essentiality = null),
                        child: const Text('Kosongkan penandaan'),
                      ),
                      UiButton(
                        onPressed: blocked ? null : prepareReview,
                        child: const Text('Tinjau koreksi draft'),
                      ),
                      TextButton(
                        onPressed: busy || unknown
                            ? null
                            : () => setState(() => editing = null),
                        child: const Text('Batal koreksi draft'),
                      ),
                    ],
                  ),
                ] else if (review != null) ...[
                  UiPanel(
                    children: [
                      const Text('Review transaksi sebelum konfirmasi'),
                      summary(review!),
                      const Text(
                        'Konfirmasi berikut membuat satu transaksi dan menjadikan kategori/sumber/penandaan yang terlihat sebagai data terkonfirmasi.',
                      ),
                      UiButton(
                        onPressed:
                            blocked || review!.status != 'needs_confirmation'
                            ? null
                            : () => act(
                                'confirm',
                                LedgerOperation(
                                  'POST',
                                  'transaction-drafts/${review!.id}/confirm',
                                  {
                                    'expected_revision': revision,
                                    'expected_draft_version': review!.version,
                                  },
                                ),
                              ),
                        child: const Text('Konfirmasi transaksi'),
                      ),
                      TextButton(
                        onPressed: busy || unknown ? null : () => form(review!),
                        child: const Text('Koreksi lagi'),
                      ),
                      TextButton(
                        onPressed: busy || unknown
                            ? null
                            : () => setState(() => review = null),
                        child: const Text('Batal konfirmasi draft'),
                      ),
                    ],
                  ),
                ] else if (deleting) ...[
                  UiPanel(
                    children: [
                      const Text(
                        'Hapus seluruh pesan dan draft percakapan ini? Transaksi yang sudah dikonfirmasi tetap tersimpan. Hasil yang masih diproses tidak akan ditampilkan lagi.',
                      ),
                      UiButton(
                        onPressed: blocked
                            ? null
                            : () => act(
                                'delete',
                                LedgerOperation(
                                  'DELETE',
                                  'conversations/$cid',
                                  {},
                                ),
                              ),
                        child: const Text('Konfirmasi hapus percakapan'),
                      ),
                      TextButton(
                        onPressed: busy || unknown
                            ? null
                            : () => setState(() => deleting = false),
                        child: const Text('Batal hapus percakapan'),
                      ),
                    ],
                  ),
                ] else ...[
                  if (cid != null) ...[
                    if (messages.isEmpty)
                      const UiPanel(
                        icon: Icons.forum_outlined,
                        title: 'Belum ada pesan.',
                        children: [
                          Text(
                            'Tulis transaksi di bawah, lalu kirim untuk membuat draf.',
                          ),
                        ],
                      ),
                    for (final m in messages.reversed)
                      UiSurface(
                        margin: EdgeInsets.only(
                          left: m['role'] == 'user' ? 24 : 0,
                          right: m['role'] == 'user' ? 0 : 24,
                          bottom: 12,
                        ),
                        color: m['role'] == 'user'
                            ? Theme.of(context).colorScheme.primaryContainer
                            : Theme.of(context).colorScheme.surface,
                        child: Padding(
                          padding: const EdgeInsets.all(12),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                m['role'] == 'user' ? 'Anda' : 'Asisten',
                                style: Theme.of(context).textTheme.labelMedium,
                              ),
                              const SizedBox(height: 8),
                              Text(
                                m['content'] as String,
                                style: Theme.of(
                                  context,
                                ).textTheme.bodyLarge?.copyWith(height: 1.4),
                              ),
                              if (m['role'] == 'assistant' &&
                                  m['base_financial_revision'] != null &&
                                  m['base_financial_revision'] != revision)
                                const Text(
                                  'Data keuangan telah berubah. Kirim pertanyaan lagi untuk jawaban terbaru.',
                                ),
                              if (m['state'] == 'processing')
                                const Text(
                                  'Masih diproses. Muat ulang; transaksi belum disimpan.',
                                ),
                              if (m['state'] == 'unavailable')
                                const Text(
                                  'Gunakan transaksi manual saat draft tidak tersedia.',
                                ),
                              if (m['insight'] != null)
                                insight(m['insight'] as Map<String, dynamic>),
                            ],
                          ),
                        ),
                      ),
                    if (messageCursor != null)
                      TextButton(
                        onPressed: blocked ? null : () => more('messages'),
                        child: const Text('Pesan sebelumnya'),
                      ),
                    for (final d in drafts)
                      UiSurface(
                        child: Padding(
                          padding: const EdgeInsets.all(12),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              draftOverview(d),
                              if (!const [
                                'confirmed',
                                'expired',
                              ].contains(d.status))
                                TextButton(
                                  onPressed: blocked ? null : () => form(d),
                                  child: const Text('Koreksi dan review draft'),
                                ),
                            ],
                          ),
                        ),
                      ),
                    if (draftCursor != null)
                      TextButton(
                        onPressed: blocked ? null : () => more('drafts'),
                        child: const Text('Draft berikutnya'),
                      ),
                    UiPanel(
                      children: [
                        ExpansionTile(
                          title: const Text('Ringkasan dan pengaturan'),
                          tilePadding: EdgeInsets.zero,
                          shape: const Border(),
                          collapsedShape: const Border(),
                          children: [
                            CalendarField(
                              controller: periodStart,
                              enabled: !blocked,
                              label: 'Awal periode opsional',
                              timezone: timezone,
                              optional: true,
                            ),
                            CalendarField(
                              controller: periodEnd,
                              enabled: !blocked,
                              label: 'Akhir periode opsional',
                              timezone: timezone,
                              optional: true,
                            ),
                            TextButton(
                              onPressed: blocked
                                  ? null
                                  : () => send(insight: true),
                              child: const Text('Ringkasan dari backend'),
                            ),
                            TextButton(
                              onPressed: blocked
                                  ? null
                                  : () => setState(() => deleting = true),
                              child: const Text('Hapus percakapan'),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ],
                ],
              ],
            ),
          ),
          if (editing == null && review == null && !deleting)
            SafeArea(
              top: false,
              child: Padding(
                padding: const EdgeInsets.fromLTRB(12, 8, 12, 8),
                child: composer(),
              ),
            ),
        ],
      ),
    );
  }
}
