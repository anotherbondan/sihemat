import 'package:hebat/ui/text_field.dart';
import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hebat/app.dart';
import 'package:hebat/features/assistant/assistant_screen.dart';
import 'package:hebat/features/assistant/draft.dart';
import 'package:hebat/features/assistant/assistant_reply.dart';
import 'package:hebat/features/assistant/structured_reply.dart';
import 'package:hebat/features/health/health_repository.dart';
import 'package:hebat/features/ledger/ledger_repository.dart';
import 'support/auth_fakes.dart';

Map<String, dynamic> fixture() =>
    jsonDecode(
          File('../contracts/examples/assistant-v0.1.json').readAsStringSync(),
        )
        as Map<String, dynamic>;

class AssistantFake implements LedgerRepository {
  final operations = <LedgerOperation>[];
  final data = fixture();
  bool created = true,
      submitted = true,
      fail = false,
      conflict = false,
      malformedCreate = false,
      unavailable = false;
  int revision = 1;
  Completer<Map<String, dynamic>>? delayed;
  Map<String, dynamic> get convo => {
    'id': '00000000-0000-4000-8000-000000000001',
    'title': 'Percakapan uji',
    'created_at': '2026-10-17T05:00:00Z',
  };
  List<Map<String, dynamic>> get draftList =>
      submitted && !unavailable ? [data['draft'] as Map<String, dynamic>] : [];
  @override
  Future<Map<String, dynamic>> read(String path) async {
    if (path == 'onboarding') {
      return {
        'financial_revision': revision,
        'opening_at': '2026-01-01T00:00:00Z',
        'timezone': 'Asia/Jakarta',
        'missing_setup_fields': ['warning_preferences'],
      };
    }
    if (path == 'dashboard') {
      return {
        'financial_revision': revision,
        'as_of': '2026-10-17T05:00:00Z',
        'recorded_balance': '1000000.00',
        'period_opening_balance': '1000000.00',
        'period_closing_balance': '1000000.00',
        'income': '0.00',
        'expense': '0.00',
        'categories': [],
      };
    }
    if (path == 'transactions') {
      return {'financial_revision': revision, 'items': [], 'next_cursor': null};
    }
    if (path.startsWith('transaction-drafts')) {
      return {
        'financial_revision': revision,
        'drafts': draftList,
        'next_cursor': null,
      };
    }
    if (path.endsWith('/messages')) {
      return {
        'financial_revision': revision,
        'messages': unavailable
            ? [
                {
                  'id': 'm',
                  'role': 'assistant',
                  'content': 'Draft sementara tidak tersedia.',
                  'state': 'unavailable',
                  'insight': null,
                },
              ]
            : [],
        'next_cursor': null,
      };
    }
    return {
      'financial_revision': revision,
      'conversations': created ? [convo] : [],
      'next_cursor': null,
    };
  }

  @override
  Future<Map<String, dynamic>> save(LedgerOperation op) async {
    operations.add(op);
    if (conflict) throw LedgerFailure.stale;
    if (fail) throw LedgerFailure.unavailable;
    if (delayed != null) return delayed!.future;
    if (op.path == 'conversations') {
      created = true;
      if (malformedCreate) return {'financial_revision': revision};
      return {'financial_revision': revision, 'conversation': convo};
    }
    if (op.method == 'PATCH') {
      return {'financial_revision': revision, 'draft': data['reviewed_draft']};
    }
    if (op.path.endsWith('/confirm')) {
      revision = 2;
      submitted = false;
      return {
        'financial_revision': 2,
        'transaction': {'id': 'confirmed'},
      };
    }
    if (op.method == 'DELETE') {
      created = false;
      submitted = false;
      return {'financial_revision': revision, 'deleted_id': convo['id']};
    }
    submitted = true;
    return {
      'financial_revision': revision,
      'messages': [],
      'drafts': draftList,
    };
  }

  @override
  void close() {}
}

