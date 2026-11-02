// Explicit, read-only Android UI review entry. Never used by lib/main.dart.
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:hebat/app.dart';
import 'package:hebat/features/auth/auth_repository.dart';
import 'package:hebat/features/auth/profile_repository.dart';
import 'package:hebat/features/health/health_repository.dart';
import 'package:hebat/features/ledger/ledger_repository.dart';

void main() {
  if (!kDebugMode) throw StateError('UI preview requires a debug build.');
  WidgetsFlutterBinding.ensureInitialized();
  runApp(
    Directionality(
      textDirection: TextDirection.ltr,
      child: Banner(
        message: 'DATA CONTOH',
        location: BannerLocation.topEnd,
        color: const Color(0xFFA34832),
        child: HebatApp(
          repository: MockHealthRepository(),
          auth: _PreviewAuth(),
          profiles: _PreviewProfile(),
          ledger: _PreviewLedger(),
        ),
      ),
    ),
  );
}

class _PreviewAuth implements AuthRepository {
  @override
  String? get currentUid => 'ui-preview-synthetic';
  @override
  bool get canSignIn => false;
  @override
  Stream<SessionUser?> get changes =>
      Stream.value(const SessionUser('ui-preview-synthetic'));
  @override
  Future<void> signIn() async => throw AuthFailure.unavailable;
  @override
  Future<void> signOut() async => throw AuthFailure.unavailable;
  @override
  Future<SessionToken> token({bool forceRefresh = false}) async =>
      throw AuthFailure.unavailable;
}

class _PreviewProfile implements ProfileRepository {
  @override
  Future<AccountProfile> load() async => const AccountProfile(
    timezone: 'Asia/Jakarta',
    financialRevision: 3,
    onboardingComplete: false,
  );
  @override
  void close() {}
}

// Fixed display snapshots, not a financial calculator or a connected account.
// Ledger amounts match contracts/examples/ledger-v0.1.json. No data writes.
class _PreviewLedger implements LedgerRepository {
  @override
  Future<Map<String, dynamic>> read(String path) async => switch (path) {
    'onboarding' => {
      'opening_at': '2026-01-01T00:00:00Z',
      'opening_balance': '1000000.00',
      'safe_balance': null,
      'financial_revision': 3,
      'timezone': 'Asia/Jakarta',
      'onboarding_complete': false,
      'missing_setup_fields': [
        'safe_balance',
        'income_schedules',
        'expense_schedules',
        'warning_preferences',
      ],
    },
    'dashboard' => {
      'recorded_balance': '1475000.00',
      'period_opening_balance': '1000000.00',
      'income': '500000.00',
      'expense': '25000.00',
      'period_closing_balance': '1475000.00',
      'financial_revision': 3,
      'period_start': '2026-01-01T00:00:00Z',
      'period_end': '2026-01-04T00:00:00Z',
      'as_of': '2026-01-04T00:00:00Z',
      'safe_balance': null,
      'current_below_safe': null,
      'partial_coverage': true,
      'coverage_start': '2026-01-01T00:00:00Z',
      'categories': [
        {'category': null, 'income': '500000.00', 'expense': '0.00'},
        {'category': 'food', 'income': '0.00', 'expense': '25000.00'},
      ],
    },
    'transactions' => {
      'financial_revision': 3,
      'items': [
        {
          'id': 'synthetic-expense',
          'kind': 'expense',
          'amount': '25000.00',
          'occurred_at': '2026-01-03T00:00:00Z',
          'category': 'food',
          'note': 'Contoh makan siang',
        },
        {
          'id': 'synthetic-income',
          'kind': 'income',
          'amount': '500000.00',
          'occurred_at': '2026-01-02T00:00:00Z',
          'category': null,
          'note': 'Contoh pendapatan freelance',
        },
      ],
      'next_cursor': null,
    },
    'conversations' => {
      'financial_revision': 3,
      'conversations': [
        {
          'id': 'synthetic-chat',
          'title': 'Catatan harian',
          'created_at': '2026-01-04T00:00:00Z',
        },
      ],
      'next_cursor': null,
    },
    'conversations/synthetic-chat/messages' => {
      'financial_revision': 3,
      // API history is newest first.
      'messages': [
        {
          'id': 'synthetic-reply',
          'role': 'assistant',
          'content':
              'Ceritakan pemasukan atau pengeluaranmu. Periksa draft sebelum mengonfirmasi transaksi.',
          'state': 'complete',
          'insight': null,
        },
        {
          'id': 'synthetic-question',
          'role': 'user',
          'content': 'Bantu aku mencatat pengeluaran hari ini.',
          'state': 'complete',
          'insight': null,
        },
      ],
      'next_cursor': null,
    },
    'transaction-drafts?conversation_id=synthetic-chat' => {
      'financial_revision': 3,
      'drafts': [],
      'next_cursor': null,
    },
    'schedules' || 'planning-status' => {
      'financial_revision': 3,
      'items': [],
      'next_cursor': null,
    },
    final p when p.startsWith('occurrences?') => {
      'financial_revision': 3,
      'items': [],
      'next_cursor': null,
    },
    final p when p.endsWith('/allocations') => {
      'financial_revision': 3,
      'allocations': [],
    },
    final p when p.endsWith('/details') => {
      'financial_revision': 3,
      'income_source': null,
      'essentiality': 'unspecified',
    },
    _ => throw LedgerFailure.unavailable,
  };

  @override
  Future<Map<String, dynamic>> save(LedgerOperation operation) async {
    // This POST is a read-only calculation endpoint. Return one fixed snapshot,
    // never calculate money here or allow financial/history mutations.
    if (operation.method == 'POST' &&
        operation.path == 'projections' &&
        operation.body['horizon'] == '30d') {
      return {
        'financial_revision': 3,
        'as_of': '2026-01-04T00:00:00Z',
        'timezone': 'Asia/Jakarta',
        'status': 'needs_review',
        'starts_on': '2026-01-05',
        'ends_on': '2026-02-03',
        'recorded_balance': '1475000.00',
        'ending_balance': '1475000.00',
        'minimum_balance': '1475000.00',
        'forecast_below_safe': null,
        'first_below_safe': null,
        'issues': ['income_coverage_missing', 'expense_coverage_missing'],
        'assumptions': [
          'Contoh tetap, belum ada jadwal atau batas aman terkonfirmasi.',
        ],
        'unresolved': [],
        'occurrences': [],
        'timeline': [],
      };
    }
    throw LedgerFailure.unavailable;
  }

  @override
  void close() {}
}
