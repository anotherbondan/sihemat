import 'package:flutter_test/flutter_test.dart';
import 'package:hebat/features/ledger/effective_time.dart';

/// Seed stable instants for backend integration fixtures. Calendar/clock user
/// interaction and timezone conversion are covered in effective_time_test.dart.
Future<void> seedEffectiveTime(WidgetTester tester, String iso) async {
  tester
          .widget<EffectiveTimeField>(find.byType(EffectiveTimeField))
          .controller
          .text =
      iso;
  await tester.pumpAndSettle();
}
