import 'dart:ui' show Color, Offset, PointerDeviceKind, Size;

import 'package:fl_chart/fl_chart.dart' show BarChart, LineChart, LineChartBarData;
import 'package:flutter_test/flutter_test.dart';
import 'package:flutter/services.dart' show TextInputAction;
import 'package:flutter/widgets.dart'
    show ColoredBox, SingleChildScrollView, StatefulBuilder, TextStyle, ValueKey;
import 'package:material_ui/material_ui.dart'
    show ChoiceChip, FilledButton, Icons, MaterialApp, MenuItemButton, Scaffold, SegmentedButton, Switch, TextButton;
import 'package:lifedev_dashboard/finance_data.dart';
import 'package:lifedev_dashboard/main.dart';
import 'package:lifedev_dashboard/models.dart';
import 'package:lifedev_dashboard/sample_data.dart';
import 'package:lifedev_dashboard/sheets_sync.dart';

/// Builds the app in a desktop-sized test window (the default is only 800×600).
Future<void> pumpApp(WidgetTester tester) async {
  tester.view.physicalSize = const Size(1280, 800);
  tester.view.devicePixelRatio = 1.0;
  addTearDown(tester.view.reset); // Restore the default size after each test
  await tester.pumpWidget(const LifeDevApp());
  await tester.pump(); // The story reads what was saved, then draws
}

/// Opens the month picker panel, goes to [year], and picks [monthAbbr].
Future<void> pickFromPanel(
  WidgetTester tester,
  String monthAbbr, {
  int? year,
}) async {
  await tester.tap(find.byType(MonthPicker));
  await tester.pumpAndSettle();
  if (year != null) {
    while (!tester.any(find.text('$year'))) {
      await tester.tap(find.byTooltip('Previous year'));
      await tester.pumpAndSettle();
    }
  }
  await tester.tap(find.widgetWithText(TextButton, monthAbbr));
  await tester.pumpAndSettle();
}

/// Opens the sidebar, then chooses a screen by its name.
Future<void> openScreen(WidgetTester tester, String name) async {
  await tester.tap(find.byTooltip('Open sidebar'));
  await tester.pumpAndSettle();
  await tester.tap(find.text(name));
  await tester.pumpAndSettle();
}

// ============================================================
// FIXED TEST DATA: never changes when your real data changes
// ============================================================

const _testDeductions = [
  PayItem('Federal income tax', 799.70, PayGroup.taxes),
  PayItem('Social Security', 318.78, PayGroup.taxes),
  PayItem('Medicare', 74.55, PayGroup.taxes),
  PayItem('MA state income tax', 256.88, PayGroup.taxes),
  PayItem('Medical', 45.94, PayGroup.insurance),
  PayItem('Dental', 7.89, PayGroup.insurance),
  PayItem('HSA', 462.50, PayGroup.hsa),
  PayItem('401(k)', 0, PayGroup.retirement),
];

/// Two paychecks one cent apart, like real pay statements can be.
final testPaychecks = [
  Paycheck(
    payDate: DateTime(2026, 11, 12),
    gross: 5653.84,
    deductions: _testDeductions,
  ),
  Paycheck(
    payDate: DateTime(2026, 11, 25),
    gross: 5653.85,
    deductions: _testDeductions,
  ),
];

/// A test month: the paychecks above, fixed plan, and variable spending.
final testMonth = MonthDetail(
  paychecks: testPaychecks,
  startingBalance: 12097.53,
  fixedExpenses: const [
    CategoryTotal('Housing', 2463.90),
    CategoryTotal('Auto loan', 464.90),
    CategoryTotal('Bills', 86.95),
  ],
  extraDebtPayment: 464.90,
  variableExpenses: const [
    CategoryTotal('Food', 1008.40),
    CategoryTotal('Shopping', 697.58),
    CategoryTotal('Transportation', 248.74),
    CategoryTotal('Personal care', 160.40),
    CategoryTotal('Utilities', 62.79),
  ],
);

// A month with essentials marked: rent, groceries, and the loan payment
// are must-pays; coffee and the extra principal are choices.
MonthDetail essentialsMonth({bool marked = true}) => MonthDetail(
  paychecks: testPaychecks,
  startingBalance: 1000,
  fixedExpenses: const [
    CategoryTotal('Housing', 2000),
    CategoryTotal('Auto loan', 465),
  ],
  variableExpenses: const [CategoryTotal('Food', 450)],
  extraDebtPayment: 200,
  categorySpends: [
    CategorySpend(['Housing', 'Rent'], 2000, planned: true, essential: marked),
    CategorySpend(['Food', 'Groceries'], 400, essential: marked),
    const CategorySpend(['Food', 'Coffee Shops'], 50),
  ],
  loans: [
    LoanPayment(
      'Auto loan',
      payment: 465,
      extraPrincipal: 200,
      paymentEssential: marked,
    ),
  ],
);

