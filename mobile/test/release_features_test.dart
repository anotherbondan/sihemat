import 'package:hebat/ui/panels.dart';
import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hebat/app.dart';
import 'package:hebat/features/assistant/voice_input.dart';
import 'package:hebat/features/assistant/assistant_screen.dart';
import 'package:hebat/features/auth/auth_repository.dart';
import 'package:hebat/features/auth/consent_gate.dart';
import 'package:hebat/features/health/health_repository.dart';
import 'package:hebat/features/ledger/ledger_repository.dart';
import 'package:hebat/features/planning/planning_screen.dart';
import 'package:hebat/features/warnings/push_permission.dart';
import 'assistant_test.dart' as assistant;
import 'planning_test.dart' as planning;
import 'warnings_test.dart' as warnings;
import 'support/auth_fakes.dart';

class MemoryStore implements SessionStore {
  String? value;
  @override
  Future<String?> read() async => value;
  @override
  Future<void> write(String value) async {
    this.value = value;
  }

  @override
  Future<void> clear() async {
    value = null;
  }
}

class ReleaseRepo extends assistant.AssistantFake {
  final pushOperations = <LedgerOperation>[];
  bool consentAccepted = false;
  @override
  Future<Map<String, dynamic>> read(String path) async {
    if (path == 'consent') {
      return {
        'version': 'synthetic-v1',
        'notice': 'Synthetic disclosure',
        'contact': 'Synthetic researcher',
        'research_material_retention': 'Synthetic date',
        'operational_retention': 'Synthetic operational policy',
        'required': true,
        'accepted': consentAccepted,
      };
    }
    return super.read(path);
  }

  @override
  Future<Map<String, dynamic>> save(LedgerOperation op) async {
    if (op.path.startsWith('push-devices/')) {
      pushOperations.add(op);
      return {
        'id': op.path.split('/').last,
        'device_revision': pushOperations.length,
        'permission': op.body['permission'],
      };
    }
    if (op.path == 'consent') {
      operations.add(op);
      consentAccepted = true;
      return read('consent');
    }
    if (op.path == 'account?confirm=true') {
      operations.add(op);
      return {'deleted': true, 'identity_cleanup_pending': false};
    }
    return super.save(op);
  }
}

class ReductionRepo extends planning.PlanningFake {
  @override
  Future<Map<String, dynamic>> read(String path) async {
    if (path == 'schedules') {
      return {
        'financial_revision': 1,
        'next_cursor': null,
        'items': [
          {
            'id': 'synthetic-rent',
            'versions': [
              {
                'rule': {
                  'kind': 'expense',
                  'repeat': 'monthly',
                  'source': 'Synthetic rent',
                },
              },
            ],
          },
        ],
      };
    }
    return super.read(path);
  }
}

class UpdatedNoticeRepo extends ReleaseRepo {
  bool updated = false;
  @override
  Future<Map<String, dynamic>> read(String path) async {
    if (updated && path == 'onboarding') throw LedgerFailure.consentRequired;
    return super.read(path);
  }
}

class DeclinedNoticeRepo extends ReleaseRepo {
  @override
  Future<Map<String, dynamic>> save(LedgerOperation op) async {
    if (op.path.startsWith('push-devices/')) {
      throw LedgerFailure.consentRequired;
    }
    if (op.path == 'session/logout') {
      operations.add(op);
      return {'revoked': true};
    }
    return super.save(op);
  }
}

