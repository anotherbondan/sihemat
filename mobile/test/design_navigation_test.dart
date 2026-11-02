import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hebat/design/hebat_navigation.dart';
import 'package:hebat/design/hebat_theme.dart';

void main() {
  testWidgets('authenticated navigation has four consistent destinations', (
    tester,
  ) async {
    int? selected;
    await tester.pumpWidget(
      MaterialApp(
        theme: HebatTheme.light,
        home: Scaffold(
          bottomNavigationBar: HebatNavigation(
            selected: 0,
            onSelect: (index) => selected = index,
          ),
        ),
      ),
    );

    expect(find.byType(NavigationDestination), findsNWidgets(4));
    expect(find.text('Jadwal'), findsNothing);
    await tester.tap(find.text('Proyeksi'));
    expect(selected, 3);
  });
}
