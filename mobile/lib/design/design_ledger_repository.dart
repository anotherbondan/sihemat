import '../features/ledger/ledger_repository.dart';
import 'transaction_report_fixture.dart';

/// Local-only data used by the laptop UI preview.
///
/// This adapter never talks to the backend and is only wired when
/// `DESIGN_MODE=true` is passed to Flutter. The normal app still goes through
/// authentication and the HTTP repository.
class DesignLedgerRepository implements LedgerRepository {
  static const _revision = 7;
  static const _asOf = '2026-10-31T09:00:00+07:00';

  final _transactions = <Map<String, dynamic>>[
    {
      'id': 'demo-transaction-1',
      'kind': 'income',
      'amount': '2500000.00',
      'occurred_at': '2026-10-28T10:00:00+07:00',
      'category': 'Freelance',
      'note': 'Pembayaran proyek desain',
    },
    {
      'id': 'demo-transaction-2',
      'kind': 'expense',
      'amount': '850000.00',
      'occurred_at': '2026-10-29T18:30:00+07:00',
      'category': 'Tempat tinggal',
      'note': 'Sewa kamar bulan ini',
    },
    {
      'id': 'demo-transaction-3',
      'kind': 'expense',
      'amount': '125000.00',
      'occurred_at': '2026-10-30T12:15:00+07:00',
      'category': 'Makan',
      'note': 'Makan siang dan kopi',
    },
  ];

  Map<String, dynamic> _revisioned(Map<String, dynamic> value) => {
    'financial_revision': _revision,
    ...value,
  };

  @override
  Future<Map<String, dynamic>> read(String path) async {
    final clean = path.split('?').first;
    if (clean == 'transaction-report') {
      final selected = Uri.parse(path).queryParameters['month'];
      if (selected != null && selected != '2026-10-01') {
        throw LedgerFailure.unavailable;
      }
      return {...transactionReportFixture, 'is_example': true};
    }
    if (clean == 'onboarding') {
      return _revisioned({
        'timezone': 'Asia/Jakarta',
        'opening_balance': '900000.00',
        'opening_at': '2026-10-01T00:00:00+07:00',
        'safe_balance': '500000.00',
        'onboarding_complete': true,
        'missing_setup_fields': <String>[],
      });
    }
    if (clean == 'dashboard') {
      return _revisioned({
        'as_of': _asOf,
        'recorded_balance': '1250000.00',
        'period_start': '2026-10-01',
        'period_end': '2026-10-31',
        'period_opening_balance': '900000.00',
        'income': '2100000.00',
        'expense': '1750000.00',
        'period_closing_balance': '1250000.00',
        'categories': [
          {'category': 'Makan', 'income': '0.00', 'expense': '820000.00'},
          {'category': 'Transport', 'income': '0.00', 'expense': '410000.00'},
          {'category': 'Kuliah', 'income': '0.00', 'expense': '300000.00'},
        ],
        'partial_coverage': false,
        'coverage_start': '2026-10-01',
        'safe_balance': '500000.00',
        'current_below_safe': false,
      });
    }
    if (clean == 'transactions') {
      return _revisioned({'items': _transactions, 'next_cursor': null});
    }
    if (clean.endsWith('/allocations')) {
      return _revisioned({'allocations': <Map<String, dynamic>>[]});
    }
    if (clean.endsWith('/details')) {
      return _revisioned({
        'income_source': 'Freelance',
        'essentiality': 'unspecified',
      });
    }
    if (clean == 'schedules') {
      return _revisioned({
        'items': [
          {
            'id': 'demo-schedule-1',
            'versions': [
              {
                'rule': {
                  'kind': 'expense',
                  'amount': '850000.00',
                  'first_on': '2026-11-01',
                  'repeat': 'monthly',
                  'category': 'Tempat tinggal',
                  'source': 'Pemilik kos',
                  'uncertainty': 'rendah',
                },
              },
            ],
          },
          {
            'id': 'demo-schedule-2',
            'versions': [
              {
                'rule': {
                  'kind': 'expense',
                  'amount': '1200000.00',
                  'first_on': '2026-11-05',
                  'repeat': 'monthly',
                  'category': 'Kebutuhan rutin',
                  'source': 'Perkiraan bulanan',
                  'uncertainty': 'sedang',
                },
              },
            ],
          },
        ],
        'next_cursor': null,
      });
    }
    if (clean == 'planning-status') {
      return _revisioned({
        'items': [
          {
            'kind': 'income',
            'confirmed_through': '2026-11-30',
            'no_known_schedules': false,
          },
          {
            'kind': 'expense',
            'confirmed_through': '2026-11-30',
            'no_known_schedules': false,
          },
        ],
      });
    }
    if (clean == 'occurrences') {
      return _revisioned({
        'items': [
          {
            'schedule_id': 'demo-schedule-1',
            'occurrence_on': '2026-11-01',
            'due_on': '2026-11-01',
            'source': 'Pemilik kos',
            'remaining': '850000.00',
            'allocated': '0.00',
            'closed': false,
          },
        ],
        'next_cursor': null,
      });
    }
    if (clean == 'warnings') {
      return _revisioned({
        'as_of': _asOf,
        'status': 'ok',
        'issues': <String>[],
        'items': [
          {
            'rule': 'FORECAST_BELOW_SAFE',
            'evaluation_status': 'ok',
            'basis': {
              'recorded_balance': '4725000.00',
              'first_below_safe': '2026-11-18',
            },
          },
        ],
      });
    }
    if (clean == 'warning-preferences') {
      return {
        'preferences_revision': 1,
        'push_enabled': false,
        'enabled_types': ['FORECAST_BELOW_SAFE', 'CURRENT_BELOW_SAFE'],
      };
    }
    if (clean == 'conversations') {
      return _revisioned({
        'conversations': <Map<String, dynamic>>[],
        'next_cursor': null,
      });
    }
    if (clean.startsWith('conversations/') && clean.endsWith('/messages')) {
      return _revisioned({
        'messages': <Map<String, dynamic>>[],
        'next_cursor': null,
      });
    }
    if (clean == 'transaction-drafts') {
      return _revisioned({
        'drafts': <Map<String, dynamic>>[],
        'next_cursor': null,
      });
    }
    return _revisioned({});
  }