Future<void> native(String method, Map<String, dynamic> args) async {
  await TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
      .handlePlatformMessage(
        'hebat/voice-input',
        const StandardMethodCodec().encodeMethodCall(MethodCall(method, args)),
        (_) {},
      );
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  const voiceChannel = MethodChannel('hebat/voice-input');
  final nativeCalls = <String>[];
  setUp(() {
    nativeCalls.clear();
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(voiceChannel, (call) async {
          nativeCalls.add(call.method);
          return null;
        });
  });
  tearDown(
    () => TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(voiceChannel, null),
  );

  testWidgets('voice remains editable and cannot submit before explicit Send', (
    t,
  ) async {
    final repo = assistant.AssistantFake()..submitted = false;
    await assistant.open(t, repo);
    await native('result', {
      'transcript': 'Hari ini terima 500 ribu dari freelance.',
    });
    await t.pumpAndSettle();
    expect(repo.operations, isEmpty);
    final input = find.byKey(const Key('assistant-message-input'));
    await t.scrollUntilVisible(
      input,
      120,
      scrollable: find.byType(Scrollable).first,
    );
    await t.ensureVisible(input);
    await t.enterText(input, 'Hari ini terima 450 ribu dari freelance.');
    t.testTextInput.hide();
    await assistant.tap(t, 'Kirim teks untuk draft');
    expect(repo.operations.single.body['input_kind'], 'voice_transcript');
    expect(repo.operations.single.body['text'], contains('450 ribu'));
    expect(repo.operations.any((op) => op.path.endsWith('/confirm')), isFalse);
    await t.pumpWidget(const SizedBox());
  });

  testWidgets('voice stops at 55 seconds and disposal cancels its timer', (
    t,
  ) async {
    final ticks = <int>[];
    final voice = VoiceInputController(onTick: ticks.add);
    await voice.start();
    await native('state', {'state': 'listening'});
    await t.pump(const Duration(seconds: 55));
    expect(ticks.last, 55);
    expect(nativeCalls.where((method) => method == 'stop').length, 1);
    expect(voice.isListening, isFalse);
    await t.pump(const Duration(seconds: 20));
    expect(ticks.last, 55);
    await voice.dispose();
  });

  test(
    'push binding and an uncertain operation survive process restart',
    () async {
      final store = MemoryStore();
      final repo = warnings.WarningRepo();
      final gateway = warnings.PermissionFake()
        ..state = const PushPermission('permitted', token: 'synthetic-token');
      final first = PushSession(repo, gateway, store: store);
      await first.sync();
      final id = first.id;
      gateway.state = const PushPermission('denied');
      repo.fail = true;
      final restarted = PushSession(repo, gateway, store: store);
      await expectLater(restarted.sync(), throwsA(LedgerFailure.unavailable));
      final retryKey = repo.operations.last.key;
      expect(restarted.id, id);
      expect(repo.operations.last.body['permission'], 'revoked');
      repo.fail = false;
      final next = PushSession(repo, gateway, store: store);
      await next.sync();
      expect(repo.operations[repo.operations.length - 2].key, retryKey);
      expect(next.id, id);
      expect(jsonDecode(store.value!)['revision'], next.revision);
      await next.revoke();
    },
  );

  testWidgets(
    'profile logout revokes the shared device and removes the profile route',
    (t) async {
      final auth = TestAuth(uid: 'a');
      final repo = ReleaseRepo();
      await t.pumpWidget(
        HebatApp(
          repository: MockHealthRepository(),
          auth: auth,
          profiles: TestProfiles(auth),
          ledger: repo,
          pushPermissions: warnings.PermissionFake(),
        ),
      );
      await t.pumpAndSettle();
      t.state<NavigatorState>(find.byType(Navigator)).pushNamed('/profile');
      await t.pumpAndSettle();
      await assistant.tap(t, 'Keluar');
      expect(repo.pushOperations.last.body['permission'], 'revoked');
      expect(auth.currentUid, isNull);
      expect(find.text('Profil akun'), findsNothing);
      expect(find.text('Masuk dengan Google'), findsOneWidget);
      await t.pumpWidget(const SizedBox());
      await auth.dispose();
    },
  );

  testWidgets(
    'consent never becomes authoritative before checkbox and confirmation',
    (t) async {
      final repo = ReleaseRepo();
      await t.pumpWidget(
        MaterialApp(
          home: ConsentGate(
            repository: repo,
            logout: () async {},
            child: const Text('Financial screen'),
          ),
        ),
      );
      await t.pumpAndSettle();
      expect(find.text('Financial screen'), findsNothing);
      expect(repo.operations, isEmpty);
      expect(
        t
            .widget<UiButton>(
              find.widgetWithText(UiButton, 'Konfirmasi persetujuan'),
            )
            .onPressed,
        isNull,
      );
      await assistant.tap(t, 'Saya sudah membaca dan setuju berpartisipasi.');
      expect(repo.operations, isEmpty);
      await assistant.tap(t, 'Konfirmasi persetujuan');
      expect(repo.operations.single.body, {
        'version': 'synthetic-v1',
        'accepted': true,
      });
      expect(find.text('Financial screen'), findsOneWidget);
    },
  );

  testWidgets(
    'purchase simulation sends user inputs through the active projection screen',
    (t) async {
      final repo = planning.PlanningFake()..fail = true;
      await t.pumpWidget(
        MaterialApp(
          home: PlanningScreen(
            repository: repo,
            close: () {},
            initialProjection: true,
          ),
        ),
      );
      await t.pumpAndSettle();
      await planning.tap(t, 'Simulasi pengeluaran');
      await planning.fill(t, 'Pembelian sekali IDR (500000.00)', '500000.00');
      await planning.fill(t, 'Tanggal pembelian YYYY-MM-DD', '2026-11-03');
      expect(repo.operations, isEmpty);
      await planning.tap(t, 'Coba simulasi');
      expect(repo.operations.single.path, 'simulations');
      expect(repo.operations.single.body, {
        'expected_revision': 1,
        'horizon': '30d',
        'purchase_amount': '500000.00',
        'purchase_on': '2026-11-03',
      });
    },
  );

  test(
    'old-owner routes cannot start new writes using a new account token',
    () async {
      final auth = TestAuth(uid: 'a');
      final repo = ReleaseRepo();
      final bound = SessionLedgerRepository(repo, auth, 'a');
      auth.switchTo('b');
      await expectLater(
        bound.save(LedgerOperation('POST', 'transactions', {})),
        throwsA(LedgerFailure.changed),
      );
      expect(repo.operations, isEmpty);
      await auth.dispose();
    },
  );

  testWidgets(
    'account deletion requires a second confirmation then clears the session',
    (t) async {
      final auth = TestAuth(uid: 'a');
      final repo = ReleaseRepo();
      await t.pumpWidget(
        HebatApp(
          repository: MockHealthRepository(),
          auth: auth,
          profiles: TestProfiles(auth),
          ledger: repo,
        ),
      );
      await t.pumpAndSettle();
      t.state<NavigatorState>(find.byType(Navigator)).pushNamed('/profile');
      await t.pumpAndSettle();
      await assistant.tap(t, 'Hapus akun dan data');
      expect(repo.operations, isEmpty);
      await t.tap(find.text('Konfirmasi hapus akun'));
      await t.pumpAndSettle();
      expect(repo.operations.single.path, 'account?confirm=true');
      expect(auth.currentUid, isNull);
      expect(find.text('Profil akun'), findsNothing);
      await t.pumpWidget(const SizedBox());
      await auth.dispose();
    },
  );

  testWidgets(
    'monthly reduction sends the selected schedule without updating it',
    (t) async {
      final repo = ReductionRepo()..fail = true;
      await t.pumpWidget(
        MaterialApp(
          home: PlanningScreen(
            repository: repo,
            close: () {},
            initialProjection: true,
          ),
        ),
      );
      await t.pumpAndSettle();
      await planning.tap(t, 'Simulasi pengeluaran');
      final select = find.widgetWithText(
        DropdownButton<String>,
        'Pilih jadwal pengeluaran bulanan',
      );
      await t.scrollUntilVisible(
        select,
        120,
        scrollable: find.byType(Scrollable).first,
      );
      await t.ensureVisible(select);
      await t.pumpAndSettle();
      await t.tap(select);
      await t.pumpAndSettle();
      await t.tap(find.text('Synthetic rent').last);
      await t.pumpAndSettle();
      await planning.fill(
        t,
        'Pengurangan per occurrence bulanan IDR (200000.00)',
        '200000.00',
      );
      await planning.tap(t, 'Coba simulasi');
      expect(repo.operations.single.path, 'simulations');
      expect(repo.operations.single.body['monthly_reduction'], '200000.00');
      expect(repo.operations.single.body['schedule_id'], 'synthetic-rent');
    },
  );

  testWidgets(
    'a changed notice hides private routes without discarding pending state',
    (t) async {
      final auth = TestAuth(uid: 'a');
      final repo = UpdatedNoticeRepo()..consentAccepted = true;
      await t.pumpWidget(
        HebatApp(
          repository: MockHealthRepository(),
          auth: auth,
          profiles: TestProfiles(auth),
          ledger: repo,
          participantMode: true,
        ),
      );
      await t.pumpAndSettle();
      repo.updated = true;
      repo.consentAccepted = false;
      t.state<NavigatorState>(find.byType(Navigator)).pushNamed('/assistant');
      await t.pumpAndSettle();
      expect(find.text('Persetujuan peserta'), findsOneWidget);
      expect(find.text('Konfirmasi persetujuan'), findsOneWidget);
      expect(find.text('Asisten'), findsNothing);
      expect(find.byType(AssistantScreen, skipOffstage: false), findsOneWidget);
      expect(repo.operations, isEmpty);
      expect(auth.currentUid, 'a');
      await t.pumpWidget(const SizedBox());
      await auth.dispose();
    },
  );

  testWidgets('declining a participant notice still permits explicit logout', (
    t,
  ) async {
    final auth = TestAuth(uid: 'a');
    final repo = DeclinedNoticeRepo();
    await t.pumpWidget(
      HebatApp(
        repository: MockHealthRepository(),
        auth: auth,
        profiles: TestProfiles(auth),
        ledger: repo,
        pushPermissions: warnings.PermissionFake(),
        participantMode: true,
      ),
    );
    await t.pumpAndSettle();
    expect(repo.operations, isEmpty);
    await assistant.tap(t, 'Keluar tanpa melanjutkan');
    expect(auth.currentUid, isNull);
    expect(repo.operations.single.path, 'session/logout');
    expect(find.text('Masuk dengan Google'), findsOneWidget);
    await t.pumpWidget(const SizedBox());
    await auth.dispose();
  });
}
