import 'dart:ui';
import 'dart:io';
import 'package:flutter/rendering.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hebat/features/assistant/assistant_screen.dart';
import 'package:hebat/features/ledger/effective_time.dart';
import 'package:hebat/features/ledger/ledger_screen.dart';
import 'package:hebat/features/ledger/monthly_transactions_view.dart';
import 'package:hebat/features/ledger/transaction_card.dart';
import 'package:hebat/features/ledger/transaction_report_screen.dart';
import 'package:hebat/features/planning/planning_screen.dart';
import 'package:hebat/ui/build_failure.dart';
import 'package:hebat/ui/calendar_field.dart';
import 'planning_test.dart' show PlanningFake;
import 'projection_review_redesign_test.dart' show ComparisonRepo;
import 'package:hebat/features/warnings/warnings_screen.dart';
import 'package:hebat/design/design_ledger_repository.dart';
import 'package:hebat/ui/interaction.dart';
import 'package:hebat/ui/text_field.dart';
import 'package:hebat/ui/theme.dart';
import 'assistant_test.dart' show AssistantFake;
import 'ledger_test.dart' show TestLedger;
import 'transaction_report_test.dart' show ReportFake;

Widget host(Widget child) => MaterialApp(
  theme: hebatMaterialTheme,
  scrollBehavior: const HebatScrollBehavior(),
  home: Scaffold(body: child),
);

class ShellRepo extends ReportFake {
  final assistant = AssistantFake()..submitted = false;
  @override
  Future<Map<String, dynamic>> read(String path) async {
    if (path.startsWith('conversations') ||
        path.startsWith('transaction-drafts')) {
      reads.add(path);
      return {...await assistant.read(path), 'financial_revision': 7};
    }
    return super.read(path);
  }
}

Future<void> tap(WidgetTester t, String label) async {
  final target = find.text(label);
  if (target.evaluate().isEmpty) {
    await t.scrollUntilVisible(
      target,
      180,
      scrollable: find.byType(Scrollable).first,
    );
  }
  await t.ensureVisible(target.last);
  await t.pumpAndSettle();
  await t.tap(target.last);
  await t.pumpAndSettle();
}

