import 'design_ledger_repository.dart';
import '../features/ledger/ledger_repository.dart';

/// Synthetic chart fixture, never used by the authenticated application.
class ProjectionPreviewRepository extends DesignLedgerRepository {
  @override
  Future<Map<String, dynamic>> save(LedgerOperation operation) async {
    final response = await super.save(operation);
    if (operation.path != 'projections') return response;
    Map<String, dynamic> point(int day, String balance, String change) => {
      'on': '2026-10-${day.toString().padLeft(2, '0')}',
      'balance': balance,
      'daily_change': change,
      'income': change.startsWith('-') ? '0.00' : change,
      'expense': change.startsWith('-') ? change.substring(1) : '0.00',
    };
    return {
      ...response,
      'as_of': '2026-10-07T12:00:00+07:00',
      'starts_on': '2026-10-08',
      'ends_on': '2026-10-14',
      'recorded_balance': '2400000.00',
      'minimum_balance': '1500000.00',
      'minimum_on': '2026-10-14',
      'maximum_on': '2026-10-11',
      'ending_balance': '1500000.00',
      'safe_balance': '1000000.00',
      'assumptions': [
        'Data contoh untuk pratinjau tampilan, bukan proyeksi akun.',
        'Granularitas net harian; bukan jaminan saldo intraday.',
        'Hanya jadwal terkonfirmasi; realisasi mengurangi sisa rencana.',
        'Jika data belum lengkap, angka future bersyarat.',
      ],
      'history': [
        point(1, '1800000.00', '0.00'),
        point(2, '1600000.00', '-200000.00'),
        point(3, '1500000.00', '-100000.00'),
        point(4, '2200000.00', '700000.00'),
        point(5, '2000000.00', '-200000.00'),
        point(6, '1900000.00', '-100000.00'),
        point(7, '2400000.00', '500000.00'),
      ],
      'timeline': [
        point(8, '2200000.00', '-200000.00'),
        point(9, '1900000.00', '-300000.00'),
        point(10, '1800000.00', '-100000.00'),
        point(11, '2300000.00', '500000.00'),
        point(12, '2100000.00', '-200000.00'),
        point(13, '1700000.00', '-400000.00'),
        point(14, '1500000.00', '-200000.00'),
      ],
      'occurrences': [
        {
          'due_on': '2026-10-11',
          'schedule_id': 'contoh-gaji',
          'occurrence_on': '2026-10-11',
          'allocated': '0.00',
          'uncertainty': null,
          'kind': 'income',
          'source': 'Gaji masuk',
          'remaining': '500000.00',
          'closed': false,
        },
        {
          'due_on': '2026-10-13',
          'schedule_id': 'contoh-listrik',
          'occurrence_on': '2026-10-13',
          'allocated': '0.00',
          'uncertainty': null,
          'kind': 'expense',
          'source': 'Tagihan listrik',
          'remaining': '400000.00',
          'closed': false,
        },
      ],
    };
  }
}
