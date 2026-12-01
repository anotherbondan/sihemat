import '../../ui/text_field.dart';
import '../../ui/calendar_field.dart';
import '../ledger/transaction_time_field.dart';
import 'package:flutter/material.dart';
import '../ledger/ledger_repository.dart';
import 'draft.dart';
import '../ledger/transaction_review.dart';
import '../ledger/display_time.dart';
import 'assistant_reply.dart';
import 'structured_reply.dart';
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
  final messageAnchors = <String, GlobalKey>{};
  int scrollGeneration = 0;
  List<DraftView> get visibleDrafts => drafts
      .where((d) => !const ['confirmed', 'expired'].contains(d.status))
      .toList();

  void focusMessage(String id, {double? screenY}) {
    final generation = ++scrollGeneration;
    final conversation = cid;
    WidgetsBinding.instance.addPostFrameCallback((_) async {
      for (
        var attempt = 0;
        attempt < (messages.length + drafts.length) * 4 + 16;
        attempt++
      ) {
        if (!mounted ||
            generation != scrollGeneration ||
            conversation != cid ||
            !scroll.hasClients ||
            editing != null ||
            review != null ||
            deleting) {
          return;
        }
        final target = messageAnchors[id]?.currentContext;
        if (target != null && target.mounted) {
          if (screenY == null) {
            await Scrollable.ensureVisible(target, alignment: 0);
          } else {
            final box = target.findRenderObject() as RenderBox;
            final delta = box.localToGlobal(Offset.zero).dy - screenY;
            scroll.jumpTo(
              (scroll.offset + delta).clamp(
                0.0,
                scroll.position.maxScrollExtent,
              ),
            );
          }
          return;
        }
        final next = attempt == 0
            ? scroll.position.maxScrollExtent
            : (scroll.offset - scroll.position.viewportDimension * .8).clamp(
                0.0,
                scroll.position.maxScrollExtent,
              );
        scroll.jumpTo(next);
        await WidgetsBinding.instance.endOfFrame;
      }
    });
  }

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
    scrollGeneration++;
    scroll.dispose();
    super.dispose();
  }

  Future<String?> _latestConversation(int rev) async {
    final list = await widget.repository.read('conversations?latest_only=true');
    if (!mounted) throw LedgerFailure.changed;
    if (list['financial_revision'] != rev) throw LedgerFailure.stale;
    final conversations = <Map<String, dynamic>>[
      ...(list['conversations'] as List).cast<Map<String, dynamic>>(),
    ];
    // Older backends ignore the new query option. Only trust the explicit marker.
    if (list['selection_order'] != 'created_at_desc') {
      var cursor = list['next_cursor'] as String?;
      while (cursor != null) {
        final page = await widget.repository.read(
          'conversations?cursor=$cursor',
        );
        if (!mounted) throw LedgerFailure.changed;
        if (page['financial_revision'] != rev) throw LedgerFailure.stale;
        conversations.addAll(
          (page['conversations'] as List).cast<Map<String, dynamic>>(),
        );
        cursor = page['next_cursor'] as String?;
      }
      conversations.sort((a, b) {
        final order = DateTime.parse(
          b['created_at'] as String,
        ).compareTo(DateTime.parse(a['created_at'] as String));
        return order != 0
            ? order
            : (a['id'] as String).compareTo(b['id'] as String);
      });
    }
    return conversations.firstOrNull?['id'] as String?;
  }

  Future<List<Map<String, dynamic>>> _conversationHistory(String id) =>
      Future.wait([
        widget.repository.read('conversations/$id/messages'),
        widget.repository.read('transaction-drafts?conversation_id=$id'),
      ]);

  Future<void> _load() async {
    if (unknown) return;
    scrollGeneration++;
    final priorAnswer = messages
        .where((m) => m['role'] == 'assistant')
        .firstOrNull?['id'];
    setState(() {
      busy = true;
      error = null;
    });
    try {
      final profile = await widget.repository.read('onboarding');
      if (!mounted) return;
      final rev = profile['financial_revision'] as int;
      var selected = cid ?? await _latestConversation(rev);
      Map<String, dynamic>? history, proposals;
      if (selected != null) {
        var values = <Map<String, dynamic>>[];
        try {
          values = await _conversationHistory(selected);
        } on LedgerFailure catch (failure) {
          // An active conversation may have been deleted from another session.
          if (failure != LedgerFailure.notFound) rethrow;
          selected = await _latestConversation(rev);
          if (selected != null) values = await _conversationHistory(selected);
        }
        if (values.isNotEmpty) {
          history = values[0];
          proposals = values[1];
        }
      }
      if (!mounted) return;
      if ([
        if (history != null) history,
        if (proposals != null) proposals,
      ].any((v) => v['financial_revision'] != rev)) {
        throw LedgerFailure.stale;
      }
      setState(() {
        revision = rev;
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
      final latest =
          messages.where((m) => m['role'] == 'assistant').firstOrNull?['id']
              as String?;
      if (latest != null && latest != priorAnswer) focusMessage(latest);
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
    String? anchorId;
    double? anchorY;
    for (final entry in messageAnchors.entries) {
      final box = entry.value.currentContext?.findRenderObject();
      if (box is RenderBox && box.attached) {
        final y = box.localToGlobal(Offset.zero).dy;
        if (y >= 0 && (anchorY == null || y < anchorY)) {
          anchorId = entry.key;
          anchorY = y;
        }
      }
    }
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
      if (anchorId != null) focusMessage(anchorId, screenY: anchorY);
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
          WidgetsBinding.instance.addPostFrameCallback((_) {
            if (mounted && scroll.hasClients) scroll.jumpTo(0);
          });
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
        if (type == 'confirm' && mounted) {
          final latest =
              messages.where((m) => m['role'] == 'assistant').firstOrNull?['id']
                  as String?;
          if (latest != null) focusMessage(latest);
          ScaffoldMessenger.maybeOf(context)?.showSnackBar(
            const SnackBar(content: Text('Transaksi tersimpan.')),
          );
        }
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
      scrollGeneration++;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted && scroll.hasClients) scroll.jumpTo(0);
      });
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
    final amountInput = optional('amount');
    final amount = amountInput == null ? null : positiveIdrInput(amountInput);
    if (amountInput != null && amount == null) {
      setState(
        () => error = 'Isi nominal positif, misalnya 25.000 atau 25.000,50.',
      );
      if (scroll.hasClients) scroll.jumpTo(0);
      return;
    }
    final item = <String, dynamic>{
      'kind': kind,
      'amount': amount,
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
          borderRadius: BorderRadius.circular(20),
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

  Widget _historyHeader(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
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
                  color: Theme.of(context).colorScheme.primaryContainer,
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
                style: Theme.of(
                  context,
                ).textTheme.titleLarge?.copyWith(fontWeight: FontWeight.w600),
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
                        : () => text.text = 'Terima uang saku 500 ribu',
                  ),
                ],
              ),
            ],
          ),
        ),
      if (editing == null && review == null)
        Text(
          'AI dapat keliru. Periksa draf sebelum konfirmasi.',
          style: Theme.of(context).textTheme.bodySmall,
        ),
      const SizedBox(height: 8),
      if (busy) const UiSkeleton(),
      if (error != null)
        Text(
          error!,
          style: TextStyle(color: Theme.of(context).colorScheme.error),
        ),
      if (unknown)
        UiButton(
          onPressed: busy ? null : () => act(pendingKind!, pending!),
          child: const Text('Coba operasi yang sama'),
        ),
      if (editing == null && review == null)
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
            const Text(
              'Perbaiki detail, lalu tinjau kembali sebelum menyimpan.',
            ),
            DropdownButton<String>(
              isExpanded: true,
              value: kind,
              hint: const Text('Pilih arah transaksi'),
              items: const [
                DropdownMenuItem(value: 'income', child: Text('Pemasukan')),
                DropdownMenuItem(value: 'expense', child: Text('Pengeluaran')),
              ],
              onChanged: blocked ? null : (v) => setState(() => kind = v),
            ),
            UiTextField(
              controller: fields['amount'],
              enabled: !blocked,
              keyboardType: const TextInputType.numberWithOptions(
                decimal: true,
              ),
              decoration: const InputDecoration(
                labelText: 'Nominal (Rp)',
                hintText: '25.000',
              ),
            ),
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
            field('description', 'Catatan'),
            field('category', 'Kategori'),
            field('income_source', 'Sumber pemasukan draft opsional'),
            DropdownButton<String>(
              isExpanded: true,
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
              child: const Text('Tinjau kembali'),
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
        Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              'Periksa transaksi',
              style: Theme.of(context).textTheme.titleLarge,
            ),
            const SizedBox(height: 20),
            TransactionReview(
              amount: review!.item['amount'] as String?,
              kind: review!.item['kind'] as String?,
              description: review!.item['description'] as String,
              occurredAt: review!.data['occurred_at'] as String?,
              occurredOn: review!.item['occurred_on'] as String?,
              timezone: review!.data['timezone'] as String,
              category: review!.item['category'] as String?,
              origin: 'Draft dari Asisten',
              essentiality: review!.item['essentiality'] as String?,
              incomeSource: review!.item['income_source'] as String?,
              edit: busy || unknown ? null : () => form(review!),
              notice: review!.status != 'needs_confirmation'
                  ? 'Detail belum lengkap atau acuan berubah. Koreksi dan tinjau kembali sebelum menyimpan.'
                  : null,
              original:
                  messages
                          .where((m) => m['id'] == review!.data['message_id'])
                          .firstOrNull?['content']
                      as String?,
              originalLabel: 'Pesan Asisten',
              additional: [
                const Text('Keterkaitan jadwal: tidak ada.'),
                if ((review!.item['inferred_fields'] as List).isNotEmpty)
                  Text(
                    'Usulan Asisten: ${(review!.item['inferred_fields'] as List).map((v) => const {'kind': 'jenis', 'amount': 'nominal', 'occurred_on': 'tanggal', 'category': 'kategori', 'income_source': 'sumber', 'essentiality': 'penandaan'}[v] ?? v).join(', ')}',
                  ),
                if (review!.data['time_source'] == 'date_proposal')
                  const Text(
                    'Waktu adalah usulan dari tanggal. Periksa sebelum konfirmasi.',
                  ),
                Text(
                  'Acuan: ${formatLedgerTime(review!.data['reference_at'] as String?, timezone, time: true)}',
                ),
                Text(
                  'Berlaku sampai: ${formatLedgerTime(review!.data['expires_at'] as String?, timezone, time: true)}',
                ),
              ],
            ),
            UiButton(
              onPressed:
                  blocked ||
                      review!.status != 'needs_confirmation' ||
                      review!.data['reviewed'] != true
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
              child: Text(busy ? 'Menyimpan…' : 'Konfirmasi simpan'),
            ),
            TextButton(
              onPressed: busy || unknown
                  ? null
                  : () => setState(() => review = null),
              child: const Text('Batal'),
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
          ],
        ),
      ],
    ],
  );

  Widget _historyMessage(BuildContext context, Map<String, dynamic> m) {
    final metadata = m['provider_metadata'];
    final structured =
        m['role'] == 'assistant' && m['state'] == 'ready' && metadata is Map
        ? StructuredReply.tryParse(metadata['presentation'])
        : null;
    final user = m['role'] == 'user';
    final messageColor = user
        ? Theme.of(context).colorScheme.onPrimary
        : Theme.of(context).colorScheme.onSurface;
    final content = Padding(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              if (!user) ...[
                Icon(
                  Icons.auto_awesome_rounded,
                  size: 16,
                  color: Theme.of(context).colorScheme.primary,
                ),
                const SizedBox(width: 8),
              ],
              Text(
                user ? 'Anda' : 'Asisten',
                style: Theme.of(context).textTheme.labelMedium?.copyWith(
                  color: messageColor,
                  fontWeight: FontWeight.w600,
                ),
              ),
              if (!user) ...[
                const SizedBox(width: 6),
                Text(
                  'AI',
                  style: Theme.of(context).textTheme.labelSmall?.copyWith(
                    color: Theme.of(context).colorScheme.primary,
                  ),
                ),
              ],
            ],
          ),
          const SizedBox(height: 8),
          if (m['role'] == 'assistant' &&
              m['base_financial_revision'] != null &&
              m['base_financial_revision'] != revision)
            const Padding(
              padding: EdgeInsets.only(bottom: 12),
              child: Text(
                'Data keuangan telah berubah. Kirim pertanyaan lagi untuk jawaban terbaru.',
              ),
            ),
          if (structured != null)
            StructuredAssistantReply(
              reply: structured,
              messageId: m['id'] as String,
            )
          else if (m['role'] == 'assistant')
            AssistantReply(text: m['content'] as String)
          else
            Text(
              m['content'] as String,
              style: Theme.of(
                context,
              ).textTheme.bodyLarge?.copyWith(height: 1.5, color: messageColor),
            ),
          if (m['state'] == 'processing')
            const Text('Masih diproses. Muat ulang; transaksi belum disimpan.'),
          if (m['state'] == 'unavailable')
            const Text('Gunakan transaksi manual saat draft tidak tersedia.'),
          if (m['insight'] != null && structured == null)
            insight(m['insight'] as Map<String, dynamic>),
        ],
      ),
    );
    if (structured != null) {
      return UiSurface(
        margin: const EdgeInsets.only(bottom: 16),
        child: content,
      );
    }
    return UiSurface(
      margin: EdgeInsets.only(
        left: m['role'] == 'user' ? 24 : 0,
        right: m['role'] == 'user' ? 0 : 24,
        bottom: 12,
      ),
      color: m['role'] == 'user'
          ? Theme.of(context).colorScheme.primary
          : Theme.of(context).colorScheme.surface,
      child: content,
    );
  }

  Widget _historyDraft(BuildContext context, DraftView d) => UiSurface(
    child: Padding(
      padding: const EdgeInsets.all(12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          draftOverview(d),
          if (!const ['confirmed', 'expired'].contains(d.status))
            TextButton(
              onPressed: blocked ? null : () => form(d),
              child: const Text('Koreksi dan review draft'),
            ),
        ],
      ),
    ),
  );

  Widget _historyFooter(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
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
          ),
        ],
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
    final activeDrafts = visibleDrafts;
    final historyVisible =
        editing == null && review == null && !deleting && cid != null;
    return Material(
      type: MaterialType.transparency,
      child: Column(
        children: [
          Expanded(
            child: ListView.builder(
              controller: scroll,
              padding: const EdgeInsets.all(24),
              itemCount: historyVisible
                  ? messages.length + activeDrafts.length + 3
                  : 1,
              findChildIndexCallback: (key) {
                if (!historyVisible || key is! ValueKey<String>) return null;
                final messageIndex = messages.indexWhere(
                  (m) => 'message-${m['id']}' == key.value,
                );
                if (messageIndex >= 0) return messages.length - messageIndex;
                final draftIndex = activeDrafts.indexWhere(
                  (d) => 'draft-${d.id}' == key.value,
                );
                return draftIndex < 0 ? null : messages.length + 2 + draftIndex;
              },
              itemBuilder: (context, index) {
                if (index == 0) {
                  return Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      _historyHeader(context),
                      if (historyVisible) ...[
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
                      ],
                    ],
                  );
                }
                if (index <= messages.length) {
                  final m = messages[messages.length - index];
                  return KeyedSubtree(
                    key: ValueKey('message-${m['id']}'),
                    child: KeyedSubtree(
                      key: messageAnchors.putIfAbsent(
                        m['id'] as String,
                        () => GlobalKey(),
                      ),
                      child: _historyMessage(context, m),
                    ),
                  );
                }
                if (index == messages.length + 1) {
                  return Column(
                    children: [
                      if (messageCursor != null)
                        TextButton(
                          onPressed: blocked ? null : () => more('messages'),
                          child: const Text('Pesan sebelumnya'),
                        )
                      else
                        const SizedBox(height: 48),
                    ],
                  );
                }
                final draftIndex = index - messages.length - 2;
                if (draftIndex < activeDrafts.length) {
                  final d = activeDrafts[draftIndex];
                  return KeyedSubtree(
                    key: ValueKey('draft-${d.id}'),
                    child: _historyDraft(context, d),
                  );
                }
                return _historyFooter(context);
              },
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