void main() {
  test(
    'missing display values retain valid original text and numeric strings',
    () {
      for (final value in [null, '', '  ', ' null ']) {
        expect(
          displayValue(value, fallback: 'Tanpa kategori'),
          'Tanpa kategori',
        );
      }
      for (final value in ['0', '-123.00', '  Makan  ', 'NULL']) {
        expect(displayValue(value), value);
      }
    },
  );

  test('selection theme follows maroon palette', () {
    final selection = hebatMaterialTheme.textSelectionTheme;
    expect(selection.cursorColor, hebatPrimary);
    expect(selection.selectionHandleColor, hebatPrimary);
    expect(selection.selectionColor, hebatPrimary.withValues(alpha: 0.3));
  });

  testWidgets(
    'bottom spacing uses the larger inset, including keyboard visible',
    (t) async {
      for (final inset in [0.0, 16.0, 48.0]) {
        for (final keyboard in [0.0, 300.0]) {
          double? actual;
          await t.pumpWidget(
            MediaQuery(
              data: MediaQueryData(
                viewPadding: EdgeInsets.only(bottom: inset),
                viewInsets: EdgeInsets.only(bottom: keyboard),
              ),
              child: Builder(
                builder: (context) {
                  actual = bottomSpacing(context);
                  return const SizedBox();
                },
              ),
            ),
          );
          expect(actual, inset > 24 ? inset : 24);
        }
      }
    },
  );

  testWidgets('horizontal fade tracks both ends, resizing and replaced content', (
    t,
  ) async {
    final controller = ScrollController();
    addTearDown(controller.dispose);
    Future<void> show(double content, {double viewport = 300}) async {
      await t.pumpWidget(
        host(
          Center(
            child: SizedBox(
              width: viewport,
              height: 100,
              child: HorizontalFade(
                child: SingleChildScrollView(
                  controller: controller,
                  scrollDirection: Axis.horizontal,
                  child: SizedBox(
                    width: content,
                    height: 100,
                    child: const ColoredBox(color: Colors.red),
                  ),
                ),
              ),
            ),
          ),
        ),
      );
      await t.pumpAndSettle();
    }

    // Shader behavior is checked via rendered pixels, not private widget state.
    Future<List<int>> alphas() async {
      final mask = t.widget<ShaderMask>(find.byType(ShaderMask));
      final shader = mask.shaderCallback(const Rect.fromLTWH(0, 0, 300, 100));
      final recorder = PictureRecorder();
      final canvas = Canvas(recorder);
      canvas.drawRect(
        const Rect.fromLTWH(0, 0, 300, 1),
        Paint()..shader = shader,
      );
      final picture = recorder.endRecording();
      final image = await picture.toImage(300, 1);
      final bytes = await image.toByteData();
      final result = [
        bytes!.getUint8(3),
        bytes.getUint8(150 * 4 + 3),
        bytes.getUint8(299 * 4 + 3),
      ];
      image.dispose();
      picture.dispose();
      return result;
    }

    await show(900);
    var alpha = await t.runAsync(alphas);
    expect(alpha!.first, 255);
    expect(alpha[1], 255);
    expect(alpha.last, lessThan(10));
    controller.jumpTo(300);
    await t.pumpAndSettle();
    alpha = await t.runAsync(alphas);
    expect(alpha!.first, lessThan(10));
    expect(alpha.last, lessThan(10));
    controller.jumpTo(controller.position.maxScrollExtent);
    await t.pumpAndSettle();
    alpha = await t.runAsync(alphas);
    expect(alpha!.first, lessThan(10));
    expect(alpha.last, 255);
    await show(100);
    alpha = await t.runAsync(alphas);
    expect(alpha, [255, 255, 255]);
    await show(500);
    expect(controller.position.maxScrollExtent, 200);
    await show(500, viewport: 600);
    expect(controller.position.maxScrollExtent, 0);
    expect(t.takeException(), isNull);
  });

  testWidgets('monthly chart viewport reaches both page edges', (t) async {
    await t.pumpWidget(
      host(
        ReportCashflowChart(
          months: List.generate(
            24,
            (i) => {
              'month': DateTime(2025, i + 1).toIso8601String().substring(0, 10),
              'income': '100.00',
              'expense': '50.00',
            },
          ),
          selectedMonth: '2026-10-01',
          onSelected: (_) {},
        ),
      ),
    );
    await t.pumpAndSettle();
    final viewport = find.byType(SingleChildScrollView);
    expect(t.getTopLeft(viewport).dx, 0);
    expect(t.getSize(viewport).width, 800);
    final position = t.state<ScrollableState>(find.byType(Scrollable)).position;
    await t.dragFrom(
      Offset(1, t.getCenter(viewport).dy),
      const Offset(-180, 0),
    );
    await t.pumpAndSettle();
    expect(position.pixels, greaterThan(0));
    expect(t.takeException(), isNull);
  });

  testWidgets(
    'Android gets one transient vertical scrollbar; desktop is not doubled',
    (t) async {
      for (final platform in [
        TargetPlatform.android,
        TargetPlatform.windows,
        TargetPlatform.iOS,
      ]) {
        await t.pumpWidget(
          MaterialApp(
            theme: hebatMaterialTheme.copyWith(platform: platform),
            scrollBehavior: const HebatScrollBehavior(),
            home: Scaffold(
              body: ListView(children: const [SizedBox(height: 2000)]),
            ),
          ),
        );
        await t.pumpAndSettle();
        expect(
          find.byType(Scrollbar),
          platform == TargetPlatform.iOS ? findsNothing : findsOneWidget,
        );
        if (platform == TargetPlatform.android) {
          expect(
            t.widget<Scrollbar>(find.byType(Scrollbar)).thumbVisibility,
            isNull,
          );
        }
        await t.pumpWidget(const SizedBox());
      }
    },
  );

  testWidgets(
    'Next skips readonly pickers and dropdowns; Done invokes review once',
    (t) async {
      final first = TextEditingController(), last = TextEditingController();
      addTearDown(first.dispose);
      addTearDown(last.dispose);
      var reviews = 0;
      await t.pumpWidget(
        host(
          Column(
            children: [
              UiTextField(inputKey: const Key('first'), controller: first),
              const UiTextField(readOnly: true),
              DropdownButton<String>(
                value: 'one',
                items: const [
                  DropdownMenuItem(value: 'one', child: Text('Pilihan')),
                ],
                onChanged: (_) {},
              ),
              UiTextField(
                inputKey: const Key('last'),
                controller: last,
                textInputAction: TextInputAction.done,
                onSubmitted: (_) => reviews++,
              ),
            ],
          ),
        ),
      );
      await t.enterText(find.byKey(const Key('first')), 'Tetap ada');
      await t.testTextInput.receiveAction(TextInputAction.next);
      await t.pump();
      expect(
        t.widget<TextField>(find.byKey(const Key('last'))).focusNode!.hasFocus,
        isTrue,
      );
      await t.testTextInput.receiveAction(TextInputAction.done);
      await t.pump();
      expect(reviews, 1);
      expect(first.text, 'Tetap ada');
    },
  );

  testWidgets(
    'all tab reselects scroll without reads, writes, subview or composer loss',
    (t) async {
      final repo = ShellRepo();
      await t.pumpWidget(
        MaterialApp(
          theme: hebatMaterialTheme,
          home: LedgerScreen(repository: repo, logout: () async {}),
        ),
      );
      await t.pumpAndSettle();
      for (final label in ['Beranda', 'Transaksi', 'Asisten', 'Proyeksi']) {
        final tab = find.descendant(
          of: find.byType(NavigationBar),
          matching: find.text(label),
        );
        await t.tap(tab);
        await t.pumpAndSettle();
        if (label == 'Asisten') {
          await t.enterText(
            find.byKey(const Key('assistant-message-input')),
            'Belum dikirim',
          );
          FocusManager.instance.primaryFocus?.unfocus();
          await t.pumpAndSettle();
        }
        final list = find
            .byWidgetPredicate(
              (w) => w is ScrollView && w.scrollDirection == Axis.vertical,
            )
            .first;
        final controller = (t.widget<ScrollView>(list)).controller!;
        controller.jumpTo(controller.position.maxScrollExtent);
        await t.pumpAndSettle();
        expect(controller.offset, greaterThan(0));
        final reads = List<String>.of(repo.reads);
        final page = label == 'Proyeksi'
            ? t.state(find.byType(PlanningScreen))
            : label == 'Asisten'
            ? t.state(find.byType(AssistantScreen))
            : null;
        await t.tap(tab);
        await t.pumpAndSettle();
        expect(controller.offset, controller.position.minScrollExtent);
        expect(repo.reads, reads);
        if (label == 'Transaksi') {
          expect(find.byType(MonthlyTransactionsView), findsOneWidget);
        }
        if (label == 'Asisten') {
          expect(t.state(find.byType(AssistantScreen)), same(page));
          final field = t.widget<TextField>(
            find.byKey(const Key('assistant-message-input')),
          );
          expect(field.controller!.text, 'Belum dikirim');
          expect(field.focusNode!.hasFocus, isFalse);
        }
        if (label == 'Proyeksi') {
          expect(t.state(find.byType(PlanningScreen)), same(page));
        }
      }
      expect(repo.assistant.operations, isEmpty);
      expect(t.takeException(), isNull);
    },
  );

  testWidgets(
    'tab reselect retains full transaction list and report; Back still exits each',
    (t) async {
      await t.pumpWidget(
        MaterialApp(
          theme: hebatMaterialTheme,
          home: LedgerScreen(repository: ReportFake(), logout: () async {}),
        ),
      );
      await t.pumpAndSettle();
      final tab = find.descendant(
        of: find.byType(NavigationBar),
        matching: find.text('Transaksi'),
      );
      await t.tap(tab);
      await t.pumpAndSettle();
      await tap(t, 'Semua transaksi');
      await t.tap(tab);
      await t.pumpAndSettle();
      expect(find.byType(MonthlyTransactionsView), findsNothing);
      await t.tap(find.byType(BackButton));
      await t.pumpAndSettle();
      expect(find.byType(MonthlyTransactionsView), findsOneWidget);
      await tap(t, 'Laporan transaksi');
      await t.tap(tab);
      await t.pumpAndSettle();
      expect(find.byType(TransactionReportScreen), findsOneWidget);
      await t.tap(find.byType(BackButton));
      await t.pumpAndSettle();
      expect(find.byType(TransactionReportScreen), findsNothing);
    },
  );

  testWidgets(
    'onboarding Done reviews; feedback waits for authoritative persistence',
    (t) async {
      final pulses = <String>[];
      t.binding.defaultBinaryMessenger.setMockMethodCallHandler(
        SystemChannels.platform,
        (call) async {
          if (call.method == 'HapticFeedback.vibrate') {
            pulses.add(call.arguments as String);
            throw PlatformException(code: 'haptic-unavailable');
          }
          return null;
        },
      );
      addTearDown(
        () => t.binding.defaultBinaryMessenger.setMockMethodCallHandler(
          SystemChannels.platform,
          null,
        ),
      );
      final repo = TestLedger();
      await t.pumpWidget(
        host(LedgerScreen(repository: repo, logout: () async {})),
      );
      await t.pumpAndSettle();
      await t.enterText(find.byKey(const Key('opening-amount')), '-50');
      t
              .widget<EffectiveTimeField>(find.byType(EffectiveTimeField))
              .controller
              .text =
          '2026-01-01T00:00:00Z';
      final fields = find.byType(TextField);
      await t.enterText(fields.last, '0');
      await t.testTextInput.receiveAction(TextInputAction.done);
      await t.pumpAndSettle();
      expect(repo.operations, isEmpty);
      expect(pulses, isEmpty);
      await tap(t, 'Konfirmasi simpan');
      expect(pulses, isEmpty);
      repo.result.complete({'financial_revision': 1});
      await t.pumpAndSettle();
      expect(pulses, ['HapticFeedbackType.lightImpact']);
      expect(repo.operations.length, 1);
    },
  );

  testWidgets(
    'unknown submission fails once; unavailable haptics never throw',
    (t) async {
      final pulses = <String>[];
      t.binding.defaultBinaryMessenger.setMockMethodCallHandler(
        SystemChannels.platform,
        (call) async {
          if (call.method == 'HapticFeedback.vibrate') {
            pulses.add(call.arguments as String);
            throw PlatformException(code: 'unavailable');
          }
          return null;
        },
      );
      addTearDown(
        () => t.binding.defaultBinaryMessenger.setMockMethodCallHandler(
          SystemChannels.platform,
          null,
        ),
      );
      final repo = TestLedger()..fail = true;
      await t.pumpWidget(
        host(LedgerScreen(repository: repo, logout: () async {})),
      );
      await t.pumpAndSettle();
      await t.enterText(find.byKey(const Key('opening-amount')), '100');
      t
              .widget<EffectiveTimeField>(find.byType(EffectiveTimeField))
              .controller
              .text =
          '2026-01-01T00:00:00Z';
      await tap(t, 'Tinjau');
      await tap(t, 'Konfirmasi simpan');
      expect(pulses, ['HapticFeedbackType.mediumImpact']);
      expect(
        find.textContaining('Status simpan belum diketahui'),
        findsOneWidget,
      );
      expect(repo.operations.length, 1);
      await AndroidFeedback.success();
      await AndroidFeedback.selection();
      expect(t.takeException(), isNull);
    },
  );

  testWidgets(
    'structured labels fall back while exact negative amounts remain',
    (t) async {
      await t.pumpWidget(
        host(
          TransactionCard(
            item: const {
              'kind': 'expense',
              'note': ' null ',
              'category': ' ',
              'amount': '-50.00',
              'occurred_at': '2026-01-01T00:00:00Z',
            },
            timezone: 'Asia/Jakarta',
            expanded: false,
            loading: false,
            compact: true,
          ),
        ),
      );
      await t.pumpAndSettle();
      expect(find.text('Pengeluaran'), findsOneWidget);
      expect(find.textContaining('Tanpa kategori'), findsOneWidget);
      expect(find.textContaining('null'), findsNothing);
      expect(find.textContaining('50'), findsOneWidget);
    },
  );

  testWidgets(
    'friendly failure view handles tiny, large, scaled and unbounded slots',
    (t) async {
      final previous = ErrorWidget.builder;
      addTearDown(() => ErrorWidget.builder = previous);
      installBuildFailureView();
      final view = ErrorWidget.builder(
        FlutterErrorDetails(exception: StateError('private diagnostics')),
      );
      ErrorWidget.builder = previous;
      for (final size in [
        const Size(0, 0),
        const Size(1, 1),
        const Size(40, 20),
        const Size(240, 150),
        const Size(320, 400),
      ]) {
        for (final scale in [1.0, 2.0, 4.0]) {
          await t.pumpWidget(
            MediaQuery(
              data: MediaQueryData(textScaler: TextScaler.linear(scale)),
              child: Center(
                child: SizedBox.fromSize(size: size, child: view),
              ),
            ),
          );
          await t.pumpAndSettle();
          expect(t.takeException(), isNull);
          expect(find.textContaining('private diagnostics'), findsNothing);
          expect(find.byType(GestureDetector), findsNothing);
        }
      }
      await t.pumpWidget(
        Directionality(
          textDirection: TextDirection.ltr,
          child: UnconstrainedBox(child: view),
        ),
      );
      await t.pumpAndSettle();
      expect(t.takeException(), isNull);
      expect(find.text(BuildFailureView.message), findsOneWidget);
    },
  );
  testWidgets(
    'assistant correction Done reviews a draft; only confirmation pulses saved',
    (t) async {
      final pulses = <String>[];
      t.binding.defaultBinaryMessenger.setMockMethodCallHandler(
        SystemChannels.platform,
        (call) async {
          if (call.method == 'HapticFeedback.vibrate') {
            pulses.add(call.arguments as String);
          }
          return null;
        },
      );
      addTearDown(
        () => t.binding.defaultBinaryMessenger.setMockMethodCallHandler(
          SystemChannels.platform,
          null,
        ),
      );
      final repo = AssistantFake();
      final scroll = ScrollController();
      await t.pumpWidget(
        host(
          AssistantScreen(
            repository: repo,
            close: () {},
            manual: () {},
            scrollController: scroll,
          ),
        ),
      );
      await t.pumpAndSettle();
      await tap(t, 'Koreksi dan review draft');
      final last = find.byType(TextField).last;
      await t.enterText(last, 'Sumber sintetis');
      await t.testTextInput.receiveAction(TextInputAction.done);
      await t.pumpAndSettle();
      expect(repo.operations.single.method, 'PATCH');
      expect(pulses, isEmpty);
      await tap(t, 'Konfirmasi simpan');
      expect(pulses, ['HapticFeedbackType.lightImpact']);
      expect(repo.operations.last.path.endsWith('/confirm'), isTrue);
      await t.pumpWidget(const SizedBox());
      // A borrowed controller stays usable after the child disposes.
      scroll.addListener(() {});
      scroll.dispose();
    },
  );

  testWidgets(
    'conversation scroll keeps composer focus; correction drag dismisses it',
    (t) async {
      final repo = AssistantFake();
      await t.pumpWidget(
        host(AssistantScreen(repository: repo, close: () {}, manual: () {})),
      );
      await t.pumpAndSettle();
      final composer = find.byKey(const Key('assistant-message-input'));
      await t.enterText(composer, ' null ');
      final list = find.byType(ListView);
      expect(
        t.widget<ListView>(list).keyboardDismissBehavior,
        ScrollViewKeyboardDismissBehavior.manual,
      );
      await t.drag(list, const Offset(0, -150));
      await t.pumpAndSettle();
      expect(t.widget<TextField>(composer).controller!.text, ' null ');
      expect(t.widget<TextField>(composer).focusNode!.hasFocus, isTrue);
      await tap(t, 'Koreksi dan review draft');
      final field = find.byType(TextField).first;
      await t.enterText(field, '25000');
      expect(
        t.widget<ListView>(find.byType(ListView)).keyboardDismissBehavior,
        ScrollViewKeyboardDismissBehavior.onDrag,
      );
      await t.drag(find.byType(ListView), const Offset(0, -100));
      await t.pumpAndSettle();
      expect(t.widget<TextField>(field).focusNode!.hasFocus, isFalse);
      expect(t.widget<TextField>(field).controller!.text, '25000');
      expect(repo.operations, isEmpty);
    },
  );

  testWidgets('planning modal cancellation and drag preserve entered text', (
    t,
  ) async {
    final repo = PlanningFake();
    final controller = ScrollController();
    await t.pumpWidget(
      host(
        PlanningScreen(
          repository: repo,
          close: () {},
          scrollController: controller,
        ),
      ),
    );
    await t.pumpAndSettle();
    await tap(t, 'Tambah jadwal');
    final source = find.byWidgetPredicate(
      (w) => w is UiTextField && w.decoration.labelText == 'Sumber / uraian',
    );
    final input = find.descendant(of: source, matching: find.byType(TextField));
    await t.enterText(input, 'Sewa sintetis');
    final calendar = find.byType(CalendarField).first;
    await t.ensureVisible(calendar);
    await t.pumpAndSettle();
    await t.tap(
      find.descendant(of: calendar, matching: find.byType(TextButton)).first,
    );
    await t.pumpAndSettle();
    expect(t.widget<TextField>(input).focusNode!.hasFocus, isFalse);
    await t.tap(find.text('Batal').last);
    await t.pumpAndSettle();
    expect(t.widget<TextField>(input).focusNode!.hasFocus, isFalse);
    expect(t.widget<TextField>(input).controller!.text, 'Sewa sintetis');
    await t.enterText(input, 'Sewa tetap ada');
    await t.drag(find.byType(ListView), const Offset(0, -120));
    await t.pumpAndSettle();
    expect(t.widget<TextField>(input).focusNode!.hasFocus, isFalse);
    expect(t.widget<TextField>(input).controller!.text, 'Sewa tetap ada');
    expect(repo.operations, isEmpty);
    await t.pumpWidget(const SizedBox());
    controller.addListener(() {});
    controller.dispose();
  });
  testWidgets(
    'gesture and three-button insets keep final controls reachable with keyboard',
    (t) async {
      t.view.physicalSize = const Size(320, 800);
      t.view.devicePixelRatio = 1;
      addTearDown(t.view.resetPhysicalSize);
      addTearDown(t.view.resetDevicePixelRatio);
      addTearDown(t.view.resetViewPadding);
      addTearDown(t.view.resetPadding);
      addTearDown(t.view.resetViewInsets);
      for (final inset in [16.0, 48.0]) {
        t.view.viewPadding = FakeViewPadding(bottom: inset);
        t.view.padding = FakeViewPadding(bottom: inset);
        await t.pumpWidget(
          host(
            WarningsScreen(repository: DesignLedgerRepository(), close: () {}),
          ),
        );
        await t.pumpAndSettle();
        await tap(t, 'Tinjau preferensi');
        final action = find.text('Konfirmasi preferensi');
        await t.scrollUntilVisible(
          action,
          180,
          scrollable: find.byType(Scrollable).first,
        );
        await t.ensureVisible(action);
        await t.pumpAndSettle();
        final list = t.widget<ListView>(find.byType(ListView));
        expect((list.padding! as EdgeInsets).bottom, inset > 24 ? inset : 24);
        expect(action.hitTestable(), findsOneWidget);
        expect(t.getBottomLeft(action).dy, lessThanOrEqualTo(800 - inset));
        await t.pumpWidget(const SizedBox());
        await t.pumpWidget(
          MaterialApp(
            theme: hebatMaterialTheme,
            home: LedgerScreen(repository: ReportFake(), logout: () async {}),
          ),
        );
        await t.pumpAndSettle();
        await t.tap(
          find.descendant(
            of: find.byType(NavigationBar),
            matching: find.text('Transaksi'),
          ),
        );
        await t.pumpAndSettle();
        final shellList = t.widget<ListView>(find.byType(ListView));
        expect((shellList.padding! as EdgeInsets).bottom, 24);
        await tap(t, 'Catat transaksi');
        t.view.viewInsets = const FakeViewPadding(bottom: 280);
        t.view.padding = FakeViewPadding.zero;
        await t.pumpAndSettle();
        final review = find.text('Tinjau');
        await t.scrollUntilVisible(
          review,
          200,
          scrollable: find.byType(Scrollable).first,
        );
        await t.ensureVisible(review);
        await t.pumpAndSettle();
        expect(review.hitTestable(), findsOneWidget);
        expect(t.getBottomLeft(review).dy, lessThanOrEqualTo(520));
        expect(t.takeException(), isNull);
        await t.pumpWidget(const SizedBox());
        t.view.resetViewInsets();
      }
    },
  );

  testWidgets('schedule Done reviews only; simulation Done calls calculation', (
    t,
  ) async {
    final repo = PlanningFake();
    await t.pumpWidget(host(PlanningScreen(repository: repo, close: () {})));
    await t.pumpAndSettle();
    await tap(t, 'Tambah jadwal');
    final amount = find.byType(TextField).first;
    await t.enterText(amount, '600000');
    t.widget<CalendarField>(find.byType(CalendarField).first).controller.text =
        '2026-01-31';
    final source = find.byWidgetPredicate(
      (w) => w is UiTextField && w.decoration.labelText == 'Sumber / uraian',
    );
    await t.enterText(
      find.descendant(of: source, matching: find.byType(TextField)),
      'Sewa',
    );
    final uncertainty = find.byWidgetPredicate(
      (w) =>
          w is UiTextField &&
          w.decoration.labelText == 'Ketidakpastian opsional',
    );
    if (uncertainty.evaluate().isEmpty) {
      await t.scrollUntilVisible(
        uncertainty,
        160,
        scrollable: find.byType(Scrollable).first,
      );
    }
    final finalField = find.descendant(
      of: uncertainty,
      matching: find.byType(TextField),
    );
    await t.enterText(finalField, 'Belum pasti');
    await t.testTextInput.receiveAction(TextInputAction.done);
    await t.pumpAndSettle();
    expect(repo.operations, isEmpty);
    expect(find.text('Konfirmasi simpan jadwal'), findsOneWidget);
    await t.pumpWidget(const SizedBox());
    final simRepo = ComparisonRepo();
    await t.pumpWidget(
      host(
        PlanningScreen(
          repository: simRepo,
          close: () {},
          initialProjection: true,
        ),
      ),
    );
    await t.pumpAndSettle();
    await tap(t, 'Hitung proyeksi');
    await tap(t, 'Coba simulasi pembelian');
    final reduction = find.byKey(
      const PageStorageKey('simulation-reduction-input'),
    );
    await t.enterText(reduction, '200000');
    await t.testTextInput.receiveAction(TextInputAction.done);
    await t.pumpAndSettle();
    expect(simRepo.operations.last.path, 'simulations');
    expect(simRepo.operations.last.body['monthly_reduction'], '200000.00');
    expect(
      simRepo.operations.any((op) => op.path.startsWith('schedules')),
      isFalse,
    );
  });

  testWidgets(
    'manual final field reviews without saving and dropdown cancellation stays unfocused',
    (t) async {
      final repo = ReportFake();
      await t.pumpWidget(
        MaterialApp(
          theme: hebatMaterialTheme,
          home: LedgerScreen(repository: repo, logout: () async {}),
        ),
      );
      await t.pumpAndSettle();
      await t.tap(
        find.descendant(
          of: find.byType(NavigationBar),
          matching: find.text('Transaksi'),
        ),
      );
      await t.pumpAndSettle();
      await tap(t, 'Catat transaksi');
      await t.enterText(find.byKey(const Key('transaction-amount')), '25000');
      await t.tap(find.byType(DropdownButton<String>).first);
      await t.pumpAndSettle();
      expect(
        t
            .widget<TextField>(find.byKey(const Key('transaction-amount')))
            .focusNode!
            .hasFocus,
        isFalse,
      );
      final navigator = Navigator.of(
        t.element(find.byType(DropdownButton<String>).first),
      );
      navigator.pop();
      await t.pumpAndSettle();
      expect(
        t
            .widget<TextField>(find.byKey(const Key('transaction-amount')))
            .focusNode!
            .hasFocus,
        isFalse,
      );
      await tap(t, 'Sumber dan penandaan opsional');
      final source = find.byWidgetPredicate(
        (w) =>
            w is UiTextField &&
            w.decoration.labelText == 'Sumber pemasukan opsional',
      );
      await t.enterText(
        find.descendant(of: source, matching: find.byType(TextField)),
        'Sintetis',
      );
      await t.testTextInput.receiveAction(TextInputAction.done);
      await t.pumpAndSettle();
      expect(find.text('Konfirmasi simpan'), findsOneWidget);
      expect(repo.reads.where((r) => r.startsWith('transactions/')), isEmpty);
      expect(t.takeException(), isNull);
    },
  );
  testWidgets(
    'daily table owns the full viewport at all typography matrix sizes',
    (t) async {
      const out = String.fromEnvironment('CHAT_CAPTURE_DIR');
      if (out.isNotEmpty) {
        await t.runAsync(() async {
          for (final family in ['GeistSans', 'MaterialIcons']) {
            final loader = FontLoader(family);
            loader.addFont(
              rootBundle.load(
                family == 'GeistSans'
                    ? 'assets/fonts/Geist-Regular.otf'
                    : 'fonts/MaterialIcons-Regular.otf',
              ),
            );
            if (family == 'GeistSans') {
              loader.addFont(rootBundle.load('assets/fonts/Geist-Bold.otf'));
            }
            await loader.load();
          }
        });
      }

      addTearDown(t.view.resetPhysicalSize);
      addTearDown(t.view.resetDevicePixelRatio);
      t.view.devicePixelRatio = 1;
      for (final width in [320.0, 390.0, 600.0]) {
        for (final scale in [1.0, 2.0]) {
          final capture = GlobalKey();
          Future<void> saveCapture(String position) async {
            if (out.isEmpty) return;
            final boundary =
                capture.currentContext!.findRenderObject()
                    as RenderRepaintBoundary;
            await t.runAsync(() async {
              final image = await boundary.toImage();
              final bytes = await image.toByteData(format: ImageByteFormat.png);
              await Directory(out).create(recursive: true);
              await File(
                '$out/daily-$position-${width.toInt()}-$scale.png',
              ).writeAsBytes(bytes!.buffer.asUint8List());
              image.dispose();
            });
          }

          t.view.physicalSize = Size(width, 1000);
          await t.pumpWidget(
            MaterialApp(
              theme: hebatMaterialTheme,
              builder: (context, child) => MediaQuery(
                data: MediaQuery.of(
                  context,
                ).copyWith(textScaler: TextScaler.linear(scale)),
                child: RepaintBoundary(key: capture, child: child!),
              ),
              home: Scaffold(
                body: PlanningScreen(
                  repository: ComparisonRepo(),
                  close: () {},
                  initialProjection: true,
                ),
              ),
            ),
          );
          await t.pumpAndSettle();
          await tap(t, 'Hitung proyeksi');
          await tap(t, 'Rincian tanggal');
          final table = find.byKey(
            const PageStorageKey('projection-daily-scroll'),
          );
          await t.ensureVisible(table);
          await t.pumpAndSettle();
          expect(t.getTopLeft(table).dx, 0);
          expect(t.getSize(table).width, width);
          final scrollable = find.descendant(
            of: table,
            matching: find.byType(Scrollable),
          );
          final position = t.state<ScrollableState>(scrollable).position;
          await saveCapture('start');
          if (position.maxScrollExtent > 0) {
            await t.dragFrom(
              Offset(1, t.getCenter(table).dy),
              const Offset(-100, 0),
            );
            await t.pumpAndSettle();
            expect(position.pixels, greaterThan(0));
          }
          await saveCapture('scrolled');
          expect(t.takeException(), isNull);
          await t.pumpWidget(const SizedBox());
        }
      }
    },
  );
}