Future<void> tap(WidgetTester t, String label) async {
  final target = find.text(label).evaluate().isNotEmpty
      ? find.text(label)
      : find.byTooltip(label);
  if (target.evaluate().isEmpty) {
    await t.scrollUntilVisible(
      target,
      200,
      scrollable: find.byType(Scrollable).first,
    );
  }
  await t.ensureVisible(target.last);
  await t.pumpAndSettle();
  await t.tap(target.last);
  await t.pumpAndSettle();
}

class PagedAssistantFake extends AssistantFake {
  final conversationReads = <String>[];
  static const latestId = '00000000-0000-4000-8000-000000000002';
  @override
  Future<Map<String, dynamic>> read(String path) async {
    if (path == 'conversations' ||
        path == 'conversations?latest_only=true' ||
        path == 'conversations?cursor=next') {
      conversationReads.add(path);
      final next = path == 'conversations?cursor=next';
      return {
        'financial_revision': revision,
        'conversations': [
          next
              ? {...convo, 'id': latestId, 'created_at': '2026-11-01T05:00:00Z'}
              : convo,
        ],
        'next_cursor': next ? null : 'next',
      };
    }
    return super.read(path);
  }
}

Future<void> open(
  WidgetTester t,
  AssistantFake repo, {
  VoidCallback? manual,
}) async {
  await t.pumpWidget(
    MaterialApp(
      home: Scaffold(
        body: AssistantScreen(
          repository: repo,
          close: () {},
          manual: manual ?? () {},
        ),
      ),
    ),
  );
  await t.pumpAndSettle();
}

class QueryAssistantFake extends AssistantFake {
  bool answered = false;
  String? queryReply;
  Object? presentation;
  int answerRevision = 1;

  @override
  Future<Map<String, dynamic>> read(String path) async {
    if (path.startsWith('transaction-drafts')) {
      return {
        'financial_revision': revision,
        'drafts': [],
        'next_cursor': null,
      };
    }
    if (path.endsWith('/messages')) {
      return {
        'financial_revision': revision,
        'messages': answered
            ? [
                {
                  'id': 'query-answer',
                  'role': 'assistant',
                  'content':
                      queryReply ??
                      'Saldo akhir bulan depan: Rp300.000,00. Simulasi sementara.',
                  'state': 'ready',
                  'base_financial_revision': answerRevision,
                  'provider_metadata': {'presentation': presentation},
                  'insight': null,
                },
              ]
            : [],
        'next_cursor': null,
      };
    }
    return super.read(path);
  }

  @override
  Future<Map<String, dynamic>> save(LedgerOperation op) async {
    operations.add(op);
    answered = true;
    return {'financial_revision': revision};
  }
}

class LongReplyFake extends QueryAssistantFake {
  @override
  Future<Map<String, dynamic>> read(String path) async {
    final result = await super.read(path);
    if (path.endsWith('/messages')) {
      return {
        ...result,
        'messages': [
          ...result['messages'] as List,
          ...List.generate(
            60,
            (i) => {
              'id': 'old-$i',
              'role': 'assistant',
              'content': 'Pesan lama $i\nBaris lama\nBaris lama',
              'state': 'ready',
              'base_financial_revision': 1,
              'insight': null,
            },
          ),
        ],
      };
    }
    return result;
  }
}

class PagedReplyFake extends LongReplyFake {
  @override
  Future<Map<String, dynamic>> read(String path) async {
    if (path.contains('/messages?cursor=')) {
      return {
        'financial_revision': revision,
        'messages': List.generate(
          10,
          (i) => {
            'id': 'older-$i',
            'role': 'assistant',
            'content': 'Riwayat tambahan $i',
            'state': 'ready',
            'base_financial_revision': 1,
            'insight': null,
          },
        ),
        'next_cursor': null,
      };
    }
    final result = await super.read(path);
    return path.endsWith('/messages')
        ? {...result, 'next_cursor': 'older'}
        : result;
  }
}

