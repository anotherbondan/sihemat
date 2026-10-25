import 'package:flutter_test/flutter_test.dart';
import 'package:hebat/app.dart';
import 'package:hebat/features/health/health_repository.dart';
import 'package:integration_test/integration_test.dart';

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('Android reaches real backend and can refresh readiness', (
    tester,
  ) async {
    await tester.pumpWidget(
      HebatApp(repository: HttpHealthRepository.fromEnvironment()),
    );
    // Network requests run on the device, not a mocked transport.
    for (
      var i = 0;
      i < 40 && find.text('Backend siap digunakan').evaluate().isEmpty;
      i++
    ) {
      await tester.pump(const Duration(milliseconds: 250));
    }
    expect(find.text('Backend siap digunakan'), findsOneWidget);
    expect(find.text('Database: Terhubung'), findsOneWidget);
    expect(find.text('Antrean/cache: Terhubung'), findsOneWidget);
    await tester.tap(find.text('Coba lagi'));
    await tester.pump();
    for (
      var i = 0;
      i < 40 && find.text('Backend siap digunakan').evaluate().isEmpty;
      i++
    ) {
      await tester.pump(const Duration(milliseconds: 250));
    }
    expect(find.text('Backend siap digunakan'), findsOneWidget);
  });
}
