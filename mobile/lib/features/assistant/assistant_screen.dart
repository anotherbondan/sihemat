import 'package:flutter/material.dart';
import '../ledger/ledger_repository.dart';
import 'draft.dart';
import 'voice_input.dart';

class AssistantScreen extends StatefulWidget {
  const AssistantScreen({
    super.key,
    required this.repository,
    required this.close,
    required this.manual,
  });
  final LedgerRepository repository;
  final VoidCallback close, manual;
  @override
  State<AssistantScreen> createState() => _AssistantScreenState();
}

class _AssistantScreenState extends State<AssistantScreen> {
  final scroll = ScrollController();
  int revision = 0;
  String timezone = '';
  String? cid, error, conversationCursor, messageCursor, draftCursor;
  final conversations = <Map<String, dynamic>>[];
  final messages = <Map<String, dynamic>>[];
  final drafts = <DraftView>[];
  final text = TextEditingController(), title = TextEditingController();
  final periodStart = TextEditingController(),
      periodEnd = TextEditingController();
  final fields = <String, TextEditingController>{};
  late final VoiceInputController voice;
  String? kind, essentiality;
  DraftView? editing, review;
  bool busy = false, stale = false, unknown = false, deleting = false;
  String voiceState = 'idle';
  LedgerOperation? pending;
  String? pendingKind;
  @override
  void initState() {
    super.initState();
    voice = VoiceInputController(
      onTranscript: (value) {
        if (mounted) setState(() => text.text = value);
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
    for (final c in [text, title, periodStart, periodEnd, ...fields.values]) {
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
      Map<String, dynamic>? history, proposals;
      if (cid != null) {
        history = await widget.repository.read('conversations/$cid/messages');
        proposals = await widget.repository.read(
          'transaction-drafts?conversation_id=$cid',
        );
      }
      if (!mounted) return;
      final rev = profile['financial_revision'];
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
        conversations
          ..clear()
          ..addAll((list['conversations'] as List).cast());
        conversationCursor = list['next_cursor'] as String?;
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
      final path = type == 'conversations'
          ? 'conversations?cursor=$conversationCursor'
          : type == 'messages'
          ? 'conversations/$cid/messages?cursor=$messageCursor'
          : 'transaction-drafts?conversation_id=$cid&cursor=$draftCursor';
      final out = await widget.repository.read(path);
      if (!mounted) return;
      if (out['financial_revision'] != revision) {
        throw LedgerFailure.stale;
      }
      setState(() {
        if (type == 'conversations') {
          conversations.addAll((out['conversations'] as List).cast());
          conversationCursor = out['next_cursor'] as String?;
        } else if (type == 'messages') {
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
    pending = op;
    pendingKind = type;
    setState(() {
      busy = true;
      error = null;
    });
    try {
      final out = await widget.repository.save(op);
      if (!mounted) return;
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
          cid = (out['conversation'] as Map<String, dynamic>)['id'] as String;
        }
        if (type == 'delete') {
          cid = null;
          messages.clear();
          drafts.clear();
        }
        if (type == 'send') {
          text.clear();
        }
        await _load();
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
  }

  void create() {
    act(
      'create',
      LedgerOperation('POST', 'conversations', {
        'expected_revision': revision,
        'title': title.text.trim().isEmpty ? 'Percakapan' : title.text.trim(),
      }),
    );
  }

  void send({bool insight = false}) {
    if (cid == null || (!insight && text.text.trim().isEmpty)) return;
    act(
      'send',
      LedgerOperation('POST', 'conversations/$cid/messages', {
        'expected_revision': revision,
        'text': text.text.trim().isEmpty
            ? 'Ringkasan periode dari backend.'
            : text.text,
        'input_kind': 'text',
        'intent': insight ? 'insight' : 'transaction',
        if (insight && periodStart.text.isNotEmpty)
          'period_start': periodStart.text,
        if (insight && periodEnd.text.isNotEmpty) 'period_end': periodEnd.text,
      }),
    );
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

  Widget field(String key, String label) => TextField(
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
  bool get blocked => busy || stale || unknown;
  @override
  Widget build(BuildContext context) => ListView(
    controller: scroll,
    padding: const EdgeInsets.all(24),
    children: [
      const Text('Asisten', style: TextStyle(fontSize: 24)),
      const Text(
        'Mode fake lokal: contoh sintetis terbatas. Draft belum menjadi transaksi. Periksa semua usulan.',
      ),
      Text('Zona waktu: $timezone / revisi $revision'),
      if (busy) const LinearProgressIndicator(),
      if (error != null) Text(error!),
      if (unknown)
        FilledButton(
          onPressed: busy ? null : () => act(pendingKind!, pending!),
          child: const Text('Coba operasi yang sama'),
        ),
      TextButton(
        onPressed: busy || unknown ? null : widget.close,
        child: const Text('Kembali ke beranda'),
      ),
      TextButton(
        onPressed: busy || unknown ? null : widget.manual,
        child: const Text('Gunakan transaksi manual'),
      ),
      if (!unknown)
        OutlinedButton(
          onPressed: busy ? null : _load,
          child: const Text('Muat ulang asisten'),
        ),
      if (editing != null) ...[
        const Text('Koreksi draft'),
        summary(editing!),
        DropdownButton<String>(
          value: kind,
          hint: const Text('Pilih arah transaksi'),
          items: const [
            DropdownMenuItem(value: 'income', child: Text('Pemasukan')),
            DropdownMenuItem(value: 'expense', child: Text('Pengeluaran')),
          ],
          onChanged: blocked ? null : (v) => setState(() => kind = v),
        ),
        field('amount', 'Nominal draft IDR (500000.00)'),
        field('occurred_on', 'Tanggal draft YYYY-MM-DD'),
        field('occurred_at', 'Waktu efektif draft ISO dengan offset'),
        field('description', 'Uraian draft'),
        field('category', 'Kategori draft opsional'),
        field('income_source', 'Sumber pemasukan draft opsional'),
        DropdownButton<String>(
          value: essentiality,
          hint: const Text('Penandaan belum ditentukan'),
          items: const [
            DropdownMenuItem(value: 'mandatory', child: Text('Wajib')),
            DropdownMenuItem(value: 'flexible', child: Text('Fleksibel')),
            DropdownMenuItem(
              value: 'unspecified',
              child: Text('Tidak ditentukan'),
            ),
          ],
          onChanged: blocked ? null : (v) => setState(() => essentiality = v),
        ),
        TextButton(
          onPressed: blocked ? null : () => setState(() => essentiality = null),
          child: const Text('Kosongkan penandaan'),
        ),
        FilledButton(
          onPressed: blocked ? null : prepareReview,
          child: const Text('Tinjau koreksi draft'),
        ),
        TextButton(
          onPressed: busy || unknown
              ? null
              : () => setState(() => editing = null),
          child: const Text('Batal koreksi draft'),
        ),
      ] else if (review != null) ...[
        const Text('Review transaksi sebelum konfirmasi'),
        summary(review!),
        const Text(
          'Konfirmasi berikut membuat satu transaksi dan menjadikan kategori/sumber/penandaan yang terlihat sebagai data terkonfirmasi.',
        ),
        FilledButton(
          onPressed: blocked || review!.status != 'needs_confirmation'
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
      ] else if (deleting) ...[
        const Text(
          'Hapus seluruh pesan dan draft percakapan ini? Transaksi yang sudah dikonfirmasi tetap tersimpan. Hasil yang masih diproses tidak akan ditampilkan lagi.',
        ),
        FilledButton(
          onPressed: blocked
              ? null
              : () => act(
                  'delete',
                  LedgerOperation('DELETE', 'conversations/$cid', {}),
                ),
          child: const Text('Konfirmasi hapus percakapan'),
        ),
        TextButton(
          onPressed: busy || unknown
              ? null
              : () => setState(() => deleting = false),
          child: const Text('Batal hapus percakapan'),
        ),
      ] else ...[
        TextField(
          controller: title,
          enabled: !blocked,
          decoration: const InputDecoration(
            labelText: 'Judul percakapan baru (opsional)',
          ),
        ),
        FilledButton(
          onPressed: blocked ? null : create,
          child: const Text('Percakapan baru'),
        ),
        for (final c in conversations)
          ListTile(
            title: Text(c['title'] as String),
            subtitle: Text(c['created_at'] as String),
            selected: c['id'] == cid,
            onTap: blocked
                ? null
                : () {
                    cid = c['id'] as String;
                    _load();
                  },
          ),
        if (conversationCursor != null)
          TextButton(
            onPressed: blocked ? null : () => more('conversations'),
            child: const Text('Percakapan berikutnya'),
          ),
        if (cid != null) ...[
          if (messages.isEmpty) const Text('Belum ada pesan.'),
          for (final m in messages.reversed)
            Card(
              child: Padding(
                padding: const EdgeInsets.all(12),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(m['role'] == 'user' ? 'Anda' : 'Asisten'),
                    Text(m['content'] as String),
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
            Card(
              child: Padding(
                padding: const EdgeInsets.all(12),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    summary(d),
                    if (!const ['confirmed', 'expired'].contains(d.status))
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
          TextField(
            controller: text,
            enabled: !blocked,
            minLines: 2,
            maxLines: 6,
            maxLength: 4000,
            decoration: const InputDecoration(labelText: 'Teks transaksi'),
          ),
          Text(
            voiceState == 'listening'
                ? 'Mendengarkan... tekan Berhenti setelah selesai.'
                : 'Voice input hanya membuat transcript; Kirim tetap harus ditekan manual.',
          ),
          OutlinedButton.icon(
            onPressed: blocked
                ? null
                : voiceState == 'listening'
                ? voice.stop
                : voice.start,
            icon: Icon(voiceState == 'listening' ? Icons.stop : Icons.mic_none),
            label: Text(
              voiceState == 'listening' ? 'Berhenti merekam' : 'Gunakan suara',
            ),
          ),
          FilledButton(
            onPressed: blocked ? null : send,
            child: const Text('Kirim teks untuk draft'),
          ),
          TextField(
            controller: periodStart,
            enabled: !blocked,
            decoration: const InputDecoration(
              labelText: 'Awal periode opsional YYYY-MM-DD',
            ),
          ),
          TextField(
            controller: periodEnd,
            enabled: !blocked,
            decoration: const InputDecoration(
              labelText: 'Akhir periode opsional YYYY-MM-DD',
            ),
          ),
          TextButton(
            onPressed: blocked ? null : () => send(insight: true),
            child: const Text('Ringkasan dari backend'),
          ),
          TextButton(
            onPressed: blocked ? null : () => setState(() => deleting = true),
            child: const Text('Hapus percakapan'),
          ),
        ],
      ],
    ],
  );
}
