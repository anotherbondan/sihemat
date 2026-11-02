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
          voiceTranscript = false;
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
        'input_kind': voiceTranscript ? 'voice_transcript' : 'text',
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

  String compactIdr(String amount) => formatIdr(amount).replaceAll(',00', '');

  String draftStatus(String status) =>
      const {
        'needs_confirmation': 'DRAFT · belum tersimpan',
        'needs_clarification': 'DRAFT · perlu dilengkapi',
        'confirmed': 'TRANSAKSI · tersimpan',
        'stale': 'DRAFT · acuan berubah',
        'expired': 'DRAFT · kedaluwarsa',
      }[status] ??
      'DRAFT';

  Widget draftCard(DraftView draft, {bool reviewMode = false}) {
    final item = draft.item;
    final kindLabel = item['kind'] == 'income' ? 'Pemasukan' : 'Pengeluaran';
    final status = draft.status;
    final canConfirm = status == 'needs_confirmation';
    return Container(
      margin: const EdgeInsets.only(top: 14),
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 14),
      decoration: BoxDecoration(
        color: const Color(0xFFFBF7F1),
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: const Color(0xFF6E1D2D), width: 1.5),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  draftStatus(status),
                  style: const TextStyle(
                    color: Color(0xFF765E5B),
                    fontSize: 12,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 10,
                  vertical: 5,
                ),
                decoration: BoxDecoration(
                  color: item['kind'] == 'income'
                      ? const Color(0xFFDDEFE6)
                      : const Color(0xFFFFDAD8),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Text(
                  kindLabel,
                  style: TextStyle(
                    color: item['kind'] == 'income'
                        ? const Color(0xFF216B54)
                        : const Color(0xFFC52B1D),
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Text(
            item['amount'] == null
                ? 'Nominal belum diketahui'
                : compactIdr(item['amount'] as String),
            style: const TextStyle(
              color: Color(0xFF241318),
              fontSize: 30,
              fontWeight: FontWeight.w800,
              letterSpacing: -0.5,
            ),
          ),
          const SizedBox(height: 10),
          Text('Kategori: ${item['category'] ?? 'Belum ditentukan'}'),
          Text('Tanggal: ${item['occurred_on'] ?? 'Belum diketahui'}'),
          Text(
            'Waktu: ${draft.data['occurred_at'] ?? 'Belum ditentukan'} ${draft.data['timezone'] ?? ''}',
          ),
          Text('Catatan: ${item['description'] ?? 'Belum ada uraian'}'),
          const SizedBox(height: 12),
          Wrap(
            spacing: 8,
            children: [
              _chip(
                'Wajib',
                item['essentiality'] == 'mandatory',
                () => form(draft),
              ),
              _chip(
                'Fleksibel',
                item['essentiality'] == 'flexible',
                () => form(draft),
              ),
            ],
          ),
          if ((draft.data['issues'] as List).isNotEmpty)
            const Padding(
              padding: EdgeInsets.only(top: 10),
              child: Text(
                'Beberapa bagian perlu dilengkapi sebelum konfirmasi.',
                style: TextStyle(color: Color(0xFFC52B1D)),
              ),
            ),
          const SizedBox(height: 12),
          Row(
            children: [
              Expanded(
                child: OutlinedButton(
                  onPressed: blocked ? null : () => form(draft),
                  style: OutlinedButton.styleFrom(
                    foregroundColor: const Color(0xFF6E1D2D),
                    minimumSize: const Size.fromHeight(50),
                    side: const BorderSide(color: Color(0xFF6E1D2D)),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(14),
                    ),
                  ),
                  child: const Text('Koreksi dan review draft'),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: FilledButton(
                  onPressed: blocked || !canConfirm
                      ? null
                      : !reviewMode
                      ? () => form(draft)
                      : () => act(
                          'confirm',
                          LedgerOperation(
                            'POST',
                            'transaction-drafts/${draft.id}/confirm',
                            {
                              'expected_revision': revision,
                              'expected_draft_version': draft.version,
                            },
                          ),
                        ),
                  style: FilledButton.styleFrom(
                    backgroundColor: const Color(0xFF6E1D2D),
                    minimumSize: const Size.fromHeight(50),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(14),
                    ),
                  ),
                  child: Text(
                    reviewMode
                        ? 'Konfirmasi transaksi'
                        : 'Tinjau sebelum konfirmasi',
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _chip(String label, bool selected, VoidCallback onTap) => ActionChip(
    label: Text(label),
    onPressed: blocked ? null : onTap,
    side: BorderSide(
      color: selected ? const Color(0xFF6E1D2D) : const Color(0xFFDCCFC0),
    ),
    backgroundColor: selected
        ? const Color(0xFFF1D9D4)
        : const Color(0xFFFBF7F1),
    labelStyle: TextStyle(
      color: const Color(0xFF6E1D2D),
      fontWeight: selected ? FontWeight.w700 : FontWeight.w400,
    ),
  );

  Widget _messageBubble(Map<String, dynamic> message) {
    final user = message['role'] == 'user';
    return Align(
      alignment: user ? Alignment.centerRight : Alignment.centerLeft,
      child: Container(
        constraints: const BoxConstraints(maxWidth: 360),
        margin: const EdgeInsets.only(top: 10),
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
        decoration: BoxDecoration(
          color: user ? const Color(0xFF6E1D2D) : const Color(0xFFFBF7F1),
          borderRadius: BorderRadius.only(
            topLeft: const Radius.circular(16),
            topRight: const Radius.circular(16),
            bottomLeft: Radius.circular(user ? 16 : 4),
            bottomRight: Radius.circular(user ? 4 : 16),
          ),
          border: user ? null : Border.all(color: const Color(0xFFDCCFC0)),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              message['content'] as String? ?? '',
              style: TextStyle(
                color: user ? const Color(0xFFFFFBF7) : const Color(0xFF241318),
                fontSize: 16,
                height: 1.35,
              ),
            ),
            if (message['state'] == 'processing')
              const Text(
                'Masih diproses. Muat ulang; transaksi belum disimpan.',
              ),
            if (message['state'] == 'unavailable')
              const Text('Gunakan transaksi manual saat draft tidak tersedia.'),
            if (message['insight'] is Map<String, dynamic>)
              insight(message['insight'] as Map<String, dynamic>),
          ],
        ),
      ),
    );
  }

  Widget _editDraftPanel() => Container(
    margin: const EdgeInsets.only(top: 18),
    padding: const EdgeInsets.all(16),
    decoration: BoxDecoration(
      color: const Color(0xFFFBF7F1),
      borderRadius: BorderRadius.circular(18),
      border: Border.all(color: const Color(0xFF6E1D2D)),
    ),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const Text(
          'Koreksi draft',
          style: TextStyle(fontSize: 20, fontWeight: FontWeight.w800),
        ),
        const SizedBox(height: 12),
        DropdownButton<String>(
          value: kind,
          hint: const Text('Pilih arah transaksi'),
          items: const [
            DropdownMenuItem(value: 'income', child: Text('Pemasukan')),
            DropdownMenuItem(value: 'expense', child: Text('Pengeluaran')),
          ],
          onChanged: blocked ? null : (value) => setState(() => kind = value),
        ),
        field('amount', 'Nominal draft IDR'),
        field('occurred_on', 'Tanggal draft YYYY-MM-DD'),
        field('occurred_at', 'Waktu efektif ISO dengan offset'),
        field('description', 'Uraian draft'),
        field('category', 'Kategori draft opsional'),
        field('income_source', 'Sumber pemasukan opsional'),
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
          onChanged: blocked
              ? null
              : (value) => setState(() => essentiality = value),
        ),
        const SizedBox(height: 10),
        FilledButton(
          onPressed: blocked ? null : prepareReview,
          style: FilledButton.styleFrom(
            backgroundColor: const Color(0xFF6E1D2D),
          ),
          child: const Text('Tinjau koreksi draft'),
        ),
        TextButton(
          onPressed: blocked ? null : () => setState(() => editing = null),
          child: const Text('Batal koreksi draft'),
        ),
      ],
    ),
  );
  bool get blocked => busy || stale || unknown;
  Widget _assistantDesign(BuildContext context) => Scaffold(
    backgroundColor: const Color(0xFFEFE6DA),
    body: SafeArea(
      child: deleting || editing != null || review != null
          ? _legacyBuild(context)
          : ListView(
              controller: scroll,
              padding: const EdgeInsets.fromLTRB(24, 22, 24, 24),
              children: [
                Row(
                  children: [
                    const Expanded(
                      child: Text(
                        'Asisten',
                        style: TextStyle(
                          color: Color(0xFF241318),
                          fontSize: 26,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                    ),
                    OutlinedButton(
                      onPressed: blocked ? null : create,
                      style: OutlinedButton.styleFrom(
                        foregroundColor: const Color(0xFF6E1D2D),
                        padding: const EdgeInsets.symmetric(
                          horizontal: 16,
                          vertical: 14,
                        ),
                        side: const BorderSide(color: Color(0xFF6E1D2D)),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(16),
                        ),
                      ),
                      child: const Text('Percakapan baru'),
                    ),
                  ],
                ),
                const SizedBox(height: 4),
                Text(
                  'AI hanya membuat draft. Anda yang mengonfirmasi.',
                  style: TextStyle(
                    color: const Color(0xFF765E5B),
                    fontSize: 14,
                  ),
                ),
                if (busy)
                  const Padding(
                    padding: EdgeInsets.only(top: 12),
                    child: LinearProgressIndicator(minHeight: 2),
                  ),
                if (error != null)
                  Padding(
                    padding: const EdgeInsets.only(top: 12),
                    child: Text(
                      error!,
                      style: const TextStyle(color: Color(0xFFC52B1D)),
                    ),
                  ),
                if (unknown)
                  Padding(
                    padding: const EdgeInsets.only(top: 12),
                    child: FilledButton(
                      onPressed: busy
                          ? null
                          : () => act(pendingKind!, pending!),
                      child: const Text('Coba operasi yang sama'),
                    ),
                  ),
                if (cid == null && conversations.isEmpty)
                  Padding(
                    padding: const EdgeInsets.only(top: 28),
                    child: Text(
                      'Mulai percakapan untuk mencatat transaksi dengan teks atau suara.',
                      style: Theme.of(context).textTheme.bodyLarge,
                    ),
                  ),
                for (final conversation in conversations)
                  ListTile(
                    contentPadding: EdgeInsets.zero,
                    title: Text(conversation['title'] as String),
                    subtitle: Text(conversation['created_at'] as String),
                    selected: conversation['id'] == cid,
                    onTap: blocked
                        ? null
                        : () {
                            cid = conversation['id'] as String;
                            _load();
                          },
                  ),
                if (editing != null) _editDraftPanel(),
                if (cid != null && editing == null) ...[
                  for (final message in messages.reversed)
                    _messageBubble(message),
                  if (review != null)
                    draftCard(review!, reviewMode: true)
                  else
                    for (final draft in drafts) draftCard(draft),
                  if (messageCursor != null)
                    TextButton(
                      onPressed: blocked ? null : () => more('messages'),
                      child: const Text('Pesan sebelumnya'),
                    ),
                  if (draftCursor != null)
                    TextButton(
                      onPressed: blocked ? null : () => more('drafts'),
                      child: const Text('Draft berikutnya'),
                    ),
                  const SizedBox(height: 18),
                  TextField(
                    controller: text,
                    enabled: !blocked,
                    minLines: 1,
                    maxLines: 4,
                    maxLength: 4000,
                    decoration: InputDecoration(
                      labelText: 'Teks transaksi',
                      hintText: 'Ketik atau ucapkan transaksi…',
                      filled: true,
                      fillColor: const Color(0xFFFBF7F1),
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(14),
                        borderSide: const BorderSide(color: Color(0xFFDCCFC0)),
                      ),
                      enabledBorder: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(14),
                        borderSide: const BorderSide(color: Color(0xFFDCCFC0)),
                      ),
                    ),
                  ),
                  Text(
                    voiceState == 'listening'
                        ? 'Merekam $voiceSeconds / 55 detik'
                        : voiceState == 'processing'
                        ? 'Memproses suara...'
                        : 'Transcript dapat diedit sebelum Kirim.',
                  ),
                  const Text(
                    'Layanan suara perangkat dapat memproses audio secara remote. Gunakan teks jika tidak setuju.',
                  ),
                  Row(
                    children: [
                      Expanded(
                        child: OutlinedButton.icon(
                          onPressed: blocked || voiceState == 'processing'
                              ? null
                              : voiceState == 'listening'
                              ? voice.stop
                              : voice.start,
                          icon: Icon(
                            voiceState == 'listening'
                                ? Icons.stop_circle_outlined
                                : Icons.mic_none,
                          ),
                          label: Text(
                            voiceState == 'listening' ? 'Berhenti' : 'Suara',
                          ),
                          style: OutlinedButton.styleFrom(
                            foregroundColor: const Color(0xFF6E1D2D),
                            minimumSize: const Size.fromHeight(50),
                            side: const BorderSide(color: Color(0xFF6E1D2D)),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(14),
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        flex: 2,
                        child: FilledButton(
                          onPressed:
                              blocked ||
                                  voiceState == 'listening' ||
                                  voiceState == 'processing'
                              ? null
                              : send,
                          style: FilledButton.styleFrom(
                            backgroundColor: const Color(0xFF6E1D2D),
                            minimumSize: const Size.fromHeight(50),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(14),
                            ),
                          ),
                          child: const Text('Kirim teks untuk draft'),
                        ),
                      ),
                    ],
                  ),
                  Center(
                    child: TextButton(
                      onPressed: blocked ? null : widget.manual,
                      child: const Text('Gunakan transaksi manual'),
                    ),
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
                    onPressed: blocked
                        ? null
                        : () => setState(() => deleting = true),
                    child: const Text('Hapus percakapan'),
                  ),
                ],
                if (conversationCursor != null)
                  TextButton(
                    onPressed: blocked ? null : () => more('conversations'),
                    child: const Text('Percakapan berikutnya'),
                  ),
                if (!unknown)
                  TextButton(
                    onPressed: busy ? null : _load,
                    child: const Text('Muat ulang asisten'),
                  ),
                if (cid == null && conversations.isNotEmpty)
                  OutlinedButton(
                    onPressed: blocked ? null : create,
                    child: const Text('Buat percakapan baru'),
                  ),
              ],
            ),
    ),
    bottomNavigationBar: NavigationBar(
      selectedIndex: 4,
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
        switch (index) {
          case 0:
            widget.close();
          case 1:
            widget.manual();
          case 2:
            Navigator.of(
              context,
            ).pushNamed('/planning', arguments: {'initialProjection': false});
          case 3:
            Navigator.of(
              context,
            ).pushNamed('/planning', arguments: {'initialProjection': true});
        }
      },
    ),
  );

  @override
  Widget build(BuildContext context) => _assistantDesign(context);

  Widget _legacyBuild(BuildContext context) => ListView(
    controller: scroll,
    padding: const EdgeInsets.fromLTRB(24, 24, 24, 120),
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
            onPressed:
                blocked ||
                    voiceState == 'listening' ||
                    voiceState == 'processing'
                ? null
                : send,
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