void main() {
  // ============================================================
  // WIDGET TESTS: build the app and check what appears
  // ============================================================

  testWidgets('Overview shows every section and card', (tester) async {
    await pumpApp(tester);

    expect(find.text('Overview'), findsOneWidget);
    expect(find.textContaining('Updated'), findsOneWidget);

    expect(find.widgetWithText(SectionHeader, 'Where I stand'), findsOneWidget);
    expect(find.widgetWithText(SectionHeader, "How I'm trending"), findsOneWidget);

    // The story comes first
    expect(find.byType(StoryStrip), findsOneWidget);
    expect(find.text('Nothing needs your attention'), findsOneWidget);

    // Where I stand: Net worth | Accessible, the pills, and the split
    expect(find.text('Net worth'), findsNWidgets(2)); // Figure + pill
    expect(find.textContaining('past year'), findsNWidgets(2)); // Both figures
    expect(
      find.descendant(
        of: find.byKey(const ValueKey('trend-range')),
        matching: find.text('YTD'),
      ),
      findsOneWidget,
    );
    expect(
      find.descendant(
        of: find.byKey(const ValueKey('trend-measure')),
        matching: find.text('Accessible'),
      ),
      findsOneWidget,
    );
    // Accessible (12,097.53 + 145): the figure and the split's header
    expect(find.text('\$12,242.53'), findsNWidgets(2));
    expect(find.text('\$90,513.31'), findsOneWidget); // Locked: 401(k) + HSA
    expect(find.text('−\$22,815.10'), findsOneWidget); // Owed: the car loan
    expect(find.text('Accounts'), findsNothing); // The placeholder is gone
    expect(find.text('Cash flow'), findsOneWidget);
    // Savings rate: the Cash flow card and its vital sign
    expect(find.text('Savings rate'), findsNWidgets(2));
    expect(find.text('Spending plan'), findsNothing); // One "left" only
    expect(find.text('Expenses overview'), findsNothing); // Now in Cash Flow

    // Health badge: small, under "Where I stand", above the net worth card
    expect(find.text('Financial health'), findsOneWidget);
    expect(find.byType(BreathingDot), findsOneWidget);
    expect(
      tester.getTopLeft(find.byType(HealthBadge)).dy,
      lessThan(tester.getTopLeft(find.byType(NetWorthSummary)).dy),
    );
    expect(
      tester.getTopLeft(find.byType(HealthBadge)).dy,
      greaterThan(
        tester.getTopLeft(find.widgetWithText(SectionHeader, 'Where I stand')).dy,
      ),
    );

    // Vital signs: four pillars, eight tiles
    expect(find.text('Vital signs'), findsOneWidget);
    expect(find.byType(VitalSignTile), findsNWidgets(8));
    // Their lights: on when measured, off when not
    for (final tile in tester.widgetList<VitalSignTile>(
      find.byType(VitalSignTile),
    )) {
      final light = tester.widget<StatusLight>(
        find.descendant(
          of: find.byWidget(tile),
          matching: find.byType(StatusLight),
        ),
      );
      expect(light.on, tile.sign.status != SignStatus.unknown);
    }
    for (final pillar in ['Spend', 'Save', 'Borrow', 'Plan']) {
      expect(find.text(pillar), findsOneWidget);
    }
    expect(find.text('Needs your age'), findsOneWidget);
  });

  testWidgets('Money split bar is drawn: Accessible and Locked, 12 px tall', (
    tester,
  ) async {
    await pumpApp(tester);

    final segments = find.descendant(
      of: find.byType(MoneySplit),
      matching: find.byType(ColoredBox),
    );
    expect(segments, findsNWidgets(2)); // Accessible, Locked
    for (final segment in segments.evaluate()) {
      final size = tester.getSize(find.byWidget(segment.widget));
      expect(size.height, 12);
      expect(size.width, greaterThan(0));
    }
  });

  testWidgets('Sidebar opens with the menu, and closes', (tester) async {
    await pumpApp(tester);

    // The sidebar starts closed: no brand, no menu items.
    expect(find.text('ROMN'), findsNothing);
    expect(find.text('Cash Flow'), findsNothing);

    // Open the sidebar: the brand and the menu items appear together.
    await tester.tap(find.byTooltip('Open sidebar'));
    await tester.pumpAndSettle();
    expect(find.text('ROMN'), findsOneWidget);
    expect(find.text('Projection'), findsOneWidget);

    // Choose Cash Flow.
    await tester.tap(find.text('Cash Flow'));
    await tester.pumpAndSettle();
    expect(find.text('Money flow'), findsOneWidget);
    // The answer is the header; the title sits on top of the chart
    expect(
      tester.getTopLeft(find.text('Money flow')).dy,
      greaterThan(tester.getTopLeft(find.text('Money in').first).dy),
    );

    // Close the sidebar: the menu hides with it.
    await tester.tap(find.byTooltip('Close sidebar'));
    await tester.pumpAndSettle();
    expect(find.text('ROMN'), findsNothing);
    expect(find.text('Overview'), findsNothing);
  });


  testWidgets('Cash Flow opens on the month under way', (tester) async {
    await pumpApp(tester);
    await openScreen(tester, 'Cash Flow');

    // The newest month (November in the sample) is under way: "so far".
    expect(find.text('Statement · so far'), findsOneWidget);
    // Starts and ends with checking + cash − card.
    expect(find.textContaining('Starting balance'), findsOneWidget);
    expect(find.textContaining('Available balance'), findsOneWidget);
    expect(find.text('Net Change in Cash'), findsOneWidget);
    expect(find.textContaining('As of Nov 27'), findsOneWidget);
    expect(find.textContaining('projected'), findsNothing);

    // October: a finished month.
    expect(find.text('November 2026'), findsOneWidget); // The picker's button
    await pickFromPanel(tester, 'Oct');
    expect(find.text('October 2026'), findsOneWidget);
    expect(find.text('Statement'), findsOneWidget);
    expect(find.textContaining(RegExp(r'Starting balance\s+Sep 30$')), findsOneWidget);
    expect(find.textContaining(RegExp(r'Available balance\s+Oct 31$')), findsOneWidget);
    expect(find.textContaining('As of'), findsNothing);
  });

  testWidgets('Money flow: the answer first, a click shows a bar', (
    tester,
  ) async {
    await pumpApp(tester);
    await openScreen(tester, 'Cash Flow');
    expect(find.textContaining('Where the money came from'), findsNothing);
    expect(find.textContaining('so far'), findsWidgets);

    // One month back, with ‹: a finished month, compared with September
    await tester.tap(find.byTooltip('Previous month'));
    await tester.pumpAndSettle();
    expect(find.text('October 2026'), findsOneWidget);
    expect(find.textContaining('vs. Sep'), findsOneWidget);
    expect(find.textContaining(r'$292.95 less'), findsOneWidget);
    expect(find.text(r'You kept $2,107.92'), findsOneWidget);

    // A click on Expenses: what's inside it, then back to the month
    final expenses = find.byKey(const ValueKey('flow-Expenses'));
    await tester.ensureVisible(expenses);
    await tester.pumpAndSettle();
    await tester.tap(expenses);
    await tester.pumpAndSettle();
    expect(find.textContaining('Expenses · '), findsOneWidget);
    expect(find.textContaining('vs. Sep'), findsNothing);
    // Scrolling to the bar left the top of the card off the screen
    final back = find.byTooltip('Back to the month');
    await tester.ensureVisible(back);
    await tester.pumpAndSettle();
    await tester.tap(back);
    await tester.pumpAndSettle();
    expect(find.textContaining('vs. Sep'), findsOneWidget);
  });

  testWidgets('Money flow: each part of Expenses opens to its own', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1280, 800);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: SingleChildScrollView(
            child: MoneyFlowCard(
              month: DateTime(2026, 12),
              detail: MonthDetail(
                paychecks: testPaychecks,
                startingBalance: 1000,
                fixedExpenses: const [],
                variableExpenses: const [],
                otherIncome: const [CategoryTotal('Dec 27 · Card credit', 261)],
                categorySpends: const [
                  CategorySpend(['Housing', 'Rent'], 2000, essential: true),
                  CategorySpend(['Food', 'Groceries'], 400, essential: true),
                  CategorySpend(['Clothing', 'Tops'], 1500),
                ],
              ),
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    // The middle of a part of the bar: 0 = discretionary, 1 = essential
    Future<void> tapPart(int part) async {
      final chart = find.byType(BarChart);
      final data = tester.widget<BarChart>(chart).data;
      final box = tester.getRect(chart);
      final i = data.barGroups.indexWhere(
        (g) => g.barRods.first.rodStackItems.isNotEmpty,
      );
      final item = data.barGroups[i].barRods.first.rodStackItems[part];
      final middle = (item.fromY + item.toY) / 2;
      await tester.tapAt(
        Offset(
          box.left + box.width / data.barGroups.length * (i + 0.5),
          // Between the room for the block names and the bars' names
          box.top +
              28 +
              (data.maxY - middle) /
                  (data.maxY - data.minY) *
                  (box.height - 68),
        ),
      );
      await tester.pumpAndSettle();
    }

    await tapPart(1);
    expect(find.text(r'Essential expenses · $2,400.00'), findsOneWidget);
    expect(find.text('Rent'), findsOneWidget);
    expect(find.text('Groceries'), findsOneWidget);
    expect(find.text('Clothing'), findsNothing); // It isn't essential

    await tapPart(0); // From one part to the other
    expect(find.text(r'Discretionary expenses · $1,500.00'), findsOneWidget);
    expect(find.text('Clothing'), findsOneWidget);
    expect(find.text('Rent'), findsNothing);

    // Its name: the whole bar, in its two parts
    await tester.tap(find.byKey(const ValueKey('flow-Expenses')));
    await tester.pumpAndSettle();
    expect(find.text(r'Expenses · $3,900.00'), findsOneWidget);
    expect(find.text('Essential'), findsOneWidget);

    // Other income says where it came from
    await tester.tap(find.byKey(const ValueKey('flow-Other')));
    await tester.pumpAndSettle();
    expect(find.text(r'Other income · $261.00'), findsOneWidget);
    expect(find.text('Dec 27 · Card credit'), findsOneWidget);
  });

  testWidgets('Planned spending: next month, added and kept', (tester) async {
    await pumpApp(tester);
    await openScreen(tester, 'Cash Flow');
    expect(find.text('Planned spending'), findsNothing); // Nothing planned

    // › once more: December as a forecast, with the usual chart on top
    await tester.tap(find.byTooltip('Next month'));
    await tester.pumpAndSettle();
    expect(find.text('December 2026'), findsOneWidget);
    expect(find.text('Forecast'), findsOneWidget);
    expect(find.text('Money flow'), findsOneWidget);
    expect(find.textContaining("You'd keep"), findsWidgets);
    expect(find.text('Statement · projected'), findsOneWidget);
    expect(find.text('Planned spending'), findsOneWidget);
    expect(find.text('Set target'), findsOneWidget); // Nothing tracked

    // Add one: part of the category's name is enough
    final add = find.text('Add expense');
    await tester.ensureVisible(add);
    await tester.pumpAndSettle();
    await tester.tap(add);
    await tester.pumpAndSettle();
    await tester.enterText(
      find.byKey(const ValueKey('expense-name')),
      'Oil change',
    );
    await tester.enterText(
      find.byKey(const ValueKey('expense-category')),
      'maint',
    );
    await tester.enterText(
      find.byKey(const ValueKey('expense-amount')),
      '150',
    );
    await tester.pumpAndSettle();
    final confirm = find.widgetWithText(FilledButton, 'Add');
    await tester.ensureVisible(confirm);
    await tester.pumpAndSettle();
    await tester.tap(confirm);
    await tester.pumpAndSettle();
    expect(find.text('Oil change'), findsOneWidget);
    expect(find.text('Transportation > Maintenance'), findsOneWidget);
    expect(find.text(r'$150.00 planned'), findsOneWidget);
    expect(find.text(r'Your items $150'), findsOneWidget);

    // Switched off, it stays on the list but doesn't count
    final count = find.byType(Switch);
    await tester.ensureVisible(count);
    await tester.pumpAndSettle();
    await tester.tap(count);
    await tester.pumpAndSettle();
    expect(find.text('Oil change'), findsOneWidget);
    expect(find.textContaining('Your items'), findsNothing);
    await tester.tap(count);
    await tester.pumpAndSettle();
    expect(find.text(r'Your items $150'), findsOneWidget);

    // The everyday estimate says its months, and they can change
    expect(find.text('Average of 3 months'), findsOneWidget);
    final months = find.byKey(const ValueKey('everyday-based-on'));
    await tester.ensureVisible(months);
    await tester.pumpAndSettle();
    await tester.tap(months);
    await tester.pumpAndSettle();
    // November is under way: the newest complete month is October
    await tester.tap(find.text('Same as October'));
    await tester.pumpAndSettle();
    expect(find.text('Same as October'), findsOneWidget);
    expect(find.text('Average of 3 months'), findsNothing);

    // Its flag: from "Can wait" to "Must", with a click
    final flag = find.byTooltip('Can wait');
    await tester.ensureVisible(flag);
    await tester.pumpAndSettle();
    await tester.tap(flag);
    await tester.pumpAndSettle();
    expect(find.byTooltip('Must'), findsOneWidget);

    // Another screen and back (the sidebar is still open): it's kept
    await tester.tap(find.text('Projection'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Cash Flow'));
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('Next month'));
    await tester.pumpAndSettle();
    expect(find.text('Oil change'), findsOneWidget);
  });

  testWidgets('The story: the Overview leads to the plan and the goal', (
    tester,
  ) async {
    await pumpApp(tester);
    await tester.pumpAndSettle();
    for (final words in ['November so far', 'Next goal']) {
      expect(
        find.descendant(
          of: find.byType(StoryStrip),
          matching: find.textContaining(words),
        ),
        findsWidgets,
      );
    }
    // Where the user is heading, from the first line
    expect(
      find.descendant(
        of: find.byType(StoryStrip),
        matching: find.byType(MilestoneBadge),
      ),
      findsOneWidget,
    );
    // Its columns are the ones of the split below
    final plan = find.widgetWithText(FilledButton, 'Plan December');
    final locked = find.descendant(
      of: find.byType(MoneySplit),
      matching: find.byIcon(Icons.lock_outline),
    );
    expect(
      tester.getTopLeft(plan).dx,
      closeTo(tester.getTopLeft(locked).dx, 1),
    );

    // This month
    await tester.tap(find.text('See where it went'));
    await tester.pumpAndSettle();
    expect(find.text('November 2026'), findsOneWidget);
    expect(find.text('Month to date · as of Nov 27'), findsOneWidget);

    // Cash Flow has the tool in sight too, and the way back
    await tester.tap(find.text('Plan December'));
    await tester.pumpAndSettle();
    expect(find.text('December 2026'), findsOneWidget);
    expect(find.text('Planned spending'), findsOneWidget);
    final back = find.text('Back to November');
    await tester.ensureVisible(back);
    await tester.pumpAndSettle();
    await tester.tap(back);
    await tester.pumpAndSettle();
    expect(find.text('November 2026'), findsOneWidget);

    // From the Overview, straight to next month's plan
    await openScreen(tester, 'Overview');
    await tester.tap(find.text('Plan December'));
    await tester.pumpAndSettle();
    expect(find.text('December 2026'), findsOneWidget);
    expect(find.text('Planned spending').hitTestable(), findsOneWidget);

    // And to the next goal (the sidebar is still open)
    await tester.tap(find.text('Overview'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('See your path'));
    await tester.pumpAndSettle();
    expect(find.byType(RoadmapSection), findsOneWidget);
  });

  testWidgets('A month that ended: decide, close it, plan the next', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1280, 800);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);
    final october = DateTime(2026, 10); // November is under way
    final plans = MemoryPlanStore();
    PlannedExpense item(String name, double amount) => PlannedExpense(
      name: name,
      category: 'Gifts > $name', // Nothing like it in the sample
      amount: amount,
      month: october,
    );
    await plans.saveExpenses([item('Lamp', 60), item('Boots', 200)]);
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: CashFlowScreen(
            data: sampleSnapshot(),
            onReload: () {},
            plans: plans,
            onOpenTarget: () {},
            planMonth: october,
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('October 2026'), findsOneWidget);
    expect(find.byType(MonthClosingCard), findsOneWidget);
    expect(find.text('Move to November'), findsNWidgets(2));
    expect(find.text('Planned spending').hitTestable(), findsOneWidget);

    // One goes to November, the other is dropped; both stay on October's list
    await tester.ensureVisible(find.text('Move to November').first);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Move to November').first);
    await tester.pumpAndSettle();
    expect(find.text('Lamp moved to November'), findsOneWidget);
    expect(find.text("Didn't happen"), findsOneWidget);
    await tester.pump(const Duration(seconds: 5)); // The message goes away
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.text('Drop'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Drop'));
    await tester.pumpAndSettle();
    expect(find.text("Didn't happen"), findsNWidgets(2));
    final saved = await plans.loadExpenses();
    expect(
      [for (final e in saved) (e.name, e.month.month, e.on)],
      [('Lamp', 10, false), ('Lamp', 11, true), ('Boots', 10, false)],
    );

    // Closed: on to November, with the lamp on its list
    await tester.pump(const Duration(seconds: 5));
    await tester.pumpAndSettle();
    final close = find.text('Close October and plan November');
    await tester.ensureVisible(close);
    await tester.pumpAndSettle();
    await tester.tap(close);
    await tester.pumpAndSettle();
    expect(find.text('November 2026'), findsOneWidget);
    expect(find.byType(PlannedSpendingCard), findsOneWidget);
    expect(find.text('Lamp'), findsOneWidget);
    expect(isMonthClosed(await plans.loadNumbers(), october), isTrue);

    // October is now a record
    final previous = find.byTooltip('Previous month');
    await tester.ensureVisible(previous);
    await tester.pumpAndSettle();
    await tester.tap(previous);
    await tester.pumpAndSettle();
    expect(find.text('Closed'), findsOneWidget);
    expect(close, findsNothing);
  });

  testWidgets('Projection: the forecast, then your plan', (tester) async {
    await pumpApp(tester);
    await openScreen(tester, 'Projection');

    // The forecast: the answer first, the chart, the roadmap
    expect(find.textContaining("At this pace you'll"), findsOneWidget);
    expect(find.byType(ForecastChart), findsOneWidget);
    expect(find.byType(RoadmapSection), findsOneWidget);
    expect(find.textContaining('You are here'), findsOneWidget);
    // The hero: today, then where it's heading
    expect(find.text('in 12 months'), findsOneWidget);
    // No explanatory rows
    expect(find.textContaining('Where your Accessible'), findsNothing);
    expect(find.text('Click one to change it'), findsNothing);
    expect(find.text('In priority order'), findsNothing);
    // The pills sit under the chart, below the fold: scroll to them first
    final twoYears = find.descendant(
      of: find.byKey(const ValueKey('forecast-range')),
      matching: find.text('2Y'),
    );
    await tester.ensureVisible(twoYears);
    await tester.pumpAndSettle();
    await tester.tap(twoYears);
    await tester.pumpAndSettle();
    expect(find.text('in 2 years'), findsOneWidget);

    // The drivers: based on 3 months by default; switch to last month
    expect(find.byType(DriversPanel), findsOneWidget);
    expect(find.textContaining('Average of the last 3 months'), findsWidgets);
    final lastMonth = find.descendant(
      of: find.byKey(const ValueKey('based-on')),
      matching: find.text('Last month'),
    );
    await tester.ensureVisible(lastMonth);
    await tester.pumpAndSettle();
    await tester.tap(lastMonth);
    await tester.pumpAndSettle();
    expect(find.textContaining('Average of last month'), findsWidgets);

    // Change a driver, and it says so
    final discretionary = find.text('Discretionary spending /mo');
    await tester.ensureVisible(discretionary);
    await tester.pumpAndSettle();
    await tester.tap(discretionary);
    await tester.pumpAndSettle();
    await tester.enterText(find.byKey(const ValueKey('number-field')), '2500');
    await tester.tap(find.text('Save'));
    await tester.pumpAndSettle();
    expect(find.text('\$2,500.00'), findsOneWidget);
    expect(find.textContaining('Your number · data says'), findsOneWidget);

    // Goals: one place for them, empty to start
    expect(find.text('Goals'), findsOneWidget);
    expect(find.text('Your goals'), findsOneWidget);

    // The employer match: confirmed right there
    Future<void> openStop(int i) async {
      final stop = find.byKey(ValueKey('stop-$i'));
      await tester.ensureVisible(stop);
      await tester.pumpAndSettle();
      await tester.tap(stop);
      await tester.pumpAndSettle();
    }

    expect(find.text('Confirm'), findsNWidgets(2)); // The match and the debt
    await openStop(1);
    expect(find.text('Full employer match'), findsOneWidget);
    final match = find.byKey(const ValueKey('match-field'));
    await tester.ensureVisible(match);
    await tester.pumpAndSettle();
    await tester.enterText(match, '0'); // No match offered: nothing to miss
    await tester.tap(find.byTooltip('Save'));
    await tester.pumpAndSettle();
    expect(find.text('Confirm'), findsOneWidget);

    // High-interest debt: a yes or no
    await openStop(2);
    final no = find.descendant(
      of: find.byKey(const ValueKey('debt-answer')),
      matching: find.text('No'),
    );
    await tester.ensureVisible(no);
    await tester.pumpAndSettle();
    await tester.tap(no);
    await tester.pumpAndSettle();
    expect(find.text('Confirm'), findsNothing);

    // Add goal: the standard ones first (no essentials in the sample:
    // education and a home down payment), or one of your own
    final addGoal = find.text('Add goal');
    Future<void> addFrom(String item) async {
      await tester.ensureVisible(addGoal);
      await tester.pumpAndSettle();
      await tester.tap(addGoal);
      await tester.pumpAndSettle();
      await tester.tap(find.text(item));
      await tester.pumpAndSettle();
    }

    await addFrom('Education fund');
    expect(find.byType(GoalEditor), findsOneWidget);
    await tester.tap(find.text('Cancel'));
    await tester.pumpAndSettle();
    expect(find.byType(GoalsList), findsNothing);

    // One of your own: listed, not on the path yet
    await addFrom('Custom goal');
    await tester.enterText(find.byKey(const ValueKey('goal-name')), 'Summer class');
    await tester.enterText(find.byKey(const ValueKey('goal-target')), '5620');
    await tester.tap(find.text('Save'));
    await tester.pumpAndSettle();
    expect(
      find.descendant(
        of: find.byType(GoalsList),
        matching: find.text('Summer class'),
      ),
      findsOneWidget,
    );
    expect(find.text('Not on the path'), findsOneWidget); // On top
    expect(find.text('Your goals'), findsOneWidget); // The path's empty place
    // Add it to the path: it takes that place
    final toPath = find.text('Add to path');
    await tester.ensureVisible(toPath);
    await tester.pumpAndSettle();
    await tester.tap(toPath);
    await tester.pumpAndSettle();
    expect(find.text('Not on the path'), findsNothing);
    expect(find.text('Your goals'), findsNothing);
    // Both in sync: a click on its row brings it back on top
    await openStop(0);
    final onTop = find.descendant(
      of: find.byType(RoadmapSection), // The chart may name it too
      matching: find.text('Summer class'),
    );
    expect(onTop, findsNWidgets(2)); // The stop and the row
    final row = find.byKey(const ValueKey('goal-row-0'));
    await tester.ensureVisible(row);
    await tester.pumpAndSettle();
    await tester.tapAt(tester.getTopLeft(row) + const Offset(60, 20));
    await tester.pumpAndSettle();
    expect(onTop, findsNWidgets(3)); // And the headline
    expect(find.textContaining('a month'), findsWidgets);

    // Expected vs. actual: inside the Forecast card, above the chart
    final section = find.text('Expected vs. actual');
    expect(section, findsOneWidget);
    expect(
      tester.getTopLeft(section).dy,
      lessThan(tester.getTopLeft(find.byType(ForecastChart)).dy),
    );
    // The chart's lines, with their switches in the legend
    LineChartBarData? lineOf(Color color, {required bool dashed}) {
      final chart = tester.widget<LineChart>(
        find.descendant(
          of: find.byType(ForecastChart),
          matching: find.byType(LineChart),
        ),
      );
      for (final b in chart.data.lineBarsData) {
        if (b.color == color && (b.dashArray != null) == dashed) return b;
      }
      return null;
    }

    final palette = AppColors.of(tester.element(find.byType(ForecastChart)));
    expect(lineOf(palette.cash, dashed: false)!.show, isTrue); // Actual
    expect(lineOf(palette.cash, dashed: true)!.show, isTrue); // Forecast
    expect(lineOf(palette.plan, dashed: false), isNull); // Not tracking
    expect(find.text('Tracked plan'), findsNothing);
    // Drivers is only a what-if: its edited number shows no target bar
    expect(find.byType(TargetProgress), findsNothing);
    final start = find.text('Start tracking');
    await tester.ensureVisible(start);
    await tester.pumpAndSettle();

    // Cancel: nothing is tracked. The numbers come from Drivers.
    await tester.tap(start);
    await tester.pumpAndSettle();
    expect(find.text('Plan to track'), findsOneWidget);
    expect(find.text('2500.00'), findsOneWidget);
    expect(find.textContaining('Suggested from'), findsNothing);
    // The start: a field that opens the month panel
    expect(find.text('Dec 1, 2026'), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey('plan-from')));
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('Next year'));
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(TextButton, 'Feb'));
    await tester.pumpAndSettle();
    expect(find.text('Feb 1, 2027'), findsOneWidget);
    final cancel = find.text('Cancel');
    await tester.ensureVisible(cancel);
    await tester.pumpAndSettle();
    await tester.tap(cancel);
    await tester.pumpAndSettle();
    expect(find.textContaining('Starts Dec 1'), findsNothing);
    await tester.ensureVisible(start);
    await tester.pumpAndSettle();

    // Confirm a different target: it's saved, and Drivers keeps its number
    await tester.tap(start);
    await tester.pumpAndSettle();
    await tester.enterText(
      find.byKey(const ValueKey('track-otherSpending')),
      '2000',
    );
    await tester.pumpAndSettle();
    final begin = find.widgetWithText(FilledButton, 'Start');
    await tester.ensureVisible(begin);
    await tester.pumpAndSettle();
    await tester.tap(begin);
    await tester.pumpAndSettle();
    // The sample is on Nov 27: it starts with the next full month
    expect(find.text('Starts Dec 1, 2026'), findsOneWidget);
    expect(
      find.text('Discretionary vs. target · \$2,000.00 /mo'),
      findsOneWidget,
    );
    expect(find.byType(TargetProgress), findsNothing); // Not begun yet
    expect(find.text('\$2,500.00'), findsOneWidget); // Drivers, unchanged
    expect(find.text('First check at the end of December'), findsOneWidget);

    // The plan is on the forecast chart: a start and 12 months, from today
    final planLine = lineOf(palette.plan, dashed: false)!;
    expect(planLine.show, isTrue);
    expect(planLine.spots.length, 13);
    expect(planLine.spots.first.x, 0);
    // The crosshair: one value card while the pointer is over the chart
    await tester.ensureVisible(find.byType(ForecastChart));
    await tester.pumpAndSettle();
    int cards() => tester
        .widget<LineChart>(
          find.descendant(
            of: find.byType(ForecastChart),
            matching: find.byType(LineChart),
          ),
        )
        .data
        .showingTooltipIndicators
        .length;
    expect(cards(), 0);
    final mouse = await tester.createGesture(kind: PointerDeviceKind.mouse);
    await mouse.addPointer(location: const Offset(1, 1));
    await mouse.moveTo(tester.getCenter(find.byType(ForecastChart)));
    await tester.pumpAndSettle();
    expect(cards(), 1);
    await mouse.moveTo(const Offset(1, 1));
    await tester.pumpAndSettle();
    expect(cards(), 0);
    await mouse.removePointer();

    // Its legend entry hides it
    final planSwitch = find.byKey(const ValueKey('line-tracked'));
    await tester.ensureVisible(planSwitch);
    await tester.pumpAndSettle();
    await tester.tap(planSwitch);
    await tester.pumpAndSettle();
    expect(lineOf(palette.plan, dashed: false)!.show, isFalse);

    // Your plan: a strip under the hero, above the tracking and the chart
    expect(find.text('Your plan'), findsOneWidget);
    expect(
      tester.getTopLeft(find.byType(YourPlanCard)).dy,
      lessThan(tester.getTopLeft(find.byType(TrackingCard)).dy),
    );
    expect(find.textContaining('with your plan'), findsNothing);

    // Add a monthly saving of $700
    // The menu says what each one is for, as the pointer moves
    final addPlan = find.descendant(
      of: find.byType(AddPlanMenu),
      matching: find.text('Add'),
    );
    await tester.ensureVisible(addPlan);
    await tester.pumpAndSettle();
    await tester.tap(addPlan);
    await tester.pumpAndSettle();
    expect(find.text(PlanKind.education.description), findsOneWidget);
    final pointer = await tester.createGesture(kind: PointerDeviceKind.mouse);
    await pointer.addPointer(location: const Offset(1, 1));
    await pointer.moveTo(
      tester.getCenter(find.widgetWithText(MenuItemButton, 'Income change')),
    );
    await tester.pumpAndSettle();
    expect(find.text(PlanKind.payChange.description), findsOneWidget);
    await pointer.removePointer();
    await tester.tap(addPlan); // Closes it
    await tester.pumpAndSettle();
    // Plans saved with the old names still read
    expect(PlanKind.parse('Monthly change'), PlanKind.monthly);
    expect(PlanKind.parse('One-time'), PlanKind.oneTime);

    await tester.tap(addPlan);
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(MenuItemButton, 'Recurring expense'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byKey(const ValueKey('plan-name')), 'Cuts');
    await tester.enterText(find.byKey(const ValueKey('plan-amount')), '700');
    await tester.tap(find.text('Saves')); // A cost by default
    await tester.pumpAndSettle();
    await tester.tap(find.text('Save'));
    await tester.pumpAndSettle();

    // A pill, its impact in words, and the forecast's second line
    final pill = find.byKey(const ValueKey('plan-pill-0'));
    expect(
      find.descendant(of: pill, matching: find.text('Cuts')),
      findsOneWidget,
    );
    expect(
      find.byTooltip(RegExp(r'Saves \$700\.00 a month')),
      findsOneWidget,
    );
    expect(find.text('Adds to your Accessible money'), findsOneWidget);
    expect(find.text('Lowest point'), findsOneWidget);
    expect(find.textContaining('with your plan'), findsOneWidget); // Headline
    expect(find.textContaining('Without your plan: '), findsOneWidget);
    expect(find.textContaining('kept until the app closes'), findsOneWidget);

    // Switched off with a click: not counted, no impact
    await tester.ensureVisible(pill);
    await tester.pumpAndSettle();
    await tester.tap(pill);
    await tester.pumpAndSettle();
    expect(find.textContaining('with your plan'), findsNothing);
    expect(find.text('Lowest point'), findsNothing);
  });

  testWidgets('Milestones stand out in a sentence, and lead to their stop', (
    tester,
  ) async {
    String? opened;
    Future<void> show(String text) => tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: MilestoneText(
            text,
            style: const TextStyle(fontSize: 15),
            onTap: (name) => opened = name,
          ),
        ),
      ),
    );
    await show('Drops below your 3-month emergency fund in Aug 2027');
    await tester.tap(find.text('3-month Emergency fund')); // Its own badge
    expect(opened, '3-month emergency fund'); // The stop's name

    await show('Runs out of money in Aug 2027');
    expect(find.text('Runs out of money in Aug 2027'), findsOneWidget);
    expect(find.byTooltip('See it on the roadmap'), findsNothing);
  });

  testWidgets('A plan that causes a drop: shaded and named on the chart', (
    tester,
  ) async {
    final basis = ForecastBasis(
      start: DateTime(2026, 12, 24),
      startBalance: 13000,
      netPay: 3000,
      lastPayDate: DateTime(2026, 12, 24),
      essentials: 4000,
      otherSpending: 1000, // +1,000 in a 2-paycheck month
    );
    final plan = Plan(
      name: 'Trip',
      kind: PlanKind.oneTime,
      start: DateTime(2027, 3),
      values: {'amount': 5000},
    ).items;
    final withPlan = forecast(basis, plan: plan);
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: ForecastChart(
            basis: basis,
            asIs: forecast(basis),
            withPlan: withPlan,
            impact: PlanImpact.of(basis, plan, months: 12),
            lowest: ForecastSummary.of(withPlan).lowest,
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('Below 3 months'), findsOneWidget);
    final data = tester.widget<LineChart>(find.byType(LineChart)).data;
    // February 15,000 → March 11,000: crosses 12,000 three quarters in.
    // April (3 paychecks) 15,000: back above it a quarter in.
    final area = data.lineBarsData[data.betweenBarsData.single.toIndex].spots;
    expect(area.first.x, closeTo(2.75, 0.0001));
    expect(area[1].y, 11000);
    expect(area.last.x, closeTo(3.25, 0.0001));
  });

  test('Plan impact: a drop, a delay, good news, or nothing yet', () {
    ForecastBasis from(double balance) => ForecastBasis(
      start: DateTime(2026, 12, 24),
      startBalance: balance,
      netPay: 3000,
      lastPayDate: DateTime(2026, 12, 24),
      essentials: 4000,
      otherSpending: 1000, // +1,000 a month; +4,000 in April and September
    );
    List<PlanItem> once(double amount, DateTime when) => Plan(
      name: 'x',
      kind: PlanKind.oneTime,
      start: when,
      values: {'amount': amount},
    ).items;
    String money(double v) => v.toStringAsFixed(0);

    // A DROP: February 15,000 → March 11,000, below 12,000; April 15,000
    final drop = PlanImpact.of(
      from(13000),
      once(5000, DateTime(2027, 3)),
      months: 12,
    );
    expect(drop.headline, 'Drops below your 3-month emergency fund in Mar 2027');
    expect(drop.tone, ImpactTone.watch);
    expect(drop.back, DateTime(2027, 4));
    expect(drop.toAvoid, closeTo(1000 / 3, 0.001)); // Over three months
    expect(drop.facts(money), [
      ('Lowest point', '11000 · 2.8 months'),
      ('Back above 3 months', 'Apr 2027'),
      ('By Dec 2027', '−5000'),
      ('To avoid the drop', '+333 /mo'),
    ]);

    // Worse: below zero comes first
    final broke = PlanImpact.of(
      from(13000),
      once(30000, DateTime(2027, 3)),
      months: 12,
    );
    expect(broke.headline, 'Runs out of money in Mar 2027');
    expect(broke.tone, ImpactTone.bad);

    // A DELAY: 9,000 reaches 12,000 in March; 2,000 less, in April
    final later = PlanImpact.of(
      from(9000),
      once(2000, DateTime(2027, 1)),
      months: 12,
    );
    expect(
      later.headline,
      'Your 3-month emergency fund comes 1 month later',
    );
    // And money in brings it closer: January
    final sooner = PlanImpact.of(
      from(9000),
      once(-2000, DateTime(2027, 1)),
      months: 12,
    );
    expect(
      sooner.headline,
      'Your 3-month emergency fund comes 2 months sooner',
    );
    expect(sooner.tone, ImpactTone.good);

    // It starts after the range on screen
    final future = PlanImpact.of(
      from(13000),
      once(5000, DateTime(2028, 6)),
      months: 12,
    );
    expect(future.headline, 'Starts in Jun 2028');
    expect(future.facts(money), isEmpty);
  });

  test('Plans: items by template, and saved as CSV', () {
    final course = Plan(
      name: "Master's class",
      kind: PlanKind.education,
      start: DateTime(2027, 1),
      values: {'cost': 5620, 'perTerm': 1, 'termsPerYear': 2, 'total': 10},
    );
    final item = course.items.single;
    expect(item.amount, 5620);
    expect(item.every, 6);
    expect(item.times, 10);

    final home = Plan(
      name: 'Home',
      kind: PlanKind.home,
      start: DateTime(2028, 6),
      values: {'down': 30000, 'monthly': 2900, 'rent': 2440},
    );
    expect(home.items.length, 2);
    expect(home.items[0].amount, 30000); // Once
    expect(home.items[1].amount, 460); // Every month: 2,900 − 2,440
    expect(home.items[1].every, 1);

    final saving = Plan(
      name: 'Cuts, rent',
      kind: PlanKind.monthly,
      start: DateTime(2027, 1),
      values: {'amount': -700, 'months': 0},
      on: false,
    );
    expect(saving.items.single.times, isNull); // No end

    // Saved and read back, a name with a comma included
    final back = plansFromCsv(plansToCsv([course, home, saving]));
    expect(back.length, 3);
    expect(back[0].name, "Master's class");
    expect(back[0].values['total'], 10);
    expect(back[1].kind, PlanKind.home);
    expect(back[2].name, 'Cuts, rent');
    expect(back[2].on, isFalse);
    expect(back[2].start, DateTime(2027, 1));
    expect(plansToCsv([]).trim(), planColumns.join(','));

    // The user's own numbers: saved like the Settings tab, and used
    final numbers = numbersFromCsv(
      numbersToCsv({'otherSpending': 2500, 'netPay': 3620}),
    );
    expect(numbers, {'otherSpending': 2500, 'netPay': 3620});
    final basis = ForecastBasis(
      start: DateTime(2026, 12, 24),
      startBalance: 11526,
      netPay: 3446.76,
      lastPayDate: DateTime(2026, 12, 24),
      essentials: 4257,
      otherSpending: 4503,
    );
    expect(basis.monthlyNet, closeTo(-1866.48, 0.01)); // Going down
    final mine = basis.withNumbers(numbers);
    expect(mine.otherSpending, 2500);
    expect(mine.essentials, 4257); // Not given: from the data
    expect(mine.monthlyNet, closeTo(483, 0.01)); // 7,240 − 4,257 − 2,500
  });

  test('A balance of nothing has no sign', () {
    expect(formatBalance(-0.0), r'$0.00');
    expect(formatBalance(-0.001), r'$0.00');
    expect(formatBalance(-608.84), r'−$608.84');
    expect(formatBalance(143), r'$143.00'); // A credit on the card
  });

  testWidgets('Cash flow: 6M by default, and each range has its chart', (
    tester,
  ) async {
    await pumpApp(tester);

    // The trend first: this month is already in the header
    expect(find.byType(MirroredCashFlowChart), findsOneWidget);

    // MTD: the pace chart, compared with the same days of last month.
    await tester.ensureVisible(find.text('MTD'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('MTD'));
    await tester.pumpAndSettle();
    expect(find.byType(PaceChart), findsOneWidget);
    expect(find.text('Nov 1 – 27'), findsOneWidget);
    expect(find.textContaining('vs Oct 1 – 27'), findsWidgets);

    // 3M is also a range of the net worth card: tap the Cash flow one,
    // scrolled into view first (the card sits below the fold)
    final threeMonths = find.descendant(
      of: find.byType(SegmentedButton<CashFlowRange>),
      matching: find.text('3M'),
    );
    await tester.ensureVisible(threeMonths);
    await tester.pumpAndSettle();
    await tester.tap(threeMonths);
    await tester.pumpAndSettle();
    expect(find.byType(MirroredCashFlowChart), findsOneWidget);
    // Complete months only: November (still under way) is left out.
    expect(find.textContaining('– Oct 2026'), findsOneWidget);
    expect(find.textContaining('vs prior 3 months'), findsWidgets);

    await tester.ensureVisible(find.text('7D'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('7D'));
    await tester.pumpAndSettle();
    expect(find.byType(DailyCashFlowChart), findsOneWidget);
    expect(find.text('Nov 21 – 27'), findsOneWidget);
  });

  testWidgets('MTD: dollar change from \$0; savings rate vs all of last month', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1280, 800);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    // November: $10 a day, paid $500 on Nov 20 (so Nov 1 – 3 had no income).
    // Dec 1 – 3: paid $1,000 on Dec 2, $20 a day.
    final days = [
      for (var d = 1; d <= 30; d++)
        PeriodTotals(
          start: DateTime(2026, 11, d),
          income: d == 20 ? 500 : 0,
          expense: 10,
        ),
      for (var d = 1; d <= 3; d++)
        PeriodTotals(
          start: DateTime(2026, 12, d),
          income: d == 2 ? 1000 : 0,
          expense: 20, // Unlike November, so net cash flow changes by $970
        ),
    ];
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: CashFlowCard(months: const [], days: days),
        ),
      ),
    );

    // A percent from $0 can't be worked out, so the change is in dollars.
    expect(find.text('+\$1,000.00 vs Nov 1 – 3'), findsOneWidget); // Income
    expect(find.text('+\$970.00 vs Nov 1 – 3'), findsOneWidget); // Net
    // Savings rate: Dec 1 – 3 is 94.0% (940 of 1,000); all of November is
    // 40.0% (200 of 500). Compared with the whole month, not Nov 1 – 3.
    expect(find.text('94.0%'), findsOneWidget);
    expect(find.text('+54.0 pts vs November'), findsOneWidget);
    expect(find.text('No earlier data to compare'), findsNothing);
  });

  testWidgets('Statement groups essentials, then discretionary income', (
    tester,
  ) async {
    Future<void> show(MonthDetail month) => tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: SingleChildScrollView(
            child: CashFlowStatement(
              detail: month,
              monthStart: DateTime(2026, 11),
            ),
          ),
        ),
      ),
    );

    await show(essentialsMonth());
    expect(find.textContaining('Essential expenses'), findsOneWidget);
    // What's left after essentials: a note on the discretionary line.
    expect(find.textContaining('left after essentials'), findsOneWidget);
    expect(find.textContaining('Discretionary income'), findsNothing);
    expect(find.textContaining('Discretionary spending'), findsOneWidget);
    // Folded by default: the groups inside appear when opened.
    expect(find.textContaining('Housing'), findsNothing);
    await tester.tap(find.textContaining('Essential expenses'));
    await tester.pumpAndSettle();
    expect(find.textContaining('Housing'), findsOneWidget);
    // 50/30/20 tags: needs, wants, and saved.
    expect(find.byType(RuleBadge), findsNWidgets(3));
    expect(find.text('Expenses'), findsNothing);

    // A refund in a month without its bill: money back, one sign
    await show(
      const MonthDetail(
        paychecks: [],
        startingBalance: 0,
        fixedExpenses: [],
        variableExpenses: [],
        categorySpends: [
          CategorySpend(
            ['Transportation', 'Insurance'],
            -299.47,
            planned: true,
            essential: true,
          ),
        ],
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text(r'+$299.47'), findsWidgets);
    expect(find.textContaining('−-'), findsNothing);
    expect(find.textContaining('Refund'), findsWidgets);

    // Nothing marked: the plain layout, as before.
    await show(essentialsMonth(marked: false));
    expect(find.text('Loans'), findsOneWidget);
    expect(find.text('Expenses'), findsOneWidget);
    expect(find.textContaining('Discretionary income'), findsNothing);
  });

  // A month with purchases, for "where it goes"
  Purchase bought(
    int month,
    int day,
    List<String> path,
    double amount, {
    bool essential = false,
  }) => Purchase(
    DateTime(2026, month, day),
    path,
    amount,
    label: '${path.last} $day',
    essential: essential,
  );
  MonthDetail monthOf(List<Purchase> purchases) => MonthDetail(
    paychecks: const [],
    startingBalance: 0,
    fixedExpenses: const [],
    variableExpenses: const [],
    categorySpends: [
      for (final p in purchases)
        if (p.path.first != 'Loans')
          CategorySpend(p.path, p.amount, essential: p.essential),
    ],
    loans: const [
      LoanPayment(
        'Auto loan',
        payment: 465,
        extraPrincipal: 465,
        paymentEssential: true,
      ),
    ],
    purchases: purchases,
  );
  final december = monthOf([
    bought(12, 1, ['Loans', 'Auto loan', 'Payment'], 465, essential: true),
    bought(12, 1, ['Loans', 'Auto loan', 'Extra principal'], 465),
    bought(12, 2, ['Housing', 'Rent'], 2440, essential: true),
    bought(12, 4, ['Clothing', 'Tops'], 200),
    bought(12, 5, ['Clothing', 'Tops'], 140),
    bought(12, 6, ['Clothing', 'Footwear'], 240),
    bought(12, 9, ['Clothing', 'Footwear'], -40), // A refund
  ]);
  final novemberBefore = monthOf([
    bought(11, 1, ['Loans', 'Auto loan', 'Payment'], 465, essential: true),
    bought(11, 1, ['Loans', 'Auto loan', 'Extra principal'], 465),
    bought(11, 2, ['Housing', 'Rent'], 2440, essential: true),
    bought(11, 5, ['Clothing', 'Tops'], 100),
    bought(11, 28, ['Clothing', 'Tops'], 900), // After the 10th
  ]);

  test('Biggest changes: a fair comparison, by category', () {
    // Through the 10th: November's 28th doesn't count yet. Extra principal
    // didn't change, and the essentials stay out.
    final soFar = monthChanges(december, novemberBefore, throughDay: 10)!;
    final clothing = soFar.all.single;
    expect(clothing.name, 'Clothing'); // Large purchases: one category
    expect(clothing.category, 'Clothing');
    expect((clothing.now, clothing.before, clothing.change), (540, 100, 440));
    expect((clothing.times, clothing.timesBefore), (3, 1)); // Not the refund
    expect(clothing.returned, 40);
    expect(clothing.reason, 'each one cost more');
    expect(clothing.purchases.first.amount, 240); // The largest first

    // The whole month, and nothing to compare with
    expect(monthChanges(december, novemberBefore)!.total, -460);
    expect(monthChanges(december, null), isNull);

    // Small purchases: what's inside Food, each its own way
    List<Purchase> times(int month, String name, int count, double amount) => [
      for (var day = 1; day <= count; day++)
        bought(month, day, ['Food', name], amount),
    ];
    final food = monthChanges(
      monthOf([
        ...times(12, 'Breakfast', 9, 10),
        ...times(12, 'Lunch', 2, 16),
        ...times(12, 'Coffee', 4, 6),
        ...times(12, 'Snacks', 1, 5),
      ]),
      monthOf([
        ...times(11, 'Lunch', 6, 16),
        ...times(11, 'Coffee', 8, 6),
      ]),
    )!;
    expect(food.biggest.map((c) => (c.name, c.change)), [
      ('Breakfast', 90.0),
      ('Lunch', -64.0),
      ('Coffee', -24.0),
      ('Snacks', 5.0),
    ]);
    expect(food.biggest[1].category, 'Food > Lunch');
    expect(food.biggest[1].reason, 'there were fewer purchases');
    // Up less down is the total, and so is what shows with the rest
    expect((food.wentUp, food.wentDown, food.total), (95, 88, 7));
    expect(food.restOf(food.biggest), 0); // Nothing left out
  });

  testWidgets('Biggest changes: the why, then into the plan', (tester) async {
    tester.view.physicalSize = const Size(1280, 800);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);
    final plans = MemoryPlanStore();
    final sample = sampleSnapshot();
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: CashFlowScreen(
            data: FinanceSnapshot(
              accounts: sample.accounts,
              netWorthHistory: const [],
              days: sample.days,
              monthlyTotals: sample.monthlyTotals,
              projectionMonth: sample.projectionMonth,
              projection: sample.projection,
              categories: const [
                'Clothing > Tops',
                'Food > Breakfast',
                'Food > Lunch',
              ],
              months: {
                DateTime(2026, 12): monthOf([
                  bought(12, 4, ['Clothing', 'Tops'], 250),
                  for (final day in [2, 3, 4])
                    bought(12, day, ['Food', 'Breakfast'], 12),
                  bought(12, 5, ['Food', 'Lunch'], 15),
                ]),
                DateTime(2026, 11): monthOf([
                  bought(11, 5, ['Clothing', 'Tops'], 100),
                  for (final day in [2, 3, 4, 20])
                    bought(11, day, ['Food', 'Lunch'], 16),
                ]),
              },
              updatedOn: DateTime(2026, 12, 10),
            ),
            onReload: () {},
            plans: plans,
            onOpenTarget: () {},
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    Finder inCard(String text) => find.descendant(
      of: find.byType(BiggestChanges),
      matching: find.text(text),
    );
    Future<void> tap(Finder what) async {
      await tester.ensureVisible(what);
      await tester.pumpAndSettle();
      await tester.tap(what);
      await tester.pumpAndSettle();
    }

    // The rest of the screen is still there, and this comes after Money flow
    expect(find.byType(MoneyFlowCard), findsOneWidget);
    expect(find.byType(CashFlowStatement), findsOneWidget);
    expect(
      tester.getTopLeft(find.byType(BiggestChanges)).dy,
      greaterThan(tester.getBottomLeft(find.byType(MoneyFlowCard)).dy),
    );

    // The month: 150 + 36 up, 33 down
    expect(inCard(r'You spent $153.00 more'), findsOneWidget);
    expect(inCard(r'$186.00'), findsOneWidget);
    expect(inCard(r'−$33.00'), findsOneWidget);
    expect(inCard('3 purchases, none before'), findsOneWidget);
    expect(inCard('1 purchase, 3 before'), findsOneWidget); // Not the 20th

    // A click tells the why, and the same line again goes back
    await tap(inCard('Clothing'));
    expect(inCard(r'Clothing · $250.00'), findsOneWidget);
    expect(inCard('Dec 4 · Tops 4'), findsOneWidget);
    await tap(inCard('Clothing'));
    expect(inCard(r'You spent $153.00 more'), findsOneWidget);

    // Lunch is in everyday spending: its amount changes there
    await tap(inCard('Lunch'));
    await tap(inCard(r"$64 in January's plan"));
    expect(find.text('January 2027'), findsOneWidget);
    expect(find.byKey(const ValueKey('expense-name')), findsNothing);
    expect(
      find.descendant(
        of: find.byType(PlannedSpendingCard),
        matching: find.text('Lunch'),
      ),
      findsOneWidget,
    );

    // December stays as a reference, and follows while the user types
    Finder inReference(String text) => find.descendant(
      of: find.byType(PlanReference),
      matching: find.text(text),
    );
    expect(inReference("December's biggest changes"), findsOneWidget);
    expect(inReference(r'$250.00 in December'), findsOneWidget);
    expect(inReference('Plan it'), findsNWidgets(2)); // Clothing, breakfast
    expect(inReference(r'$64.00'), findsOneWidget); // Lunch
    await tester.enterText(
      find.byKey(const ValueKey('limit-Food > Lunch')),
      '20',
    );
    await tester.pump(const Duration(milliseconds: 400)); // No Enter needed
    await tester.pumpAndSettle();
    expect(inReference(r'$20.00'), findsOneWidget);
    expect(inReference(r'+$5.00'), findsOneWidget); // 15 in December

    // Clothing is a new expense, with its category already in
    await tap(find.byTooltip('Previous month'));
    await tap(inCard('Clothing'));
    await tap(inCard('Plan it for January'));
    expect(find.text('Clothing > Tops'), findsWidgets);
    await tester.enterText(find.byKey(const ValueKey('expense-name')), 'Shirt');
    await tester.enterText(
      find.byKey(const ValueKey('expense-amount')),
      '100',
    );
    await tap(find.widgetWithText(FilledButton, 'Add'));
    final saved = (await plans.loadExpenses()).where((e) => e.isItem).single;
    expect((saved.name, saved.category), ('Shirt', 'Clothing > Tops'));
    expect(inReference(r'$100.00'), findsOneWidget);
    expect(inReference(r'−$150.00'), findsOneWidget);

    // A click on it opens the same item, not a second one
    await tap(inReference('Clothing'));
    expect(find.byKey(const ValueKey('expense-name')), findsOneWidget);
    expect(find.text('Shirt'), findsOneWidget); // In the form
    expect(find.widgetWithText(FilledButton, 'Save'), findsOneWidget);

    // The way to plan stays on top while the page scrolls

    // Back in December, it says it's planned
    await tap(find.byTooltip('Previous month'));
    await tap(inCard('Clothing'));
    expect(inCard(r"$100 in January's plan"), findsOneWidget);
    expect(inCard('Plan it for January'), findsNothing);
    await tester.ensureVisible(find.byType(CashFlowStatement));
    await tester.pumpAndSettle();
    expect(find.text('Plan January').hitTestable(), findsOneWidget);
  });

  // ============================================================
  // UNIT TESTS: check calculations with fixed inputs
  // ============================================================

  test('initialsOf returns up to two capitalized initials', () {
    expect(initialsOf('User Name'), 'UN');
    expect(initialsOf('maria lopez'), 'ML');
    expect(initialsOf('Juan Carlos Perez'), 'JC');
    expect(initialsOf('  '), '?');
  });

  test('formatDollars and formatSignedDollars', () {
    expect(formatDollars(2000), '\$2,000.00');
    expect(formatDollars(-250.75), '-\$250.75');
    expect(formatSignedDollars(929.8), '+\$929.80');
    expect(formatSignedDollars(-750), '-\$750.00');
  });

  test('percentChange, formatChange, formatPercent, formatPoints', () {
    expect(percentChange(8000, 7611), closeTo(5.11, 0.01));
    expect(percentChange(500, 0), isNull);
    expect(formatChange(-22.743), '-22.7%');
    expect(formatPercent(22.53), '22.5%');
    expect(formatPoints(-1), '-1.0 pts');
  });

  test('lastN and previousN pick the shown and comparison ranges', () {
    expect(lastN([1, 2, 3, 4, 5, 6], 2), [5, 6]);
    expect(lastN([1, 2, 3], 0), [3]);
    expect(previousN([1, 2, 3, 4, 5, 6], 2), [3, 4]);
    expect(previousN([1, 2, 3], 2), isEmpty);
  });

  test('RangeSummary totals a range and its savings rate', () {
    final summary = RangeSummary([
      PeriodTotals(start: DateTime(2026, 1), income: 1000, expense: 800),
      PeriodTotals(start: DateTime(2026, 2), income: 1000, expense: 700),
    ]);
    expect(summary.netCashFlow, 500);
    expect(summary.savingsRate, 25);
  });

  test('categoriesForDisplay: largest first, at most 5 named, Other last', () {
    final result = categoriesForDisplay(const [
      CategoryTotal('Other', 100),
      CategoryTotal('Food', 300),
      CategoryTotal('Housing', 900),
      CategoryTotal('Auto', 300),
      CategoryTotal('Gym', 50),
      CategoryTotal('Pets', 40),
      CategoryTotal('Books', 20),
    ]);
    expect(result.map((c) => c.name).toList(), [
      'Housing',
      'Auto',
      'Food',
      'Gym',
      'Pets',
      'Other',
    ]);
    expect(result.last.amount, 120);
  });

  test('Net worth is assets minus liabilities', () {
    const accounts = [
      AccountBalance('Checking', 12097.53),
      AccountBalance('Cash', 145.00),
      AccountBalance('Car loan', 22815.10, isLiability: true),
      AccountBalance('Credit card', 0, isLiability: true),
    ];
    expect(netWorthOf(accounts), closeTo(-10572.57, 0.001));
  });

  test('Available now and asset groups: cash apart from long-term money', () {
    const accounts = [
      AccountBalance('Checking', 12000, kind: 'checking'),
      AccountBalance('Cash', 100, kind: 'cash'),
      AccountBalance('Savings', 500, kind: 'savings'),
      AccountBalance('HSA', 3800, kind: 'hsa'),
      AccountBalance('401(k)', 86000, kind: 'retirement'),
      AccountBalance('Card', 250, isLiability: true, kind: 'credit card'),
      AccountBalance('Car loan', 22000, isLiability: true, kind: 'loan'),
    ];
    // Checking + cash − card. Savings and the car loan don't count.
    expect(availableNow(accounts), closeTo(11850, 0.001));

    final groups = assetsByGroup(accounts);
    expect(groups.keys, [AssetGroup.cash, AssetGroup.hsa, AssetGroup.retirement]);
    expect(groups[AssetGroup.cash], closeTo(12600, 0.001)); // + savings
    expect(groups[AssetGroup.retirement], 86000);

    // Accessible: checking + cash + savings − card. Locked: HSA + 401(k).
    expect(accessibleOf(accounts), closeTo(12350, 0.001));
    expect(moneyIn(MoneyGroup.locked, accounts), 89800);
    expect(moneyIn(MoneyGroup.owed, accounts), 22000); // The loan only
    // The three add up to net worth.
    expect(
      accessibleOf(accounts) +
          moneyIn(MoneyGroup.locked, accounts) -
          moneyIn(MoneyGroup.owed, accounts),
      closeTo(netWorthOf(accounts), 0.001),
    );
  });

  testWidgets('Net worth card: the pills switch the range and the line', (
    tester,
  ) async {
    await pumpApp(tester);

    // The pills, found inside their own group (3M is also a Cash flow range)
    Finder range(String label) => find.descendant(
      of: find.byKey(const ValueKey('trend-range')),
      matching: find.text(label),
    );
    Finder measure(String label) => find.descendant(
      of: find.byKey(const ValueKey('trend-measure')),
      matching: find.text(label),
    );
    bool selected(Finder label) => tester
        .widget<ChoiceChip>(
          find.ancestor(of: label, matching: find.byType(ChoiceChip)),
        )
        .selected;

    // Below the story: bring the card into view
    await tester.ensureVisible(find.text('Where I stand'));
    await tester.pumpAndSettle();
    expect(selected(measure('Net worth')), isTrue); // By default
    await tester.tap(measure('Accessible'));
    await tester.pumpAndSettle();
    expect(selected(measure('Accessible')), isTrue);
    expect(selected(measure('Net worth')), isFalse);

    // Clicking a figure draws it too: the Net worth figure, not its pill
    await tester.tap(find.text('Net worth').first);
    await tester.pumpAndSettle();
    expect(selected(measure('Net worth')), isTrue);
    await tester.tap(measure('Accessible'));
    await tester.pumpAndSettle();

    await tester.tap(range('All'));
    await tester.pumpAndSettle();
    expect(find.textContaining('since Dec 2025'), findsNWidgets(2));

    await tester.tap(range('3M'));
    await tester.pumpAndSettle();
    expect(find.textContaining('past 3 months'), findsNWidgets(2));
  });

  test('Vital signs: measured from the data, or what they need', () {
    expect(medianOf([4200, 6600, 3900, 4600]), 4400); // Even count: middle two
    expect(medianOf([3, 1, 2]), 2);
    expect(medianOf([]), isNull);

    final signs = vitalSigns(sampleSnapshot());
    expect(signs.length, 8);
    expect(
      [for (final p in Pillar.values) signs.where((s) => s.pillar == p).length],
      [2, 2, 2, 2], // Two per pillar
    );
    VitalSign named(String name) => signs.firstWhere((s) => s.name == name);

    // No card interest in the sample: green
    expect(named('Card interest').value, 0);
    expect(named('Card interest').status, SignStatus.good);
    // What can't be measured yet says what it needs
    expect(named('Retirement on track').status, SignStatus.unknown);
    expect(named('Retirement on track').needs, 'Needs your age');
    expect(named('Credit score').needs, 'Add it to the Credit tab');

    // How values read
    String read(double? v, SignUnit u) => VitalSignTile.format(
      VitalSign(
        pillar: Pillar.save,
        name: 'x',
        status: SignStatus.good,
        benchmark: '',
        explain: '',
        value: v,
        unit: u,
      ),
    );
    expect(read(2.93, SignUnit.months), '2.9 months');
    expect(read(119.58, SignUnit.dollars), '\$119.58');
    expect(read(12.44, SignUnit.percent), '12.4%');
    expect(read(null, SignUnit.percent), '—');
    expect(read(746, SignUnit.points), '746');
  });

  test('Health status: level, verdict, and a score only from 6 signs', () {
    VitalSign sign(String name, SignStatus status) => VitalSign(
      pillar: Pillar.spend,
      name: name,
      status: status,
      benchmark: '',
      explain: '',
    );

    // Four measured: 0 + 0 + 100 + 100 → 50, Coping; no score yet
    final four = healthStatus([
      sign('Card interest', SignStatus.act),
      sign('Emergency fund', SignStatus.act),
      sign('Savings rate', SignStatus.good),
      sign('Debt-to-income', SignStatus.good),
      sign('Credit score', SignStatus.unknown),
    ]);
    expect(four.level, HealthLevel.coping);
    expect(four.measured, 4);
    expect(four.total, 5);
    expect(four.score, isNull);
    expect(
      four.verdict,
      'Card interest and emergency fund need attention; '
      'savings rate and debt-to-income look healthy.',
    );

    // Six measured, all good: Healthy, with a score
    final six = healthStatus([
      for (var i = 0; i < 6; i++) sign('Sign $i', SignStatus.good),
    ]);
    expect(six.level, HealthLevel.healthy);
    expect(six.score, 100);

    // One watch alone: 50 → Coping, "is worth watching"
    final watch = healthStatus([sign('Emergency fund', SignStatus.watch)]);
    expect(watch.verdict, 'Emergency fund is worth watching.');

    // Nothing measured
    expect(
      healthStatus([sign('Credit score', SignStatus.unknown)]).level,
      HealthLevel.unknown,
    );
  });

  test('Forecast: plan items, paychecks, balance and outlook', () {
    // A class every 6 months from January, 3 times
    final cls = PlanItem(
      label: 'Class',
      amount: 5620,
      start: DateTime(2027, 1),
      every: 6,
      times: 3,
    );
    expect(cls.amountIn(DateTime(2026, 12)), 0); // Before it starts
    expect(cls.amountIn(DateTime(2027, 1)), 5620);
    expect(cls.amountIn(DateTime(2027, 4)), 0);
    expect(cls.amountIn(DateTime(2027, 7)), 5620);
    expect(cls.amountIn(DateTime(2028, 7)), 0); // After 3 times
    final once = PlanItem(label: 'Car', amount: 3000, start: DateTime(2027, 3));
    expect(once.amountIn(DateTime(2027, 3)), 3000);
    expect(once.amountIn(DateTime(2027, 4)), 0);

    final basis = ForecastBasis(
      start: DateTime(2026, 12, 24),
      startBalance: 11000,
      netPay: 3000,
      lastPayDate: DateTime(2026, 12, 24),
      essentials: 4000,
      otherSpending: 2000,
    );
    // Every 14 days from Dec 24: April and September 2027 have 3 paychecks
    expect(basis.paychecksIn(DateTime(2027, 1)), 2);
    expect(basis.paychecksIn(DateTime(2027, 4)), 3);
    expect(basis.paychecksIn(DateTime(2027, 9)), 3);

    // As you're going: +6,000 − 6,000 = 0 in a 2-paycheck month
    final asIs = forecast(basis, months: 4);
    expect(asIs.first.month, DateTime(2027, 1));
    expect(asIs.first.balance, 11000);
    expect(asIs[3].balance, 14000); // April: a third paycheck
    expect(asIs.first.monthsCovered, closeTo(2.75, 0.001));

    // With the class in January and July: 5,380, then 8,380 after April's
    // third paycheck, then 2,760 in July: under 1 month → Risky
    final withClass = forecast(basis, plan: [cls], months: 12);
    expect(withClass.first.balance, 5380);
    final summary = ForecastSummary.of(withClass);
    expect(summary.lowest.month, DateTime(2027, 7));
    expect(summary.lowest.balance, 2760);
    expect(summary.outlook, Outlook.risky);
    expect(summary.threeMonths, isNull); // Never back to 12,000 in a year

    // A saving (negative amount) raises the balance
    final cut = PlanItem(
      label: 'Cuts',
      amount: -1000,
      start: DateTime(2027, 1),
      every: 1,
    );
    final withCut = forecast(basis, plan: [cut], months: 2);
    expect(withCut[1].balance, 13000);
    expect(ForecastSummary.of(withCut).threeMonths, DateTime(2027, 1)); // 12,000

    // A raise of 10% from February: +600 in a 2-paycheck month
    final raise = Plan(
      name: 'Raise',
      kind: PlanKind.payChange,
      start: DateTime(2027, 2),
      values: {'amount': 10, 'unit': 1},
    );
    final withRaise = forecast(basis, plan: raise.items, months: 4);
    expect(withRaise[0].balance, 11000); // January: before it starts
    expect(withRaise[1].balance, 11600); // February: 2 × 3,000 × 10%
    // March +600, then April: a third paycheck and 3 × 300 from the raise
    expect(withRaise[3].balance, 11600 + 600 + 3000 + 900);
    // $200 more per paycheck: counted 3 times in April
    final perCheck = Plan(
      name: 'Raise',
      kind: PlanKind.payChange,
      start: DateTime(2027, 4),
      values: {'amount': 200, 'unit': 0},
    );
    expect(
      forecast(basis, plan: perCheck.items, months: 4)[3].balance,
      11000 + 3000 + 600,
    );

    // Running out of money
    final broke = forecast(
      basis,
      plan: [PlanItem(label: 'Big', amount: 20000, start: DateTime(2027, 2))],
      months: 3,
    );
    expect(ForecastSummary.of(broke).outlook, Outlook.notPossible);
  });

  test('Typical month: one-time purchases and extra principal left out', () {
    final month = MonthDetail(
      paychecks: const [],
      startingBalance: 0,
      fixedExpenses: const [],
      variableExpenses: const [],
      extraDebtPayment: 465,
      categorySpends: const [
        CategorySpend(['Clothing', 'Tops'], 1200),
        CategorySpend(['Food', 'Groceries'], 700, essential: true),
      ],
      loans: const [
        LoanPayment(
          'Auto loan',
          payment: 465,
          extraPrincipal: 465,
          paymentEssential: true,
        ),
      ],
      oneTimePurchases: [OneTimePurchase(DateTime(2026, 9, 19), 'Huckberry', 805)],
    );
    // Discretionary: loans 930 + spending 1,900 − essentials 1,165 = 1,665
    expect(month.discretionarySpendTotal, 1665);
    // Typical: 1,665 − 465 extra principal − 805 one-time = 395
    expect(month.typicalOtherSpending, 395);
    expect(month.oneTimeTotal, 805);
  });

  test('Forecast headline: "At this pace you\'ll" and the next milestone', () {
    ForecastBasis basis(double start, double other) => ForecastBasis(
      start: DateTime(2026, 12, 24),
      startBalance: start,
      netPay: 3000,
      lastPayDate: DateTime(2026, 12, 24),
      essentials: 4000,
      otherSpending: other,
    );
    // Growing from 2.75 months: the 3-month net is next
    final up = basis(11000, 1000);
    expect(
      forecastHeadline(forecast(up), up),
      "At this pace you'll reach a 3-month emergency fund in January 2027.",
    );
    // Spending down: below 1 month in January, out of money in March.
    // Running out is the bigger risk, so the headline names it.
    final down = basis(5000, 4000);
    expect(
      forecastHeadline(forecast(down), down),
      "At this pace you'll run out of money in March 2027.",
    );
    // Within 2 months it doesn't run out: below 1 month is the risk
    expect(
      forecastHeadline(forecast(down, months: 2), down),
      "At this pace you'll fall below 1 month of essentials in January 2027.",
    );
    // Flat at 2.75 months: stays below 3
    final flat = basis(11000, 2000);
    expect(
      forecastHeadline(forecast(flat, months: 3), flat, within: 'the next year'),
      "At this pace you'll stay below a 3-month emergency fund for the next year.",
    );
    // This month comes first: it can get there by itself
    final soon = flat.withNumbers(const {}, restOfMonth: 1500);
    expect(soon.endOfMonth, 12500);
    expect(forecast(soon).first.balance, forecast(flat).first.balance + 1500);
    expect(
      forecastHeadline(forecast(soon), soon),
      "At this pace you'll reach a 3-month emergency fund in December 2026.",
    );
  });

  test('Tracking: ahead or behind the saved forecast, saved as CSV', () {
    final t = Tracking(
      started: DateTime(2026, 12, 23),
      expected: {
        DateTime(2027, 1): 11800,
        DateTime(2027, 2): 12100,
        DateTime(2027, 3): 12400,
      },
    );
    expect(t.latestCheck({}), isNull); // Nothing to compare yet
    final behind = t.latestCheck({
      DateTime(2027, 1): 12000,
      DateTime(2027, 2): 11460,
    });
    expect(behind!.month, DateTime(2027, 2));
    expect(behind.difference, -640); // Behind by $640 in February
    expect(t.latestCheck({DateTime(2027, 1): 12000})!.difference, 200);

    final back = trackingFromCsv(trackingToCsv(t))!;
    expect(back.started, DateTime(2026, 12, 23));
    expect(back.expected, t.expected);
    expect(back.discretionaryTarget, isNull);

    // With a discretionary target, saved and read back
    final withTarget = Tracking(
      started: t.started,
      expected: t.expected,
      discretionaryTarget: 2000,
    );
    expect(trackingFromCsv(trackingToCsv(withTarget))!.discretionaryTarget, 2000);

    // Pace: $1,000 by Dec 10 → $3,100 by Dec 31
    expect(paceFor(1000, DateTime(2026, 12, 10)), closeTo(3100, 0.001));
    expect(trackingFromCsv('nonsense'), isNull);
  });

  test('Tracking: the plan, its targets, why, and the history', () {
    final basis = ForecastBasis(
      start: DateTime(2026, 12, 24),
      startBalance: 11000,
      netPay: 3000,
      lastPayDate: DateTime(2026, 12, 24),
      essentials: 4000,
      otherSpending: 2000, // Nothing left over in a 2-paycheck month
    );
    final cuts = Plan(
      name: 'Cuts',
      kind: PlanKind.monthly,
      start: DateTime(2027, 2),
      values: {'amount': -500},
    ).items;

    // From January 1, for 12 months
    final t = Tracking.commit(basis, from: DateTime(2027, 1), plan: cuts);
    expect(t.started, DateTime(2027, 1, 1));
    expect(t.startBalance, 11000);
    expect(t.expected.length, 12);
    expect(t.expected[DateTime(2027, 1)], 11000);
    expect(t.expected[DateTime(2027, 2)], 11500); // The cuts
    expect(t.discretionaryIn(DateTime(2027, 1)), 2000);
    expect(t.discretionaryIn(DateTime(2027, 2)), 1500); // With the cuts

    // A month under way can't be the start: it moves to the next one
    expect(
      Tracking.commit(basis, from: DateTime(2026, 12)).started,
      DateTime(2027, 1, 1),
    );

    // From March: it begins with February's expected balance
    final later = Tracking.commit(basis, from: DateTime(2027, 3), plan: cuts);
    expect(later.startBalance, 11500);
    expect(later.expected.length, 12);

    // What happened before January 1 isn't judged: December ended $400
    // lower than assumed, January held its ground → on plan
    expect(
      t.latestCheck({
        DateTime(2026, 12): 10600,
        DateTime(2027, 1): 10600,
      })!.difference,
      0,
    );

    // Why: no paychecks recorded, essentials 400 over, discretionary 200
    final january = MonthDetail(
      paychecks: const [],
      startingBalance: 0,
      fixedExpenses: const [],
      variableExpenses: const [],
      categorySpends: const [
        CategorySpend(['Housing', 'Rent'], 4400, essential: true),
        CategorySpend(['Clothing', 'Tops'], 2200),
      ],
    );
    expect(
      t.reasons(DateTime(2027, 1), -6500, {DateTime(2027, 1): january}),
      [
        ('Take-home', -6000.0),
        ('Essentials', -400.0),
        ('Discretionary', -200.0),
        ('Other', 100.0),
      ],
    );

    // Ended on March 10: January and February count, March doesn't
    final past = t.endedOn(DateTime(2027, 3, 10));
    final check = past.latestCheck({
      DateTime(2027, 1): 11200,
      DateTime(2027, 2): 11300,
      DateTime(2027, 3): 9000,
    })!;
    expect((check.month, check.difference), (DateTime(2027, 2), -200.0));
    final score = past.discretionaryScore({
      DateTime(2026, 12): 2400, // Before it started
      DateTime(2027, 1): 1900, // On target
      DateTime(2027, 2): 1600, // Over: 1,500 with the cuts
      DateTime(2027, 3): 100, // Unfinished when it ended
    });
    expect((score.onTarget, score.months), (1, 2));

    // The history: saved and read back, in order
    final back = trackingHistoryFromCsv(trackingHistoryToCsv([past, later]));
    expect(back.length, 2);
    expect(back[0].ended, DateTime(2027, 3, 10));
    expect(back[0].startBalance, 11000);
    expect(back[0].targets[DateTime(2027, 1)]!.takeHome, 6000);
    expect(back[0].discretionaryIn(DateTime(2027, 2)), 1500);
    expect(back[1].started, DateTime(2027, 3));
    expect(back[1].ended, isNull);
  });

  testWidgets('Notices: one slim line, and the list on a click', (tester) async {
    Future<void> show(List<String> notices) => tester.pumpWidget(
      MaterialApp(home: Scaffold(body: DataNotices(notices: notices))),
    );
    await show(['No balance yet for: Savings']);
    expect(find.text('No balance yet for: Savings'), findsOneWidget);

    await show(['First', 'Second']);
    expect(find.text('First'), findsNothing);
    await tester.tap(find.text('2 things to check in your data'));
    await tester.pumpAndSettle();
    expect(find.text('First'), findsOneWidget);
    expect(find.text('Second'), findsOneWidget);
  });

  test('Roadmap: the stops, what is next, and where today is', () {
    final basis = ForecastBasis(
      start: DateTime(2026, 12, 24),
      startBalance: 11000,
      netPay: 3000,
      lastPayDate: DateTime(2026, 12, 24),
      essentials: 4000,
      otherSpending: 1000, // +1,000 in a 2-paycheck month
    );
    final months = forecast(basis, months: 36);
    final today = DateTime(2026, 12, 24);
    final goals = starterGoals(4000, today);
    List<RoadStop> path(List<Goal> goals) => roadmapOf(
      basis,
      months,
      goalStatuses(goals, 11000, months),
    );

    final stops = path(goals);
    expect(stops.map((s) => s.label), [
      '1 month',
      'Employer match',
      'High-interest debt',
      '3 months',
      '6 months',
      'Your goals',
      'Invest',
    ]);
    expect(stops[0].state, StopState.done); // 11,000 of 4,000
    // Not confirmed yet: they don't hide the next real step
    expect(stops[1].state, StopState.unknown);
    expect(stops[2].state, StopState.unknown);
    expect(nextStop(stops), 3);
    expect(stops[3].amount, 12000);
    expect(stops[3].reached, DateTime(2027, 1));
    expect(stops[3].status!.goal.by, DateTime(2027, 6)); // Its goal's date
    expect(stops[5].state, StopState.suggested);
    // 7,000 of the 8,000 between 1 month and 3 months, three stops apart
    expect(roadPosition(stops, 11000), closeTo(3 * 7 / 8, 0.0001));

    // A goal chosen for the path has its stop
    final mine = path([
      ...goals,
      Goal(name: 'Trip', target: 3000, by: DateTime(2028, 6)),
    ]);
    expect(mine[5].label, 'Trip');
    expect(mine[5].amount, 27000); // On top of the 6 months
    expect(mine[6].label, 'Invest'); // No empty place now

    // One that's only listed: no stop, and nothing taken from the next one
    final listed = [
      ...goals,
      Goal(name: 'Boat', target: 9000, by: DateTime(2028), onPath: false),
      Goal(name: 'Trip', target: 3000, by: DateTime(2028, 6)),
    ];
    final chosen = path(listed);
    expect(chosen.any((s) => s.label == 'Boat'), isFalse);
    expect(chosen[5].amount, 27000);
    // What it would take if it were added
    expect(goalStatuses(listed, 11000, months)[2].cumulative, 33000);
    // Saved and read back; files from before have every goal on the path
    final saved = goalsFromCsv(goalsToCsv(listed));
    expect(saved.map((g) => g.onPath), [true, true, false, true]);
    expect(saved[2].by, DateTime(2028));

    // An emergency goal of another size: a stop of its own, never lost
    final odd = path([
      Goal(name: 'Emergency fund: 9 months', target: 36000, by: DateTime(2029)),
    ]);
    expect(odd[4].label, '6 months');
    expect(odd[5].label, 'Emergency fund: 9 months');
    expect(odd[5].stage, RoadStage.protect);

    // The match and the debt, once confirmed
    List<StopState> confirmed(double share, bool debt) => [
      for (final s in roadmapOf(
        basis,
        months,
        const [],
        contributing: share,
        matchPercent: 6,
        highInterestDebt: debt,
      ))
        if (s.check != null) s.state,
    ];
    expect(confirmed(6, false), [StopState.done, StopState.done]);
    expect(confirmed(3, true), [StopState.ahead, StopState.ahead]);

    // Goals saved with the old name get the standard one
    final old = goalsFromCsv('Name,Target,By\nSafety net: 3 months,13792,2027-06');
    expect(old.single.name, 'Emergency fund: 3 months');
    expect(isEmergencyGoal(old.single), isTrue);
  });

  test('Goals: in priority order, against the forecast', () {
    final basis = ForecastBasis(
      start: DateTime(2026, 12, 24),
      startBalance: 11000,
      netPay: 3000,
      lastPayDate: DateTime(2026, 12, 24),
      essentials: 4000,
      otherSpending: 1000, // +1,000 in a 2-paycheck month (April: +4,000)
    );
    final months = forecast(basis, months: 12);
    final goals = [
      Goal(name: 'Safety net', target: 12000, by: DateTime(2027, 3)),
      Goal(name: 'Class', target: 5620, by: DateTime(2027, 5)),
    ];
    final st = goalStatuses(goals, 11000, months);

    // Goal 1: 11,000 of 12,000 today; 12,000 in January → on track
    expect(st[0].progress, closeTo(11000 / 12000, 0.0001));
    expect(st[0].reached, DateTime(2027, 1));
    expect(st[0].onTrack, isTrue);
    expect(st[0].monthly, closeTo(1000 / 3, 0.01)); // 3 months to March

    // Goal 2 comes on top: 17,620 in all. By May the forecast has
    // 11,000 + 1,000 × 4 + 4,000 (April) = 19,000 → on track
    expect(st[1].cumulative, 17620);
    expect(st[1].progress, 0); // Accessible today all goes to goal 1
    expect(st[1].onTrack, isTrue);

    // A goal too soon: short at its date
    final soon = goalStatuses(
      [Goal(name: 'Big', target: 20000, by: DateTime(2027, 2))],
      11000,
      months,
    ).single;
    expect(soon.onTrack, isFalse);
    expect(soon.shortBy, 20000 - 13000);
    // The way out: 3,500 more a month, or the month it gets there
    expect(soon.extra, 7000 / 2);
    // April: 18,000; May: 19,000; June: 20,000
    expect(soon.reached, DateTime(2027, 6));

    // Saved and read back, a quoted name included
    final back = goalsFromCsv(
      goalsToCsv([...goals, Goal(name: 'Trip, Japan', target: 4000, by: DateTime(2028, 4))]),
    );
    expect(back.length, 3);
    expect(back[2].name, 'Trip, Japan');
    expect(back[2].by, DateTime(2028, 4));
    expect(back[1].target, 5620);

    // The standard goals, and suggestions for the ones not added yet
    final standard = standardGoals(4000, DateTime(2026, 12, 24));
    expect(standard.map((g) => g.name), [
      'Emergency fund: 3 months',
      'Emergency fund: to 6 months',
      'Irregular expenses',
      'Education fund',
      'Home down payment',
    ]);
    expect(
      suggestedGoals(standard.take(2).toList(), 4000, DateTime(2026, 12, 24))
          .map((g) => g.name),
      ['Irregular expenses', 'Education fund', 'Home down payment'],
    );

    // The starting goals: the emergency fund, in two steps
    final starters = starterGoals(4000, DateTime(2026, 12, 24));
    expect(starters.map((g) => g.target), [12000, 12000]);
  });

  test('Drivers: where discretionary goes, largest first', () {
    final month = MonthDetail(
      paychecks: const [],
      startingBalance: 0,
      fixedExpenses: const [],
      variableExpenses: const [],
      categorySpends: const [
        CategorySpend(['Clothing', 'Tops'], 900),
        CategorySpend(['Food', 'Coffee Shops'], 120),
        CategorySpend(['Food', 'Groceries'], 700, essential: true), // Not it
      ],
      loans: const [
        LoanPayment(
          'Auto loan',
          payment: 465,
          extraPrincipal: 465,
          paymentEssential: true,
        ),
      ],
    );
    final data = sampleSnapshot();
    final basis = forecastBasis(
      FinanceSnapshot(
        accounts: data.accounts,
        netWorthHistory: data.netWorthHistory,
        months: {DateTime(2026, 10): month},
        monthlyTotals: data.monthlyTotals,
        days: data.days,
        projectionMonth: data.projectionMonth,
        projection: data.projection,
        updatedOn: DateTime(2026, 11, 27),
      ),
      months: 1,
    );
    expect(basis.discretionaryTop, [
      ('Clothing > Tops', 900.0),
      ('Loans > Auto loan > Extra principal', 465.0),
      ('Food > Coffee Shops', 120.0),
    ]);
  });

  test('Trend scale: round steps of 1, 2 or 5', () {
    expect(NetWorthTrend.niceStep(3300), 5000);
    expect(NetWorthTrend.niceStep(1800), 2000);
    expect(NetWorthTrend.niceStep(700), 1000);
    expect(NetWorthTrend.niceStep(0), 1);
  });

  test('Paycheck: take-home is gross minus all deductions', () {
    final check = testPaychecks.last;
    expect(check.totalFor(PayGroup.taxes), closeTo(1449.91, 0.001));
    expect(check.totalFor(PayGroup.insurance), closeTo(53.83, 0.001));
    expect(check.totalFor(PayGroup.hsa), closeTo(462.50, 0.001));
    expect(check.netPay, closeTo(3687.61, 0.001));
    expect(check.itemsIn(PayGroup.hsa).length, 1); // HSA $462.50
    expect(check.itemsIn(PayGroup.retirement), isEmpty); // $0 401(k) skipped
  });

  test('Each paycheck is stored separately, so totals match to the cent', () {
    expect(testMonth.grossIncome, closeTo(11307.69, 0.001));
    expect(testMonth.income, closeTo(7375.21, 0.001));

    // Deduction items are added up across both paychecks.
    final taxes = testMonth.deductionItems(PayGroup.taxes);
    expect(taxes.first.name, 'Federal income tax');
    expect(taxes.first.amount, closeTo(1599.40, 0.001));
  });

  test('Essentials: discretionary income is take-home minus must-pays', () {
    final month = essentialsMonth();
    expect(month.hasEssentials, isTrue);
    expect(month.essentialTotal, closeTo(2000 + 400 + 465, 0.001));
    expect(month.discretionaryIncome, closeTo(month.income - 2865, 0.001));
    // Coffee + extra principal are choices.
    expect(month.discretionarySpendTotal, closeTo(50 + 200, 0.001));
    expect(essentialsMonth(marked: false).hasEssentials, isFalse);
  });

  test('50/30/20: needs, wants, and savings of after-tax income', () {
    final m = essentialsMonth();
    final insurance = m.payGroupTotal(PayGroup.insurance);
    expect(m.needsTotal, closeTo(m.essentialTotal + insurance, 0.001));
    expect(m.wantsTotal, closeTo(50, 0.001)); // Coffee; extra principal saves
    // Savings is the rest: 401(k), HSA, extra principal, cash kept.
    expect(
      m.needsTotal + m.wantsTotal + m.savingsTotal + m.transfersTotal,
      closeTo(m.afterTaxIncome, 0.001),
    );
  });

  test('Under the headline: how far the goal is, and what a month does', () {
    String line(double adds, double today) => storyLine(
      month: 'January',
      adds: adds,
      today: today,
      next: const RoadStop(
        stage: RoadStage.protect,
        name: '3-month emergency fund',
        label: '3 months',
        state: StopState.ahead,
        amount: 12800,
      ),
    );
    expect(
      line(1700, 10900),
      r'$1,900 to go. January brings you $1,700 closer',
    );
    expect(line(1700, 11500), r'$1,300 to go. January gets you there');
    expect(
      line(-300, 11000),
      r'$1,800 to go. January takes $300 from your savings',
    );
    expect(line(0, 11000), r'$1,800 to go');
    // Never reads as reached before it is
    expect(formatMonthsCovered(2.96), '2.9');
    expect(formatMonthsCovered(3), '3.0');
  });

  test('Money path: the next goal is the roadmap\'s next stop', () {
    final path = MoneyPath.of(sampleSnapshot());
    expect(path.next, same(path.stops[nextStop(path.stops)!]));
  });

  test('Emergency fund: Vital signs count the months as Projection does', () {
    final data = sampleSnapshot();
    final path = MoneyPath.of(data, numbers: {'essentials': 5000});
    final sign = vitalSigns(
      data,
      essentials: path.basis.essentials,
    ).firstWhere((s) => s.name == 'Emergency fund');
    expect(sign.value, closeTo(path.basis.startBalance / 5000, 0.001));
  });

  test('Planned month: the same numbers for every screen', () {
    final data = sampleSnapshot();
    final december = DateTime(2026, 12);
    final plain = PlannedMonth.of(data, december);
    expect(plain.target, isNull); // Nothing tracked
    expect(plain.left, isNull);

    final planned = PlannedMonth.of(
      data,
      december,
      expenses: [
        PlannedExpense(
          name: 'Gift',
          category: 'Gifts > Family',
          amount: 100,
          month: december,
        ),
        PlannedExpense(
          name: 'Another month',
          category: 'Gifts > Family',
          amount: 900,
          month: DateTime(2027, 1),
        ),
      ],
    );
    expect(planned.items, 1);
    expect(planned.total, closeTo(planned.everyday + 100, 0.01));
    expect(planned.keep, closeTo(plain.keep - 100, 0.01));
  });

  test('Money flow: Loans as before; only Expenses is split', () {
    final month = essentialsMonth();
    final steps = cashFlowSteps(month);
    expect(
      steps.map((s) => s.label),
      containsAllInOrder(['Take-home', 'Loans', 'Expenses']),
    );
    final loans = steps.singleWhere((s) => s.label == 'Loans');
    expect(loans.amount, closeTo(465 + 200, 0.001));
    expect(loans.essentialPart, 0); // Not split
    expect(loans.allRequired, isFalse); // Some of it is extra principal
    final expenses = steps.singleWhere((s) => s.label == 'Expenses');
    expect(expenses.amount, closeTo(2000 + 400 + 50, 0.001));
    expect(expenses.essentialPart, closeTo(2000 + 400, 0.001)); // Rent, groceries

    // Nothing marked: no split.
    final plain = cashFlowSteps(essentialsMonth(marked: false));
    expect(plain.every((s) => s.essentialPart == 0), isTrue);
  });

  test('Money flow: every bar opens to parts that add up to it', () {
    for (final step in cashFlowSteps(essentialsMonth())) {
      if (step.parts.isEmpty) continue; // A balance
      expect(sumOf(step.parts), closeTo(step.amount, 0.001));
      expect(sumOf(step.essentialParts), closeTo(step.essentialPart, 0.001));
    }
  });

  test('Cash flow summary: a month under way compares the same days', () {
    MonthDetail month(List<Purchase> purchases) {
      final essential = purchases.where((p) => p.essential);
      final other = purchases.where((p) => !p.essential);
      return MonthDetail(
        paychecks: const [],
        startingBalance: 1000,
        fixedExpenses: const [],
        variableExpenses: [
          for (final p in purchases) CategoryTotal(p.path.first, p.amount),
        ],
        categorySpends: [
          for (final p in essential)
            CategorySpend(p.path, p.amount, essential: true),
          for (final p in other) CategorySpend(p.path, p.amount),
        ],
        purchases: purchases,
      );
    }

    final november = month([
      Purchase(DateTime(2026, 11, 5), const ['Rent'], 900, essential: true),
      Purchase(DateTime(2026, 11, 8), const ['Clothing'], 100),
      Purchase(DateTime(2026, 11, 28), const ['Clothing'], 400),
    ]);
    final december = month([
      Purchase(DateTime(2026, 12, 5), const ['Rent'], 900, essential: true),
      Purchase(DateTime(2026, 12, 9), const ['Clothing'], 250),
    ]);

    // Through the 10th: the 28th doesn't count yet, and rent didn't change
    final soFar = CashFlowSummary.of(december, before: november, throughDay: 10);
    expect(soFar.net, closeTo(-1150, 0.001));
    expect(soFar.moneyOut, closeTo(1150, 0.001));
    expect(soFar.changes.single.name, 'Discretionary');
    expect(soFar.changes.single.amount, closeTo(150, 0.001));
    expect(soFar.changes.single.helped, isFalse);

    // The whole month: less than November
    final whole = CashFlowSummary.of(december, before: november);
    expect(whole.changes.single.amount, closeTo(-250, 0.001));
    expect(whole.changes.single.helped, isTrue);

    // Always in the order money moves: take-home first, whatever its size
    MonthDetail paid(List<Paycheck> checks, double groceries) => MonthDetail(
      paychecks: checks,
      startingBalance: 0,
      fixedExpenses: const [],
      variableExpenses: [CategoryTotal('Food', groceries)],
      categorySpends: [
        CategorySpend(const ['Food', 'Groceries'], groceries, essential: true),
      ],
    );
    final ordered = CashFlowSummary.of(
      paid(testPaychecks, 9000),
      before: paid([testPaychecks.first], 100),
    );
    expect(ordered.changes.map((c) => c.name), ['Take-home', 'Essentials']);
  });

  group('Closing a month', () {
    final january = DateTime(2027);
    PlannedExpense plan(String name, String category, double amount) =>
        PlannedExpense(
          name: name,
          category: category,
          amount: amount,
          month: january,
        );
    Purchase bought(String label, List<String> path, double amount) =>
        Purchase(DateTime(2027, 1, 9), path, amount, label: label);

    test('everyday, the items, and what nobody planned', () {
      final purchases = [
        bought('Lunch', const ['Food', 'Lunch'], 40),
        bought('Coffee', const ['Food', 'Coffee'], 10),
        bought('Boots', const ['Clothing', 'Footwear'], 210),
        bought('Jacket', const ['Clothing', 'Outerwear'], 300),
        bought('Jacket (refund)', const ['Clothing', 'Outerwear'], -100),
      ];
      final items = [
        plan('Boots', 'Clothing > Footwear', 200),
        plan('Oil change', 'Transportation > Maintenance', 90),
      ];
      final detail = MonthDetail(
        paychecks: const [],
        startingBalance: 1000,
        fixedExpenses: const [],
        variableExpenses: const [CategoryTotal('All', 460)],
        categorySpends: [
          for (final p in purchases) CategorySpend(p.path, p.amount),
        ],
        purchases: purchases,
      );
      final placed = placeExpenses(
        items,
        everyday: 70,
        target: 500,
        actual: detail,
        ended: true,
      );
      final month = PlannedMonth(
        month: january,
        expenses: items,
        estimate: const EverydayEstimate(amount: 70),
        placed: placed,
        everydayPlanned: 70,
        target: 500,
        detail: detail,
      );
      expect(month.total, closeTo(460, 0.001)); // Only what was paid
      expect(month.left, closeTo(40, 0.001));

      final closing = MonthClosing.of(month);
      expect(closing.everyday, closeTo(50, 0.001));
      expect(closing.unplanned, closeTo(200, 0.001)); // The jacket, less refund
      expect(closing.unplannedNames, ['Jacket']);
      expect(closing.pending.single.expense!.name, 'Oil change');
    });

    test('a month looks back at the one before it, once complete', () {
      MonthDetail spent(int month, double lunch) => MonthDetail(
        paychecks: const [],
        startingBalance: 1000,
        fixedExpenses: const [],
        variableExpenses: [CategoryTotal('Food', lunch)],
        categorySpends: [CategorySpend(const ['Food', 'Lunch'], lunch)],
        purchases: [
          Purchase(DateTime(2026, month, 9), const ['Food', 'Lunch'], lunch),
        ],
      );
      FinanceSnapshot on(DateTime day, Map<DateTime, MonthDetail> months) {
        final sample = sampleSnapshot();
        return FinanceSnapshot(
          accounts: sample.accounts,
          netWorthHistory: const [],
          days: sample.days,
          monthlyTotals: sample.monthlyTotals,
          months: months,
          projectionMonth: sample.projectionMonth,
          projection: sample.projection,
          updatedOn: day,
        );
      }

      final november = {DateTime(2026, 11): spent(11, 20)};
      final december = {DateTime(2026, 12): spent(12, 45), ...november};
      // Planned on Dec 31, with November
      final before = PlannedMonth.of(
        on(DateTime(2026, 12, 31), december),
        january,
        numbers: const {'everydayBasedOn': 1},
      );
      expect(before.everydayPlanned, closeTo(20, 0.001));
      expect(before.estimate.latest!.month, 11);
      // On Jan 2 December is complete: now it's the same as December
      final data = on(DateTime(2027, 1, 2), {
        january: spent(13, 5),
        ...december,
      });
      expect(latestCompleteMonth(data), DateTime(2026, 12));
      final after = PlannedMonth.of(
        data,
        january,
        numbers: const {'everydayBasedOn': 1},
      );
      expect(after.everydayPlanned, closeTo(45, 0.001));
      expect(after.estimate.latest!.month, 12);
    });

    test('planning the next month leaves this one as it was planned', () {
      final february = DateTime(2027, 2);
      var numbers = <String, double>{'everydayBasedOn': 1, 'matchPercent': 4};
      numbers = withEverydayMonths(numbers, february, 6, thisMonth: january);
      expect(everydayMonths(numbers, january), 1);
      expect(everydayMonths(numbers, february), 6);
      expect(numbers['matchPercent'], 4); // The rest is untouched

      expect(isMonthClosed(numbers, january), isFalse);
      numbers = withMonthClosed(numbers, january);
      expect(isMonthClosed(numbers, january), isTrue);
      expect(isMonthClosed(numbers, february), isFalse);
      // It survives the file
      expect(numbersFromCsv(numbersToCsv(numbers)), numbers);
    });
  });

  group('Planned spending', () {
    final january = DateTime(2027);
    PlannedExpense plan(
      String name,
      double amount, {
      String category = 'Clothing > Tops',
      bool must = false,
    }) => PlannedExpense(
      name: name,
      category: category,
      amount: amount,
      month: january,
      must: must,
    );

    test('musts go first; what is off keeps its place, uncounted', () {
      final placed = placeExpenses(
        [
          plan('Boots', 250),
          plan('Tools', 90),
          plan('Oil change', 300, must: true),
          plan('Lamp', 60).copyWith(on: false),
        ],
        everyday: 100,
        target: 500,
      );
      expect(placed.map((p) => p.expense?.name), [
        null, // Everyday spending
        'Oil change',
        'Boots',
        'Tools',
        'Lamp',
      ]);
      expect(placed.map((p) => p.start), [0, 100, 400, 650, 740]);
      expect(placed[2].over, closeTo(150, 0.001)); // Boots: 650 of 500
      expect(placed[1].fits, isTrue);
      expect(placed[2].counted, isTrue); // On: it counts, even past it
      expect(placed[4].counted, isFalse);
      expect(placed[4].fits, isTrue);

      // Off, but bought anyway: what was paid counts
      final paid = placeExpenses(
        [plan('Shirt', 100).copyWith(on: false)],
        everyday: 0,
        actual: const MonthDetail(
          paychecks: [],
          startingBalance: 0,
          fixedExpenses: [],
          variableExpenses: [],
          categorySpends: [
            CategorySpend(['Clothing', 'Tops'], 40),
          ],
        ),
      );
      expect(paid.last.counted, isTrue);
      expect(paid.last.amount, 40);
    });

    test('once the month starts, what is paid fills the plan', () {
      const month = MonthDetail(
        paychecks: [],
        startingBalance: 0,
        fixedExpenses: [],
        variableExpenses: [],
        categorySpends: [
          CategorySpend(['Food', 'Groceries'], 400, essential: true),
          CategorySpend(['Food', 'Lunch'], 80),
          CategorySpend(['Clothing', 'Tops'], 150),
        ],
      );
      final placed = placeExpenses(
        [plan('Shirt', 100), plan('Sweater', 30)],
        everyday: 200,
        target: 2000,
        actual: month,
      );
      expect(placed.map((p) => p.spent), [80, 100, 50]);
      expect(placed.map((p) => p.amount), [200, 100, 50]); // The larger one
    });

    test('everyday spending: small purchases, not the planned ones', () {
      MonthDetail month(int number, double lunch) => MonthDetail(
        paychecks: const [],
        startingBalance: 0,
        fixedExpenses: const [],
        variableExpenses: const [],
        purchases: [
          Purchase(DateTime(2026, number, 3), const ['Food', 'Lunch'], lunch),
          Purchase(DateTime(2026, number, 4), const ['Housing', 'Soap'], 20),
          Purchase(DateTime(2026, number, 5), const ['Clothing', 'Tops'], 300),
          Purchase(
            DateTime(2026, number, 6),
            const ['Food', 'Groceries'],
            30,
            essential: true,
          ),
        ],
      );
      final data = FinanceSnapshot(
        accounts: const [],
        netWorthHistory: const [],
        months: {
          DateTime(2026, 12): month(12, 5), // Too early to count
          DateTime(2026, 11): month(11, 40),
          DateTime(2026, 10): month(10, 30),
          DateTime(2026, 9): month(9, 10),
        },
        monthlyTotals: const [],
        days: const [],
        projectionMonth: DateTime(2026, 12),
        projection: month(12, 5),
        updatedOn: DateTime(2026, 12, 10),
      );
      final usual = everydaySpending(data); // 60, 50, 30
      expect(usual.amount, closeTo(140 / 3, 0.001));
      expect(usual.planned, 0);
      expect(usual.groups.map((g) => g.name), ['Food', 'Housing']);
      expect(sumOf(usual.groups), closeTo(usual.amount, 0.001));

      expect(everydaySpending(data, months: 1).amount, 60); // November

      // Planned one by one: out of the estimate, and said so
      final less = everydaySpending(data, except: {'Housing > Soap'});
      expect(less.amount, closeTo(80 / 3, 0.001));
      expect(less.planned, closeTo(20, 0.001));
    });

    test('next month as a forecast, from the pay dates and the plan', () {
      final data = sampleSnapshot();
      final december = DateTime(2026, 12);
      final detail = forecastMonthDetail(
        data,
        december,
        placeExpenses(
          [
            plan(
              'Extra',
              300,
              category: 'Loans > Auto loan > Extra principal',
              must: true,
            ),
            plan('Boots', 250).copyWith(on: false), // Off: not counted
            plan('Tools', 90),
          ],
          everyday: 100,
          target: 500,
        ),
      );
      // Two paychecks, 14 days apart from Nov 25
      expect(detail.paychecks.map((p) => p.payDate.day), [9, 23]);
      expect(
        detail.startingBalance,
        closeTo(data.months[DateTime(2026, 11)]!.endingBalance, 0.001),
      );
      expect(detail.extraDebtPayment, 300);
      // The fixed plan and one loan payment, then everyday, extra and tools
      expect(
        detail.endingBalance - detail.startingBalance,
        closeTo(detail.income - 2550.85 - 464.90 - 100 - 300 - 90, 0.01),
      );
    });

    test('the forecast lists categories, and only bills that repeat', () {
      MonthDetail month(int number, List<CategorySpend> spends) => MonthDetail(
        paychecks: const [],
        startingBalance: 0,
        fixedExpenses: const [],
        variableExpenses: const [],
        categorySpends: spends,
        purchases: [
          Purchase(DateTime(2026, number, 3), const ['Food', 'Lunch'], 40),
          Purchase(DateTime(2026, number, 4), const ['Food', 'Coffee'], 20),
        ],
      );
      const rent = CategorySpend(['Housing', 'Rent'], 2400, essential: true);
      final september = month(9, const [
        rent,
        CategorySpend(['Transport', 'Insurance'], -299.47, essential: true),
        CategorySpend(['Transport', 'Registration'], 115, essential: true),
      ]);
      final data = FinanceSnapshot(
        accounts: const [],
        netWorthHistory: const [],
        categories: const ['Food > Coffee', 'Food > Lunch', 'Clothing > Tops'],
        months: {
          DateTime(2026, 12): month(12, const [rent]),
          DateTime(2026, 11): month(11, const [rent]),
          DateTime(2026, 10): month(10, const [rent]),
          DateTime(2026, 9): september,
        },
        monthlyTotals: const [],
        days: const [],
        projectionMonth: DateTime(2026, 12),
        projection: september,
        updatedOn: DateTime(2026, 12, 29),
      );
      final estimate = everydaySpending(data);
      MonthDetail with_(double everyday) => forecastMonthDetail(
        data,
        january,
        placeExpenses([plan('Shirt', 88)], everyday: everyday),
        everyday: estimate.spends,
      );

      final detail = with_(estimate.amount);
      expect(detail.essentialTotal, closeTo(2400, 0.001)); // Rent alone
      // The same rule in the Overview and in Projection
      expect(typicalEssentials(data), closeTo(2400, 0.001));
      expect(forecastBasis(data).essentials, closeTo(2400, 0.001));
      expect(detail.categorySpends.map((c) => c.path.join(' > ')), [
        'Housing > Rent',
        'Food > Coffee',
        'Food > Lunch',
        'Clothing > Tops',
      ]);
      expect(detail.categorySpends.last.planned, isTrue);
      expect(detail.discretionarySpendTotal, closeTo(148, 0.001));

      // The user's own amount: the same categories, in proportion
      final own = with_(30);
      expect(own.categorySpends[1].amount, closeTo(10, 0.001));
      expect(own.categorySpends[2].amount, closeTo(20, 0.001));
    });

    test('saved and read back in the same order', () {
      final list = [
        plan('Boots, brown', 250.5).copyWith(on: false),
        plan('Oil', 80, category: 'Transportation > Maintenance', must: true),
        plan('Everyday spending', 700, category: ''),
      ];
      final back = expensesFromCsv(expensesToCsv(list));
      expect(back.map((e) => e.name), list.map((e) => e.name));
      expect(back.map((e) => e.amount), [250.5, 80, 700]);
      expect(back.map((e) => e.must), [false, true, false]);
      expect(back.map((e) => e.month), everyElement(january));
      expect(back.last.isEveryday, isTrue);
      expect(back.map((e) => e.on), [false, true, true]);

      // A list saved before the switch existed: everything is on
      final older = expensesFromCsv(
        'Month,Name,Category,Amount,Must\n'
        '2027-01,Velez | Bota,Clothing > Footwear,204.95,no\n',
      );
      expect(older.single.on, isTrue);
      expect(older.single.amount, 204.95);
    });
  });

  testWidgets('Planned spending: both answers, and what is left after each', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1280, 800);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);
    final january = DateTime(2027);
    PlannedExpense item(String name, double amount) => PlannedExpense(
      name: name,
      category: 'Clothing > Tops',
      amount: amount,
      month: january,
    );
    var changed = <PlannedExpense>[];
    Future<void> show(List<PlannedExpense> items) => tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: SingleChildScrollView(
            child: PlannedSpendingCard(
              month: january,
              expenses: items,
              estimate: const EverydayEstimate(amount: 710, planned: 30),
              basedOn: 3,
              onBasedOn: (_) {},
              takeHome: 6893.52,
              netChange: 1287.17,
              categories: const ['Clothing > Tops'],
              target: 2000,
              onChanged: (list) => changed = list,
              onMove: (_) {},
              onOpenTarget: () {},
            ),
          ),
        ),
      ),
    );

    await show([item('Boots', 204.95), item('Shirt', 88)]);
    expect(find.text(r'$997.05 left'), findsOneWidget);
    expect(find.text(r'for your $2,000 target'), findsOneWidget);
    expect(find.text(r'$1,287.17'), findsOneWidget);
    expect(find.text("You'd keep"), findsOneWidget);
    expect(find.text('for January'), findsOneWidget);
    expect(find.text(r'$1,290.00'), findsOneWidget); // After everyday
    expect(find.text(r'$1,085.05'), findsOneWidget); // After the boots
    expect(find.text(r'$997.05'), findsOneWidget); // After the last
    // The bar's parts, named under it
    expect(find.text(r'Everyday $710'), findsOneWidget);
    expect(find.text(r'Your items $293'), findsOneWidget);
    expect(find.text(r'Left $997'), findsOneWidget);
    expect(
      find.byTooltip(r'Purchases under $50, without $30.00 in your items'),
      findsOneWidget,
    );

    // A click on "You'd keep" shows how it's worked out
    expect(find.text('Take-home', findRichText: true), findsNothing);
    await tester.tap(find.byKey(const ValueKey('keep')));
    await tester.pumpAndSettle();
    expect(find.text(r'$6,893.52'), findsOneWidget);
    expect(find.text(r'−$4,603.40'), findsOneWidget); // Essentials
    expect(find.text(r'−$1,002.95'), findsOneWidget); // Discretionary
    await tester.tap(find.byKey(const ValueKey('keep')));
    await tester.pumpAndSettle();

    // Drag the shirt over the boots: it goes first
    await tester.drag(
      find.byIcon(Icons.drag_indicator_rounded).last,
      const Offset(0, -52),
    );
    await tester.pumpAndSettle();
    expect(changed.map((e) => e.name), ['Shirt', 'Boots']);

    // One too many: the row says which one, and by how much
    await show([item('Boots', 204.95), item('Jacket', 1200)]);
    await tester.pumpAndSettle();
    expect(find.text(r'$114.95 over'), findsOneWidget);
    expect(find.text(r'−$114.95'), findsOneWidget);
    expect(find.text(r'Over $115'), findsOneWidget);
    expect(find.text('Move to February'), findsOneWidget);
  });

  test('The rest of the month under way comes before the next one', () {
    // January 2nd, one purchase in. December: $1,000 of pay on the 24th.
    final sample = sampleSnapshot();
    FinanceSnapshot at(DateTime today) => FinanceSnapshot(
      accounts: sample.accounts,
      netWorthHistory: const [],
      days: sample.days,
      monthlyTotals: sample.monthlyTotals,
      projectionMonth: sample.projectionMonth,
      projection: sample.projection,
      months: {
        DateTime(2026, 12): monthOf([
          bought(12, 4, ['Clothing', 'Tops'], 250),
        ]),
        DateTime(2027): MonthDetail(
          paychecks: const [],
          startingBalance: 5000,
          fixedExpenses: const [],
          variableExpenses: const [CategoryTotal('Care', 20)],
          categorySpends: const [
            CategorySpend(['Care', 'Toothpaste'], 20),
          ],
        ),
      },
      updatedOn: today,
    );
    final items = [
      PlannedExpense(
        name: 'Toothpaste',
        category: 'Care > Toothpaste',
        amount: 22,
        month: DateTime(2027),
      ),
      PlannedExpense(
        name: 'Boots',
        category: 'Clothing > Footwear',
        amount: 200,
        month: DateTime(2027),
      ),
      PlannedExpense(
        name: 'Lamp',
        category: 'Housing > Furniture',
        amount: 50,
        month: DateTime(2027, 2),
      ),
    ];
    final early = at(DateTime(2027, 1, 2));
    final january = PlannedMonth.of(early, DateTime(2027), expenses: items);
    final toothpaste = january.placed.firstWhere(
      (p) => p.expense?.name == 'Toothpaste',
    );
    final boots = january.placed.firstWhere((p) => p.expense?.name == 'Boots');
    expect((toothpaste.bought, boots.bought), (true, false));

    // February begins where January will end, not with today's money
    final rest = restOfMonth(early, january);
    final february = PlannedMonth.of(
      early,
      DateTime(2027, 2),
      expenses: items,
    );
    expect(
      february.detail.startingBalance,
      closeTo(4980 + rest, 0.001),
    );
    // Projection goes on from the same place
    final path = MoneyPath.of(early, expenses: items);
    expect(path.basis.restOfMonth, closeTo(rest, 0.001));
    // And its February is the planned one, not an average
    expect(path.ahead.first.month, february.month);
    expect(
      path.ahead.first.balance - path.basis.endOfMonth,
      closeTo(february.keep, 0.001),
    );
    // The boots are still to come out of it
    final without = PlannedMonth.of(
      early,
      DateTime(2027),
      expenses: [items.first],
    );
    expect(restOfMonth(early, without) - rest, closeTo(200, 0.001));

    // What's owed is owed until the last day: the loan (465) and the boots
    double on(int day) {
      final data = at(DateTime(2027, 1, day));
      return restOfMonth(
        data,
        PlannedMonth.of(data, DateTime(2027), expenses: items),
      );
    }

    expect(on(2), closeTo(-665, 0.001));
    expect(on(30), closeTo(-665, 0.001));
    expect(on(31), 0);
  });

  testWidgets("A month's page plans the one after it, also once it began", (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1280, 800);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);
    final sample = sampleSnapshot();
    final plans = MemoryPlanStore();
    await plans.saveExpenses([
      PlannedExpense(
        name: 'Boots',
        category: 'Clothing > Footwear',
        amount: 200,
        month: DateTime(2027),
      ),
    ]);
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: CashFlowScreen(
            data: FinanceSnapshot(
              accounts: sample.accounts,
              netWorthHistory: const [],
              days: sample.days,
              monthlyTotals: sample.monthlyTotals,
              projectionMonth: sample.projectionMonth,
              projection: sample.projection,
              categories: const ['Clothing > Tops', 'Clothing > Footwear'],
              months: {
                DateTime(2027): monthOf([
                  Purchase(
                    DateTime(2027, 1, 2),
                    const ['Care', 'Toothpaste'],
                    18,
                    label: 'Toothpaste',
                  ),
                ]),
                DateTime(2026, 12): monthOf([
                  bought(12, 4, ['Clothing', 'Tops'], 250),
                ]),
                DateTime(2026, 11): monthOf([
                  bought(11, 5, ['Clothing', 'Tops'], 100),
                ]),
              },
              updatedOn: DateTime(2027, 1, 2),
            ),
            onReload: () {},
            plans: plans,
            onOpenTarget: () {},
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    // January's first week: December is still the reference
    expect(find.byType(PlannedSpendingCard), findsOneWidget);
    expect(find.byType(PlanReference), findsOneWidget);
    expect(find.byType(BiggestChanges), findsNothing);

    // December's page leads to January, not to February
    final previous = find.byTooltip('Previous month');
    await tester.ensureVisible(previous);
    await tester.pumpAndSettle();
    await tester.tap(previous);
    await tester.pumpAndSettle();
    final clothing = find.descendant(
      of: find.byType(BiggestChanges),
      matching: find.text('Clothing'),
    );
    await tester.ensureVisible(clothing);
    await tester.pumpAndSettle();
    await tester.tap(clothing);
    await tester.pumpAndSettle();
    expect(find.text('Plan it for January'), findsOneWidget);
  });

  testWidgets('Everyday spending opens, and each category can change', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1280, 800);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);
    final january = DateTime(2027);
    const usual = EverydayEstimate(
      amount: 260,
      spends: [
        CategorySpend(['Transportation', 'Parking'], 40),
        CategorySpend(['Transportation', 'Ride share'], 30),
        CategorySpend(['Food', 'Coffee'], 190),
      ],
    );
    var items = <PlannedExpense>[];
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: SingleChildScrollView(
            child: StatefulBuilder(
              builder: (context, setState) => PlannedSpendingCard(
                month: january,
                expenses: items,
                estimate: usual.withLimits({
                  for (final e in items)
                    if (e.isLimit) e.category: e.amount,
                }),
                basedOn: 1,
                onBasedOn: (_) {},
                takeHome: 5000,
                netChange: 1000,
                categories: const [],
                target: 2000,
                onChanged: (list) => setState(() => items = list),
                onMove: (_) {},
                onOpenTarget: () {},
              ),
            ),
          ),
        ),
      ),
    );
    expect(find.text(r'$1,740.00 left'), findsOneWidget);
    expect(find.text('Parking'), findsNothing);
    await tester.tap(find.byKey(const ValueKey('everyday-open')));
    await tester.pumpAndSettle();
    expect(find.text('Parking'), findsOneWidget);

    // All of Transportation out, with its switch
    final group = find.byKey(const ValueKey('group-Transportation'));
    await tester.tap(group);
    await tester.pumpAndSettle();
    expect(find.text(r'$1,810.00 left'), findsOneWidget);
    expect(items.map((e) => e.amount), [0, 0]);

    // Coffee down to 140: it counts on Enter
    await tester.enterText(
      find.byKey(const ValueKey('limit-Food > Coffee')),
      '140',
    );
    await tester.testTextInput.receiveAction(TextInputAction.done);
    await tester.pumpAndSettle();
    expect(find.text(r'$1,860.00 left'), findsOneWidget);
    expect(find.textContaining(r'$120 less'), findsOneWidget);
    expect(find.text(r'usually $190.00'), findsOneWidget);

    // Kept in the file, apart from the items
    final back = expensesFromCsv(expensesToCsv(items));
    expect(back.every((e) => e.isLimit && !e.isItem), isTrue);
    expect(placeExpenses(back, everyday: 140), hasLength(1));

    // And back
    await tester.tap(find.text('Back to the usual amounts'));
    await tester.pumpAndSettle();
    expect(find.text(r'$1,740.00 left'), findsOneWidget);
    expect(items, isEmpty);
  });

  test('The ending balance uses the same pieces as the statement', () {
    final month = MonthDetail(
      paychecks: testPaychecks,
      startingBalance: 0,
      fixedExpenses: const [CategoryTotal('Housing', 2000)],
      variableExpenses: const [CategoryTotal('Food', 500)],
      otherIncome: const [CategoryTotal('Other', 300)],
      transfers: const [CategoryTotal('Business', 200)],
    );
    // Take-home + other − planned − spent − transfers out
    expect(
      month.endingBalance,
      closeTo(month.income + 300 - 2000 - 500 - 200, 0.001),
    );
  });

  test('The totals and the ending balance', () {
    expect(testMonth.plannedTotal, closeTo(3480.65, 0.001));
    expect(testMonth.spentTotal, closeTo(2177.91, 0.001));
    expect(testMonth.endingBalance, closeTo(13814.18, 0.001));

    // The waterfall starts and ends at the same balances.
    final steps = cashFlowSteps(testMonth, projected: true);
    expect(steps.first.label, 'Available');
    expect(steps.first.amount, closeTo(12097.53, 0.001));
    expect(steps.last.amount, closeTo(13814.18, 0.001));
  });

  test('averageCategories: missing categories count as \$0', () {
    final average = averageCategories([
      const [CategoryTotal('Food', 100), CategoryTotal('Gym', 50)],
      const [CategoryTotal('Food', 200)],
    ]);
    expect(average.first.name, 'Food');
    expect(average.first.amount, 150);
    expect(average.last.amount, 25); // Gym: (50 + 0) / 2
  });

  test('groupExpenses: two levels, deeper levels roll up, planned only if all fixed', () {
    final groups = groupExpenses(const [
      CategorySpend(['Housing', 'Rent'], 2000, planned: true),
      CategorySpend(['Transportation', 'Auto', 'Fuel'], 100),
      CategorySpend(['Transportation', 'Auto', 'Insurance'], 150, planned: true),
      CategorySpend(['Personal care'], 40),
    ]);

    expect(groups.map((g) => g.name), ['Housing', 'Transportation', 'Personal care']);
    expect(groups.first.allPlanned, isTrue);

    // Fuel and Insurance roll up into Auto; Fuel is variable, so Auto isn't planned
    final auto = groups[1].items.single;
    expect(auto.name, 'Auto');
    expect(auto.amount, 250);
    expect(auto.planned, isFalse);

    // A one-level category is its own item
    expect(groups.last.items.single.name, 'Personal care');
  });

  test('repeatPaycheck copies a paycheck with a new pay date', () {
    final next = repeatPaycheck(testPaychecks.last, DateTime(2026, 12, 10));
    expect(next.payDate, DateTime(2026, 12, 10));
    expect(next.netPay, closeTo(3687.61, 0.001));
  });

  // ============================================================
  // DATA LAYER TESTS: reading CSV text and building the snapshot
  // ============================================================

  test('parseCsv handles quotes, commas inside quotes, and line endings', () {
    final rows = parseCsv('a,"b, c","d ""q"""\r\n1,2,3\n');
    expect(rows, [
      ['a', 'b, c', 'd "q"'],
      ['1', '2', '3'],
    ]);
  });

  test('parseAmount and parseDate accept common spreadsheet formats', () {
    expect(parseAmount('2463.90'), 2463.90);
    expect(parseAmount('\$2,463.90'), 2463.90);
    expect(parseAmount('(25.00)'), -25.0);
    expect(parseAmount('abc'), isNull);
    expect(parseDate('2026-11-27'), DateTime(2026, 11, 27));
    expect(parseDate('11/27/2026'), DateTime(2026, 11, 27));
    expect(parseDate('27.11.2026'), isNull);
  });

  test('An entry dated next month waits for it', () {
    FinanceSnapshot on(DateTime today) => buildSnapshot({
      'Categories': tableFrom(
        'Category,Type\nTransfers > Other accounts,transfer\n',
      ),
      'Transactions': tableFrom(
        'Date,Amount,Category,Description,Account,Tags\n'
        '2027-01-02,-150,Transfers > Other accounts,From PayPal,,\n',
      ),
      'Paychecks': tableFrom(
        'Pay date,Item,Group,Amount\n2026-12-24,Gross pay,gross,3000\n',
      ),
    }, today: today);
    final january = DateTime(2027);

    final before = on(DateTime(2026, 12, 31));
    expect(before.months.containsKey(january), isFalse); // Still a forecast
    expect(before.lastEntry, DateTime(2026, 12, 24));
    expect(before.notices.where((n) => n.contains('later month')), hasLength(1));

    final after = on(DateTime(2027, 1, 2));
    expect(after.months.containsKey(january), isTrue);
    expect(after.notices.where((n) => n.contains('later month')), isEmpty);
  });

  test('Cuts at risk: over, or slipping at this pace', () {
    final january = DateTime(2027);
    MonthDetail spent(double coffee, double lunch, double parking) =>
        MonthDetail(
          paychecks: const [],
          startingBalance: 1000,
          fixedExpenses: const [],
          variableExpenses: const [],
          categorySpends: [
            CategorySpend(const ['Food', 'Coffee'], coffee),
            CategorySpend(const ['Food', 'Lunch'], lunch),
            CategorySpend(const ['Transportation', 'Parking'], parking),
          ],
        );
    final estimate = const EverydayEstimate(
      amount: 340,
      spends: [
        CategorySpend(['Food', 'Coffee'], 190),
        CategorySpend(['Food', 'Lunch'], 110),
        CategorySpend(['Transportation', 'Parking'], 40),
      ],
    ).withLimits({'Food > Coffee': 140, 'Transportation > Parking': 0});
    List<CutAtRisk> on(int day, MonthDetail detail) => cutsAtRisk(
      PlannedMonth(
        month: january,
        expenses: const [],
        estimate: estimate,
        placed: const [],
        everydayPlanned: estimate.amount,
        detail: detail,
      ),
      DateTime(2027, 1, day),
    );

    // On track, and lunch isn't a cut however much it takes
    expect(on(15, spent(60, 300, 0)), isEmpty);
    // Early on, a few coffees aren't a trend
    expect(on(2, spent(20, 0, 0)), isEmpty);
    // Slipping: 110 by the 19th goes on to about 179
    final slipping = on(19, spent(110, 0, 0)).single;
    expect(slipping.name, 'Coffee');
    expect(slipping.over, isFalse);
    expect(slipping.pace, closeTo(179.47, 0.01));
    // Parking was planned at nothing
    expect(on(19, spent(60, 0, 7)).single.over, isTrue);
  });

  test('A balance the entries do not explain is found', () {
    List<BalanceGap> gaps(String balance) => buildSnapshot({
      'Accounts': tableFrom(
        'Account,Institution,Kind,Type\nChecking,Bank,checking,asset\n',
      ),
      'Categories': tableFrom('Category,Type\nFood > Groceries,variable\n'),
      'Transactions': tableFrom(
        'Date,Amount,Category,Description,Account,Tags\n'
        '2026-12-08,100,Food > Groceries,Market,Checking,\n',
      ),
      'Balances': tableFrom(
        'Date,Account,Balance\n'
        '2026-12-07,Checking,1000\n'
        '2026-12-10,Checking,$balance\n',
      ),
    }, today: DateTime(2026, 12, 31)).gaps;

    expect(gaps('900'), isEmpty);
    expect(gaps('899.50'), isEmpty); // Cents
    final gap = gaps('989.37').single;
    expect(gap.amount, closeTo(89.37, 0.001));
    expect(gap.from, DateTime(2026, 12, 7));
    expect(gap.to, DateTime(2026, 12, 10));
  });

  testWidgets('Needs attention says what to look at', (tester) async {
    var opened = 0;
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: NeedsAttention(
            data: buildSnapshot({
              'Paychecks': tableFrom(
                'Pay date,Item,Group,Amount\n2027-01-07,Gross pay,gross,3000\n',
              ),
            }, today: DateTime(2027, 1, 19)),
            cuts: const [
              CutAtRisk(name: 'Coffee', spent: 110, limit: 140, pace: 179),
            ],
            onPlan: () => opened++,
          ),
        ),
      ),
    );
    expect(find.text('Needs attention'), findsOneWidget);
    expect(find.textContaining('No entries since Jan 7'), findsOneWidget);
    expect(find.textContaining('12 days to go'), findsOneWidget);
    await tester.tap(find.textContaining(r'Coffee: $110 of $140'));
    expect(opened, 1);
  });

  test('Is the month on track? Its target against the calendar', () {
    final january = DateTime(2027);
    final boots = PlannedExpense(
      name: 'Boots',
      category: 'Clothing > Footwear',
      amount: 200,
      month: january,
    );
    // A target of $2,000. Everyday is $300: coffee
    MonthProgress on(int day, Map<List<String>, double> spent) {
      final detail = MonthDetail(
        paychecks: const [],
        startingBalance: 5000,
        fixedExpenses: const [],
        variableExpenses: const [],
        categorySpends: [
          for (final e in spent.entries) CategorySpend(e.key, e.value),
        ],
      );
      return MonthProgress.of(
        PlannedMonth(
          month: january,
          expenses: [boots],
          estimate: const EverydayEstimate(
            amount: 300,
            spends: [
              CategorySpend(['Food', 'Coffee'], 300),
            ],
          ),
          placed: placeExpenses(
            [boots],
            everyday: 300,
            target: 2000,
            actual: detail,
          ),
          detail: detail,
          everydayPlanned: 300,
          target: 2000,
        ),
        DateTime(2027, 1, day),
      )!;
    }

    // Too early to say
    expect(on(1, {const ['Food', 'Coffee']: 20}).pace, MonthPace.started);

    // The boots on the 5th: planned, so it isn't going fast
    final bought = on(5, {const ['Clothing', 'Footwear']: 200});
    expect(bought.pace, MonthPace.onTrack);
    expect(bought.expected, closeTo(200 + 1800 * 5 / 31, 0.001));
    expect(bought.unplanned, 0);

    // The same on something that wasn't planned
    final coat = on(5, {const ['Clothing', 'Outerwear']: 600});
    expect(coat.pace, MonthPace.fast);
    expect(coat.cause, 'Clothing');
    expect(coat.unplanned, 300); // Past the 300 of everyday spending
    // By the 20th there was time for it
    expect(
      on(20, {const ['Clothing', 'Outerwear']: 600}).pace,
      MonthPace.onTrack,
    );

    // A habit goes by its own name
    expect(on(5, {const ['Food', 'Coffee']: 450}).cause, 'Coffee');

    // Past the target says so, even on the first day
    final over = on(1, {const ['Travel', 'Flights']: 2100});
    expect(over.pace, MonthPace.over);
    expect(over.left, -300); // The boots are still planned
  });

  testWidgets("The story's first step says how the month is going", (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1280, 800);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);
    final data = sampleSnapshot(); // November 27
    Future<void> show(double target) => tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: SingleChildScrollView(
            child: StoryStrip(
              data: data,
              saved: (
                // Enough for what was bought: nothing is out of the plan
                expenses: [
                  PlannedExpense(
                    name: '',
                    category: '',
                    amount: 5000,
                    month: DateTime(2026, 11),
                  ),
                  PlannedExpense(
                    name: '',
                    category: '',
                    amount: 400,
                    month: DateTime(2026, 12),
                  ),
                ],
                numbers: const {},
                tracking: Tracking(
                  started: DateTime(2026, 11),
                  expected: const {},
                  discretionaryTarget: target,
                ),
                goals: null,
                plans: const [],
              ),
              path: MoneyPath.of(data),
              onMonth: () {},
              onPlan: (_) {},
              onGoal: (_) {},
            ),
          ),
        ),
      ),
    );

    await show(10000);
    expect(find.textContaining('On track'), findsOneWidget);
    expect(find.text('Today'), findsOneWidget); // The mark on the bar
    expect(find.text(r'Everyday $400'), findsOneWidget); // December's gray
    expect(find.text(r'Nothing planned yet · $10,000 target'), findsOneWidget);
    expect(find.textContaining('free to choose'), findsOneWidget);
    expect(find.text('Nothing needs your attention'), findsOneWidget);

    // Past it: the amount, and the line below doesn't contradict it
    await show(100);
    expect(find.textContaining('over your target'), findsWidgets);
    expect(find.text('Nothing needs your attention'), findsNothing);
  });

  test('What next month leaves free, and what that does to the goal', () {
    // $456 short of the goal when the month begins
    MonthOutlook outlook({
      required double left,
      double items = 0,
      required double adds,
      double goal = 12968,
    }) => MonthOutlook.from(
      left: left,
      items: items,
      before: 12512,
      after: 12512 + adds,
      goal: goal,
    );

    // Nothing planned: all of it can be used
    final open = outlook(left: 1226, adds: 1836);
    expect(open.effect, GoalEffect.arrives);
    expect(open.allFits, isTrue);
    expect(open.warns, isFalse);

    // A month that keeps less: only a part of it
    final tight = outlook(left: 1226, adds: 956);
    expect(tight.allFits, isFalse);
    expect(tight.amount, 500);

    // The list is what moves the goal: how much to take off
    final late = outlook(left: 300, items: 700, adds: 256);
    expect(late.effect, GoalEffect.delayed);
    expect(late.amount, 200);
    expect(late.warns, isTrue);

    // A goal further on isn't delayed by the list
    final far = outlook(left: 300, items: 700, adds: 256, goal: 20000);
    expect(far.effect, GoalEffect.closer);
    expect(far.amount, 256);
    expect(far.warns, isFalse);

    expect(outlook(left: 0, adds: -50, goal: 20000).effect, GoalEffect.further);
    // Reached before the month begins, or no goal
    expect(outlook(left: 0, adds: 100, goal: 12000).effect, GoalEffect.none);
    expect(outlook(left: 0, adds: 100, goal: 0).effect, GoalEffect.none);
    expect(outlook(left: -120, adds: 1000).over, isTrue);
  });

  test("Next month's plan stands out in the last week before it", () {
    final february = DateTime(2027, 2);
    expect(timeToPlan(february, DateTime(2027)), isFalse);
    expect(timeToPlan(february, DateTime(2027, 1, 24)), isFalse);
    expect(timeToPlan(february, DateTime(2027, 1, 25)), isTrue);
    expect(timeToPlan(february, DateTime(2027, 2, 1)), isTrue); // Begun
  });

  test('The calendar says which month it is, not the newest entry', () {
    FinanceSnapshot on(DateTime today) => buildSnapshot({
      'Paychecks': tableFrom(
        'Pay date,Item,Group,Amount\n2026-12-24,Gross pay,gross,3000\n',
      ),
    }, today: today);

    final december = on(DateTime(2026, 12, 31, 7, 30));
    expect(december.updatedOn, DateTime(2026, 12, 24)); // As far as it goes
    expect(december.monthToPlan, DateTime(2027));

    // New Year's morning, with nothing entered yet
    final january = on(DateTime(2027, 1, 1, 7, 30));
    expect(january.updatedOn, DateTime(2027));
    expect(january.lastEntry, DateTime(2026, 12, 24));
    expect(january.monthToPlan, DateTime(2027)); // Still January's plan
    expect(completeMonths(january), hasLength(1)); // December is over
  });

  test('Net cash flow is the change in Accessible money', () {
    final data = buildSnapshot({
      'Accounts': tableFrom(
        'Account,Institution,Kind,Type\n'
        'Chase Checking,Chase Bank,checking,asset\n'
        'Chase Sapphire,Chase Bank,credit card,liability\n',
      ),
      'Categories': tableFrom(
        'Category,Type,Account\n'
        'Food > Groceries,variable,\n'
        'Loans > Auto loan > Payment,loan,\n'
        'Loans > Auto loan > Extra principal,loan,\n'
        'Income > Other,income,\n'
        'Transfers > Business,transfer,\n'
        'Transfers > Credit card payment,transfer,Chase Sapphire\n',
      ),
      'Transactions': tableFrom(
        'Date,Amount,Category,Description,Account,Tags\n'
        '2026-11-05,100,Food > Groceries,Market,Chase Sapphire,\n'
        '2026-11-06,-20,Food > Groceries,Refund,Chase Sapphire,\n'
        '2026-11-07,8.40,Transfers > Business,Website,Chase Sapphire,\n'
        '2026-11-15,400,Loans > Auto loan > Payment,,Chase Checking,\n'
        '2026-11-15,400,Loans > Auto loan > Extra principal,,Chase Checking,\n'
        '2026-11-18,50,Income > Other,Credit,Chase Checking,\n'
        '2026-11-20,100,Transfers > Credit card payment,,Chase Checking,\n',
      ),
      'Paychecks': tableFrom(
        'Pay date,Item,Group,Amount\n2026-11-12,Gross pay,gross,3000\n',
      ),
      'Balances': tableFrom(
        'Date,Account,Balance\n'
        '2026-10-31,Chase Checking,5000\n'
        '2026-10-31,Chase Sapphire,0\n',
      ),
      'Settings': tableFrom('Name,Value\n'),
    }, today: DateTime(2026, 11, 27));

    final change = accessibleOf(data.accounts) - 5000;
    expect(change, closeTo(2161.60, 0.001));
    // The card (months and days) and the Overview's header say the same
    expect(data.monthlyTotals.last.netCashFlow, closeTo(change, 0.001));
    expect(RangeSummary(data.days).netCashFlow, closeTo(change, 0.001));
    expect(
      CashFlowSummary.of(data.months.values.first).net,
      closeTo(change, 0.001),
    );
  });

  test('buildSnapshot turns the six tabs into what the screens need', () {
    final tables = {
      'Accounts': tableFrom(
        'Account,Institution,Kind,Type\n'
        'Chase Checking,Chase Bank,checking,asset\n'
        'Chase Sapphire,Chase Bank,credit card,liability\n'
        'Car Loan,Chase Bank,loan,liability\n',
      ),
      'Categories': tableFrom(
        'Category,Type,Account\n'
        'Housing > Rent,fixed,\n'
        'Food > Groceries,variable,\n'
        'Food > Coffee,variable,\n'
        'Loans > Auto loan > Payment,loan,\n'
        'Loans > Auto loan > Extra principal,loan,\n'
        'Transfers > Credit card payment,transfer,Chase Sapphire\n',
      ),
      'Transactions': tableFrom('Date,Amount,Category,Description,Account,Tags\n'
          '2026-11-01,"\$2,000.00",Housing > Rent,Rent,Chase Checking,\n'
          '11/05/2026,100.50,Food > Groceries,Market,Chase Sapphire,"friends, family"\n'
          '2026-11-06,4.50,Food > Coffee,Cafe,Chase Sapphire,\n'
          '2026-11-15,400,Loans > Auto loan > Payment,Payment,Chase Checking,\n'
          '2026-11-15,400,Loans > Auto loan > Extra principal,Extra,Chase Checking,\n'
          '2026-11-20,105.00,Transfers > Credit card payment,Pay card,Chase Checking,\n'
          '2026-11-21,9.99,Food > Snacks,Not a category yet,Chase Sapphire,\n'),
      'Paychecks': tableFrom(
        'Pay date,Item,Group,Amount\n'
        '2026-11-12,Gross pay,gross,3000\n'
        '2026-11-12,Federal income tax,taxes,500\n'
        '2026-11-12,HSA,hsa,100\n',
      ),
      'Balances': tableFrom(
        'Date,Account,Balance\n'
        '2026-10-31,Chase Checking,5000\n'
        '2026-11-27,Chase Checking,6000\n'
        '2026-11-27,Chase Sapphire,0\n'
        '2026-11-27,Car Loan,10000\n',
      ),
      'Settings': tableFrom('Name,Value\nsavings_goal,300\n'),
    };

    final data = buildSnapshot(tables, today: DateTime(2026, 11, 27));

    // Problems are reported, not hidden.
    expect(data.notices.any((n) => n.contains('Food > Snacks')), isTrue);

    // One actual month: November.
    expect(data.months.keys, [DateTime(2026, 11)]);
    final november = data.months[DateTime(2026, 11)]!;
    expect(november.income, 2400); // 3000 − 500 − 100
    expect(november.fixedTotal, 2400); // Rent 2000 + Auto loan 400
    expect(november.extraDebtPayment, 400);
    expect(november.expensesTotal, 2905); // The extra principal went out too
    expect(november.spentTotal, 105); // Groceries + Coffee; transfer excluded
    expect(november.startingBalance, 5000); // Checking on Oct 31
    // Every purchase and loan payment, for "where it goes"; no transfers
    expect(november.purchases.length, 5);
    expect(november.purchases.first.label, 'Rent');
    expect(
      november.purchases.fold(0.0, (sum, p) => sum + p.amount),
      november.essentialTotal + november.discretionarySpendTotal,
    );

    // Net worth from the latest balances: 6000 − 0 − 10000.
    expect(netWorthOf(data.accounts), -4000);
    expect(data.netWorthHistory, [5000]); // Oct 31: only checking known

    // The trend: Oct 31, then today, with both measures
    expect(data.trend.first.date, DateTime(2026, 10, 31));
    expect(data.trend.first.netWorth, 5000);
    expect(data.trend.first.accessible, 5000);
    expect(data.trend.last.date, DateTime(2026, 11, 27));
    expect(data.trend.last.netWorth, netWorthOf(data.accounts));
    expect(data.trend.last.accessible, accessibleOf(data.accounts));
    expect(data.dailyTrend.last.date, DateTime(2026, 11, 27));

    // Projection: November is in progress (the newest record is Nov 27).
    expect(data.projectionMonth, DateTime(2026, 11));
    expect(data.projection.startingBalance, 5000); // Checking on Oct 31
    expect(data.projection.paychecks.map((p) => p.payDate), [
      DateTime(2026, 11, 12), // Paid; the next one (Nov 26) is before Nov 27
    ]);

    expect(data.days.length, 58); // Oct 1 to Nov 27
    expect(data.updatedOn, DateTime(2026, 11, 27));
  });

  test('Available balance: checking + cash − card, followed day by day', () {
    final tables = {
      'Accounts': tableFrom(
        'Account,Institution,Kind,Type\n'
        'Chase Checking,Chase Bank,checking,asset\n'
        'Chase Savings,Chase Bank,savings,asset\n'
        'Chase Sapphire,Chase Bank,credit card,liability\n'
        'Cash,,cash,asset\n',
      ),
      'Categories': tableFrom(
        'Category,Type,Account\n'
        'Food > Groceries,variable,\n'
        'Transfers > Credit card payment,transfer,Chase Sapphire\n'
        'Transfers > Cash withdrawal,transfer,Cash\n'
        'Transfers > Savings,transfer,Chase Savings\n'
        'Transfers > Other accounts,transfer,\n'
        'Income > Other,income,\n',
      ),
      'Transactions': tableFrom(
        'Date,Amount,Category,Description,Account,Tags\n'
        '2026-10-02,100,Food > Groceries,Market,Chase Sapphire,\n'
        '2026-10-05,300,Transfers > Credit card payment,Pay card,Chase Checking,\n'
        '2026-10-06,60,Transfers > Cash withdrawal,ATM,Chase Checking,\n'
        '2026-10-07,20,Food > Groceries,Farm stand,Cash,\n'
        '2026-10-10,500,Income > Other,Cartus,Chase Checking,\n'
        '2026-10-12,-250,Transfers > Other accounts,From First Tech,Chase Checking,\n'
        '2026-10-15,150,Transfers > Savings,To savings,Chase Checking,\n'
        '2026-11-02,10,Food > Groceries,Market,Cash,\n',
      ),
      'Paychecks': tableFrom(
        'Pay date,Item,Group,Amount\n'
        '2026-10-16,Gross pay,gross,1000\n'
        '2026-10-16,Federal income tax,taxes,200\n',
      ),
      'Balances': tableFrom(
        'Date,Account,Balance\n'
        '2026-09-30,Chase Checking,1000\n'
        '2026-09-30,Cash,50\n'
        '2026-09-30,Chase Sapphire,200\n',
      ),
    };

    final data = buildSnapshot(tables, today: DateTime(2026, 11, 2));
    final october = data.months[DateTime(2026, 10)]!;
    final november = data.months[DateTime(2026, 11)]!;

    // Start: 1000 checking + 50 cash − 200 owed on the card.
    expect(october.startingBalance, 850);

    // Paying the card and taking out cash aren't on the statement;
    // money to savings and from another bank are.
    expect(october.spentTotal, 120); // Groceries on the card and in cash
    expect(october.otherIncomeTotal, 500);
    expect(october.otherIncome.single.name, 'Oct 10 · Cartus');
    expect(sumOf(october.transferEntries), -100); // The same, one by one
    expect(october.transfers.map((t) => t.name), ['Other accounts', 'Savings']);
    expect(october.transfersTotal, -100); // 250 in, 150 out

    // 850 + 800 take-home + 500 − 120 + 100 = 2130, and November starts
    // exactly there: 2040 checking + 90 cash − 0 owed.
    expect(october.endingBalance, closeTo(2130, 0.001));
    expect(november.startingBalance, closeTo(2130, 0.001));

    // The tightest day: before the paycheck, after the farm stand
    expect(october.lowestDay?.date, DateTime(2026, 10, 7));
    expect(october.lowestDay?.amount, closeTo(730, 0.001));

    // Expenses can be planned in: no transfers, no income
    expect(data.categories, ['Food > Groceries']);

    // Today's balances follow the transactions since the last record.
    final cash = data.accounts.firstWhere((a) => a.name == 'Cash');
    expect(cash.amount, closeTo(80, 0.001)); // 50 + 60 − 20 − 10
  });

  test('Synced tabs are saved as CSV that reads back the same', () {
    final rows = [
      ['Date', 'Amount', 'Category', 'Description'],
      ['2026-12-09', '78.95', 'Bills > Mobile phone', 'AT&T'],
      ['2026-12-09', '103.16', 'Food > Groceries', 'Whole Foods, "big" shop'],
    ];
    final table = tableFrom(csvFrom(rows));
    expect(table.length, 2);
    expect(table[1]['description'], 'Whole Foods, "big" shop');
    expect(table[0]['amount'], '78.95');
  });

  test('Credit scores: the latest one, against its own model', () {
    VitalSign scoreFrom(String rows) => vitalSigns(
      buildSnapshot({
        'Paychecks': tableFrom(
          'Pay date,Item,Group,Amount\n2026-12-10,Gross pay,gross,5653.85\n',
        ),
        'Credit': tableFrom('Date,Score,Model,Bureau,Source\n$rows'),
      }, today: DateTime(2026, 12, 25)),
    ).firstWhere((s) => s.name == 'Credit score');

    // Out of order in the tab: the newest date counts
    final now = scoreFrom(
      '2026-12-22,746,VantageScore 3.0,Experian,Chase\n'
      '2026-06-22,650,VantageScore 3.0,Experian,Chase\n',
    );
    expect(now.value, 746);
    expect(now.status, SignStatus.good);
    expect(now.benchmark, 'Goal 661 or more');
    expect(
      now.explain,
      startsWith('VantageScore 3.0 · Experian · December 22, 2026.'),
    );
    // 665 is prime for VantageScore, and only fair for FICO
    expect(
      scoreFrom('2026-12-22,665,VantageScore 3.0,Experian,Chase').status,
      SignStatus.good,
    );
    expect(
      scoreFrom('2026-12-22,665,FICO 8,Experian,Bank').status,
      SignStatus.watch,
    );
    // Not a score: skipped
    expect(scoreFrom('2026-12-22,7460,FICO 8,,').status, SignStatus.unknown);
  });

  test('A line listed twice on one paycheck is flagged', () {
    final data = buildSnapshot({
      'Paychecks': tableFrom(
        'Pay date,Item,Group,Amount\n'
        '2026-12-10,Gross pay,gross,3687.60\n'
        '2026-12-10,Gross pay,gross,5653.85\n'
        '2026-12-10,HSA,hsa,462.50\n',
      ),
    }, today: DateTime(2026, 12, 10));
    expect(
      data.notices.where((n) => n.contains('"Gross pay" is already on')),
      hasLength(1),
    );
  });
}