  @override
  Future<Map<String, dynamic>> save(LedgerOperation operation) async {
    final path = operation.path.split('?').first;
    if (path == 'projections' || path == 'simulations') {
      final projection = _revisioned({
        'status': 'complete',
        'as_of': _asOf,
        'timezone': 'Asia/Jakarta',
        'rule_version': 'demo',
        'starts_on': '2026-10-31',
        'ends_on': '2026-11-30',
        'recorded_balance': '4725000.00',
        'ending_balance': '1525000.00',
        'minimum_balance': '1200000.00',
        'forecast_below_safe': false,
        'issues': <String>[],
        'assumptions': [
          'Data contoh untuk pratinjau tampilan, bukan proyeksi akun.',
        ],
        'unresolved': <Map<String, dynamic>>[],
        'occurrences': <Map<String, dynamic>>[],
        'first_below_safe': null,
        'timeline': [
          for (final entry in const [
            ('4725000.00', '0.00', '0.00'),
            ('4550000.00', '0.00', '175000.00'),
            ('4325000.00', '0.00', '225000.00'),
            ('4225000.00', '0.00', '100000.00'),
            ('4100000.00', '0.00', '125000.00'),
            ('3850000.00', '0.00', '250000.00'),
            ('3725000.00', '0.00', '125000.00'),
            ('3650000.00', '0.00', '75000.00'),
            ('3525000.00', '0.00', '125000.00'),
            ('3400000.00', '0.00', '125000.00'),
            ('3225000.00', '0.00', '175000.00'),
            ('3100000.00', '0.00', '125000.00'),
            ('2975000.00', '0.00', '125000.00'),
            ('2850000.00', '0.00', '125000.00'),
            ('2700000.00', '0.00', '150000.00'),
            ('2650000.00', '0.00', '50000.00'),
            ('2525000.00', '0.00', '125000.00'),
            ('2400000.00', '0.00', '125000.00'),
            ('2275000.00', '0.00', '125000.00'),
            ('2150000.00', '0.00', '125000.00'),
            ('2000000.00', '0.00', '150000.00'),
            ('1900000.00', '0.00', '100000.00'),
            ('1775000.00', '0.00', '125000.00'),
            ('1650000.00', '0.00', '125000.00'),
            ('1525000.00', '0.00', '125000.00'),
            ('1400000.00', '0.00', '125000.00'),
            ('1275000.00', '0.00', '125000.00'),
            ('1200000.00', '0.00', '75000.00'),
            ('1350000.00', '150000.00', '0.00'),
            ('1450000.00', '100000.00', '0.00'),
            ('1525000.00', '75000.00', '0.00'),
          ].indexed)
            {
              'on': DateTime.utc(2026, 10, 31)
                  .add(Duration(days: entry.$1))
                  .toIso8601String()
                  .substring(0, 10),
              'balance': entry.$2.$1,
              'income': entry.$2.$2,
              'expense': entry.$2.$3,
            },
        ],
      });
      return path == 'simulations'
          ? _revisioned({
              'baseline': projection,
              'scenario': projection,
              'ending_delta': '0.00',
            })
          : projection;
    }
    if (path == 'warning-preferences') {
      return {
        'preferences_revision': 2,
        'push_enabled': operation.body['push_enabled'] as bool? ?? false,
        'enabled_types': operation.body['enabled_types'] as List? ?? const [],
      };
    }
    if (path == 'conversations') {
      return _revisioned({
        'conversation': {
          'id': 'demo-conversation',
          'title': operation.body['title'] ?? 'Percakapan',
        },
      });
    }
    return _revisioned({
      'planning': {'status': 'saved'},
      'messages': <Map<String, dynamic>>[],
      'drafts': <Map<String, dynamic>>[],
    });
  }

  @override
  void close() {}
}