void main() {
  testWidgets(
    'new structured replies suppress repeated legacy text and remain read only',
    (t) async {
      final data = jsonDecode(
        File(
          '../contracts/examples/assistant-presentation-v1.json',
        ).readAsStringSync(),
      );
      final repo = QueryAssistantFake()
        ..answered = true
        ..answerRevision = 0
        ..queryReply = 'Legacy repeated financial paragraphs'
        ..presentation = data;
      await open(t, repo);
      expect(find.byType(StructuredAssistantReply), findsOneWidget);
      expect(
        find.textContaining('Legacy repeated financial paragraphs'),
        findsNothing,
      );
      expect(
        find.text('Perkiraan saldo berada di bawah batas aman.'),
        findsOneWidget,
      );
      expect(
        t.getTopLeft(find.textContaining('Data keuangan telah berubah.')).dy,
        lessThan(
          t
              .getTopLeft(
                find.text('Perkiraan saldo berada di bawah batas aman.'),
              )
              .dy,
        ),
      );
      expect(repo.operations, isEmpty);
      expect(find.text('Konfirmasi simpan'), findsNothing);
    },
  );

  testWidgets(
    'unknown structured payload falls back to readable legacy answer',
    (t) async {
      final repo = QueryAssistantFake()
        ..answered = true
        ..queryReply = 'Jawaban lama tetap terbaca.'
        ..presentation = {'schema_version': 'future'};
      await open(t, repo);
      expect(find.text('Jawaban lama tetap terbaca.'), findsOneWidget);
      expect(find.byType(StructuredAssistantReply), findsNothing);
      expect(repo.operations, isEmpty);
    },
  );

  testWidgets('older pagination retains visible message position', (t) async {
    await open(t, PagedReplyFake());
    final button = find.text('Pesan sebelumnya');
    await t.ensureVisible(button);
    await t.pumpAndSettle();
    final message = find.textContaining('Pesan lama 0');
    final before = t.getTopLeft(message).dy;
    await t.tap(button);
    await t.pumpAndSettle();
    expect((t.getTopLeft(message).dy - before).abs(), lessThan(2));
    expect(t.takeException(), isNull);
  });

  testWidgets(
    'confirmed and expired draft cards are hidden without hiding active drafts',
    (t) async {
      for (final status in ['confirmed', 'expired']) {
        final repo = AssistantFake();
        repo.data['draft'] = {
          ...repo.data['draft'] as Map<String, dynamic>,
          'status': status,
        };
        await open(t, repo);
        expect(find.text('Koreksi dan review draft'), findsNothing);
        expect(find.text('Draf historis'), findsNothing);
        await t.pumpWidget(const SizedBox());
      }
      await open(t, AssistantFake());
      expect(find.text('Koreksi dan review draft'), findsOneWidget);
    },
  );

  testWidgets(
    'assistant formatting preserves money and literal unsupported markup',
    (t) async {
      await t.pumpWidget(
        const MaterialApp(
          home: Scaffold(
            body: AssistantReply(
              text:
                  '## Ringkasan\n\nSaldo **Rp500.000,50**\n- Makan\n1. Transport\n<img src=x>',
            ),
          ),
        ),
      );
      expect(find.text('Ringkasan'), findsOneWidget);
      expect(find.text('Saldo Rp500.000,50'), findsOneWidget);
      expect(find.text('Makan'), findsOneWidget);
      expect(find.text('Transport'), findsOneWidget);
      expect(find.text('•'), findsOneWidget);
      expect(find.text('1.'), findsOneWidget);
      expect(find.text('<img src=x>'), findsOneWidget);
      expect(t.takeException(), isNull);
    },
  );

  testWidgets(
    'new long response focuses its beginning rather than history top or answer end',
    (t) async {
      final repo = LongReplyFake()
        ..queryReply =
            "Awal jawaban terbaru\n${List.filled(70, 'Rincian jawaban panjang').join('\n')}";
      await open(t, repo);
      await t.enterText(
        find.byKey(const Key('assistant-message-input')),
        'kondisi keuangan bulan ini',
      );
      await tap(t, 'Kirim pesan');
      for (var i = 0; i < 20; i++) {
        await t.pump(const Duration(milliseconds: 20));
      }
      final answer = find.textContaining('Awal jawaban terbaru');
      expect(answer, findsOneWidget);
      expect(t.getTopLeft(answer).dy, lessThan(160));
      expect(t.getTopLeft(answer).dy, greaterThanOrEqualTo(0));
      expect(
        find.text('Mulai dari catatan hari ini').hitTestable(),
        findsNothing,
      );
      expect(t.takeException(), isNull);
    },
  );

  testWidgets('simulation clarification accepts short reply only on Send', (
    t,
  ) async {
    final repo = QueryAssistantFake()
      ..queryReply =
          'Kapan rencana pembeliannya? Jawab besok atau tanggal YYYY-MM-DD.';
    await open(t, repo);
    await t.enterText(
      find.byKey(const Key('assistant-message-input')),
      'Kalau saya mengeluarkan Rp500.000 untuk membeli barang ini, apakah masih aman sampai bulan depan?',
    );
    await tap(t, 'Kirim pesan');
    expect(find.textContaining('Kapan rencana pembeliannya?'), findsOneWidget);
    await t.enterText(
      find.byKey(const Key('assistant-message-input')),
      'besok',
    );
    expect(repo.operations.length, 1);
    repo.queryReply =
        'Simulasi sementara. Saldo akhir bulan depan: Rp300.000,00.';
    await tap(t, 'Kirim pesan');
    expect(repo.operations.last.body['text'], 'besok');
    expect(repo.operations.last.body['intent'], 'auto');
    expect(
      find.textContaining('Saldo akhir bulan depan: Rp300.000,00.'),
      findsOneWidget,
    );
    expect(
      repo.operations.every((op) => op.path.endsWith('/messages')),
      isTrue,
    );
  });

  testWidgets(
    'chat query requires Send and displays read-only answer without draft',
    (t) async {
      final repo = QueryAssistantFake();
      await open(t, repo);
      await t.enterText(
        find.byKey(const Key('assistant-message-input')),
        'Kalau beli Rp500.000 besok, bagaimana bulan depan?',
      );
      await t.pumpAndSettle();
      expect(repo.operations, isEmpty);
      await tap(t, 'Kirim pesan');
      expect(repo.operations.single.body['intent'], 'auto');
      expect(
        find.textContaining('Saldo akhir bulan depan: Rp300.000,00'),
        findsOneWidget,
      );
      expect(find.textContaining('Menunggu review / konfirmasi'), findsNothing);
      expect(
        repo.operations.where((op) => op.path.contains('/confirm')),
        isEmpty,
      );
    },
  );

  testWidgets('historical chat answer warns when financial revision changes', (
    t,
  ) async {
    final repo = QueryAssistantFake()
      ..answered = true
      ..answerRevision = 0;
    await open(t, repo);
    expect(find.textContaining('Data keuangan telah berubah.'), findsOneWidget);
    expect(repo.operations, isEmpty);
  });

  testWidgets(
    'empty assistant sends first message without choosing a conversation',
    (t) async {
      final repo = AssistantFake()
        ..created = false
        ..submitted = false;
      await open(t, repo);
      expect(find.text('Percakapan baru'), findsNothing);
      expect(find.text('Pilih riwayat atau mulai baru'), findsNothing);
      final input = find.byKey(const Key('assistant-message-input'));
      await t.enterText(input, 'Makan siang 25 ribu');
      expect(repo.operations, isEmpty);
      await tap(t, 'Kirim pesan');
      expect(repo.operations.length, 2);
      expect(repo.operations.first.path, 'conversations');
      expect(
        repo.operations.last.path,
        'conversations/${repo.convo['id']}/messages',
      );
      expect(repo.operations.last.body['text'], 'Makan siang 25 ribu');
      expect(repo.revision, 1);
      await t.pumpWidget(const SizedBox());
      await open(t, repo);
      expect(repo.operations.length, 2);
      expect(find.byTooltip('Kirim pesan'), findsOneWidget);
    },
  );

  testWidgets(
    'uncertain first conversation retries same operation then sends once',
    (t) async {
      final repo = AssistantFake()
        ..created = false
        ..submitted = false
        ..fail = true;
      await open(t, repo);
      await t.enterText(
        find.byKey(const Key('assistant-message-input')),
        'Uang makan 50 ribu',
      );
      await tap(t, 'Kirim pesan');
      final create = repo.operations.single;
      expect(create.path, 'conversations');
      expect(find.text('Coba operasi yang sama'), findsOneWidget);
      repo.fail = false;
      await tap(t, 'Coba operasi yang sama');
      expect(repo.operations.length, 3);
      expect(repo.operations[1], same(create));
      expect(repo.operations.last.path, endsWith('/messages'));
      expect(repo.operations.last.body['text'], 'Uang makan 50 ribu');
      expect(repo.revision, 1);
    },
  );

  testWidgets('malformed creation retains retry key and the unsent message', (
    t,
  ) async {
    final repo = AssistantFake()
      ..created = false
      ..submitted = false
      ..malformedCreate = true;
    await open(t, repo);
    await t.enterText(
      find.byKey(const Key('assistant-message-input')),
      'Makan 25 ribu',
    );
    await tap(t, 'Kirim pesan');
    final create = repo.operations.single;
    expect(find.text('Coba operasi yang sama'), findsOneWidget);
    repo.malformedCreate = false;
    await tap(t, 'Coba operasi yang sama');
    expect(repo.operations[1], same(create));
    expect(repo.operations.last.body['text'], 'Makan 25 ribu');
  });

  testWidgets('opens latest conversation across API pages without a picker', (
    t,
  ) async {
    final repo = PagedAssistantFake()..submitted = false;
    await open(t, repo);
    expect(repo.conversationReads, [
      'conversations?latest_only=true',
      'conversations?cursor=next',
    ]);
    expect(repo.operations, isEmpty);
    expect(find.text('Percakapan uji'), findsNothing);
    await t.enterText(
      find.byKey(const Key('assistant-message-input')),
      'Makan 25 ribu',
    );
    await tap(t, 'Kirim pesan');
    expect(
      repo.operations.single.path,
      'conversations/${PagedAssistantFake.latestId}/messages',
    );
  });

  testWidgets('late automatic creation cannot send after route is disposed', (
    t,
  ) async {
    final repo = AssistantFake()
      ..created = false
      ..submitted = false
      ..delayed = Completer();
    await open(t, repo);
    await t.enterText(
      find.byKey(const Key('assistant-message-input')),
      'Makan 25 ribu',
    );
    await t.pump();
    await t.tap(find.byTooltip('Kirim pesan'));
    await t.pump();
    expect(repo.operations.single.path, 'conversations');
    await t.pumpWidget(const SizedBox());
    repo.delayed!.complete({
      'financial_revision': 1,
      'conversation': repo.convo,
    });
    await t.pumpAndSettle();
    expect(repo.operations.length, 1);
    expect(t.takeException(), isNull);
  });

  test('shared advisory DTO rejects numeric money and preserves unknowns', () {
    final d = fixture()['draft'] as Map<String, dynamic>;
    expect(DraftView.fromJson(d).item['amount'], '500000.00');
    expect(
      () => DraftView.fromJson({
        ...d,
        'item': {...d['item'] as Map<String, dynamic>, 'amount': 500000},
      }),
      throwsFormatException,
    );
    expect(
      DraftView.fromJson({
        ...d,
        'item': {
          ...d['item'] as Map<String, dynamic>,
          'amount': null,
          'kind': null,
        },
      }).item['amount'],
      isNull,
    );
  });
  testWidgets(
    'correction is advisory; separate visible confirm writes transaction',
    (t) async {
      final repo = AssistantFake();
      await open(t, repo);
      await tap(t, 'Koreksi dan review draft');
      final input = find.descendant(
        of: find.byWidgetPredicate(
          (w) => w is UiTextField && w.decoration.labelText == 'Nominal (Rp)',
        ),
        matching: find.byType(TextField),
      );
      await t.ensureVisible(input);
      await t.enterText(input, '450000.00');
      t.testTextInput.hide();
      await t.pumpAndSettle();
      await tap(t, 'Tinjau kembali');
      expect(repo.operations.single.method, 'PATCH');
      expect(repo.operations.single.body['item']['amount'], '450000.00');
      expect(find.text('Periksa transaksi'), findsOneWidget);
      await tap(t, 'Konfirmasi simpan');
      expect(repo.operations.last.path, endsWith('/confirm'));
      expect(repo.operations.last.body, {
        'expected_revision': 1,
        'expected_draft_version': 2,
      });
    },
  );
  testWidgets('ambiguous fields stay empty and direction is not selected', (
    t,
  ) async {
    final repo = AssistantFake();
    final d = repo.data['draft'] as Map<String, dynamic>;
    repo.data['draft'] = {
      ...d,
      'item': {
        ...d['item'] as Map<String, dynamic>,
        'kind': null,
        'amount': null,
        'occurred_on': null,
      },
      'occurred_at': null,
      'status': 'needs_clarification',
    };
    await open(t, repo);
    await tap(t, 'Koreksi dan review draft');
    final input = find.descendant(
      of: find.byWidgetPredicate(
        (w) => w is UiTextField && w.decoration.labelText == 'Nominal (Rp)',
      ),
      matching: find.byType(TextField),
    );
    await t.ensureVisible(input);
    expect(t.widget<TextField>(input).controller!.text, isEmpty);
    expect(
      t
          .widget<DropdownButton<String>>(
            find.byType(DropdownButton<String>).first,
          )
          .value,
      isNull,
    );
    expect(repo.operations, isEmpty);
  });
  testWidgets('unknown confirm retries exact operation and blocks double tap', (
    t,
  ) async {
    final repo = AssistantFake();
    await open(t, repo);
    await tap(t, 'Koreksi dan review draft');
    await tap(t, 'Tinjau kembali');
    repo.fail = true;
    await tap(t, 'Konfirmasi simpan');
    final op = repo.operations.last;
    expect(find.text('Coba operasi yang sama'), findsOneWidget);
    await tap(t, 'Coba operasi yang sama');
    expect(repo.operations.last, same(op));
    repo.fail = false;
    repo.delayed = Completer();
    await t.tap(find.text('Coba operasi yang sama'));
    await t.pump();
    await t.tap(find.text('Coba operasi yang sama'));
    await t.pump();
    expect(repo.operations.where((v) => v.path.endsWith('/confirm')).length, 3);
    repo.delayed!.complete({
      'financial_revision': 2,
      'transaction': {'id': 'confirmed'},
    });
    await t.pumpAndSettle();
  });
  testWidgets(
    'stale review requires reload; provider outage leaves manual entry',
    (t) async {
      final repo = AssistantFake();
      await open(t, repo);
      await tap(t, 'Koreksi dan review draft');
      repo.conflict = true;
      await tap(t, 'Tinjau kembali');
      await t.pump();
      if (find
          .textContaining('Data berubah atau input ditolak')
          .evaluate()
          .isEmpty) {
        await t.scrollUntilVisible(
          find.textContaining('Data berubah atau input ditolak'),
          -200,
          scrollable: find.byType(Scrollable).first,
        );
      }
      expect(
        find.textContaining('Data berubah atau input ditolak'),
        findsOneWidget,
      );
      expect(
        repo.operations.where((o) => o.path.endsWith('/confirm')),
        isEmpty,
      );
      await t.pumpWidget(const SizedBox());
      final unavailable = AssistantFake()..unavailable = true;
      var manual = false;
      await open(t, unavailable, manual: () => manual = true);
      expect(
        find.textContaining('Gunakan transaksi manual saat'),
        findsOneWidget,
      );
      await tap(t, 'Gunakan transaksi manual');
      expect(manual, isTrue);
    },
  );
  testWidgets(
    'history deletion needs confirmation and preserves financial revision',
    (t) async {
      final repo = AssistantFake();
      await open(t, repo);
      await tap(t, 'Ringkasan dan pengaturan');
      await tap(t, 'Hapus percakapan');
      expect(repo.operations, isEmpty);
      await tap(t, 'Konfirmasi hapus percakapan');
      expect(repo.operations.single.method, 'DELETE');
      expect(repo.revision, 1);
      expect(find.text('Percakapan uji'), findsNothing);
    },
  );
  testWidgets(
    'account switch disposes old draft and ignores late review result',
    (t) async {
      final auth = TestAuth(uid: 'a');
      final repo = AssistantFake();
      await t.pumpWidget(
        HebatApp(
          repository: MockHealthRepository(),
          auth: auth,
          profiles: TestProfiles(auth),
          ledger: repo,
        ),
      );
      await t.pumpAndSettle();
      await tap(t, 'Asisten');
      await tap(t, 'Koreksi dan review draft');
      repo.delayed = Completer();
      final button = find.text('Tinjau kembali');
      await t.scrollUntilVisible(
        button,
        150,
        scrollable: find.byType(Scrollable).first,
      );
      await t.ensureVisible(button);
      await t.pumpAndSettle();
      await t.ensureVisible(button);
      await t.pumpAndSettle();
      await t.tap(button);
      await t.pump();
      expect(repo.operations, isNotEmpty);
      expect(repo.operations, isNotEmpty);
      auth.switchTo('b');
      await t.pumpAndSettle();
      expect(find.byType(AssistantScreen), findsNothing);
      repo.delayed!.complete({
        'financial_revision': 1,
        'draft': repo.data['reviewed_draft'],
      });
      await t.pumpAndSettle();
      expect(find.text('Konfirmasi simpan'), findsNothing);
      await t.pumpWidget(const SizedBox());
      await auth.dispose();
    },
  );
  testWidgets(
    'small phone keyboard keeps composer reachable without sending on typing',
    (t) async {
      t.view.physicalSize = const Size(320, 640);
      t.view.devicePixelRatio = 1;
      addTearDown(t.view.resetPhysicalSize);
      addTearDown(t.view.resetDevicePixelRatio);
      addTearDown(t.view.resetViewInsets);
      final repo = AssistantFake()..submitted = false;
      await open(t, repo);
      final input = find.byKey(const Key('assistant-message-input'));
      expect(
        t.widget<IconButton>(find.byKey(const Key('assistant-send'))).onPressed,
        isNull,
      );
      await t.enterText(
        input,
        'Makan siang 25 ribu\nOngkos 10 ribu\nKopi 15 ribu\nBelum dikirim',
      );
      t.view.viewInsets = const FakeViewPadding(bottom: 260);
      await t.pumpAndSettle();
      expect(find.byTooltip('Kirim pesan').hitTestable(), findsOneWidget);
      expect(repo.operations, isEmpty);
      await t.testTextInput.receiveAction(TextInputAction.newline);
      await t.pump();
      expect(repo.operations, isEmpty);
      expect(
        t.getSize(find.byKey(const Key('assistant-send'))),
        const Size(48, 48),
      );
      expect(t.takeException(), isNull);
      await tap(t, 'Kirim pesan');
      expect(repo.operations.single.path, contains('/messages'));
    },
  );
}
